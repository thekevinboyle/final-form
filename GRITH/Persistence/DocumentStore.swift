import Foundation
import Compression

class DocumentStore {

    enum StoreError: Error {
        case invalidHeader
        case decompressionFailed
        case serializationFailed
    }

    private static let headerMagic: [UInt8] = [0x47, 0x52, 0x54, 0x48] // "GRTH"
    private static let version: UInt32 = 1

    // MARK: - Save

    static func save(document: GRITHDocument, layerData: [Data], to url: URL) throws {
        var output = Data()

        // Header
        output.append(contentsOf: headerMagic)
        var ver = version
        output.append(Data(bytes: &ver, count: 4))

        // Encode document JSON
        let docData = DocumentData(from: document)
        let encoder = JSONEncoder()
        let jsonData = try encoder.encode(docData)

        // Write JSON length + JSON
        var jsonLen = UInt32(jsonData.count)
        output.append(Data(bytes: &jsonLen, count: 4))
        output.append(jsonData)

        // Write compressed layer pixel data
        for pixels in layerData {
            let compressed = compress(data: pixels)
            var compLen = UInt32(compressed.count)
            var origLen = UInt32(pixels.count)
            output.append(Data(bytes: &origLen, count: 4))
            output.append(Data(bytes: &compLen, count: 4))
            output.append(compressed)
        }

        try output.write(to: url)
    }

    // MARK: - Load

    static func load(from url: URL) throws -> (DocumentData, [Data]) {
        let data = try Data(contentsOf: url)
        var offset = 0

        // Verify header
        guard data.count >= 8 else { throw StoreError.invalidHeader }
        let magic = [UInt8](data[0..<4])
        guard magic == headerMagic else { throw StoreError.invalidHeader }
        offset = 8 // skip magic + version

        // Read JSON
        let jsonLen = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) }
        offset += 4
        let jsonData = data[offset..<offset + Int(jsonLen)]
        offset += Int(jsonLen)

        let decoder = JSONDecoder()
        let docData = try decoder.decode(DocumentData.self, from: Data(jsonData))

        // Read compressed layer data
        var layerPixels: [Data] = []
        for _ in 0..<GRITHDocument.layerCount {
            guard offset + 8 <= data.count else { break }
            let origLen = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) }
            offset += 4
            let compLen = data.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) }
            offset += 4

            let compData = Data(data[offset..<offset + Int(compLen)])
            offset += Int(compLen)

            let decompressed = try decompress(data: compData, originalSize: Int(origLen))
            layerPixels.append(decompressed)
        }

        return (docData, layerPixels)
    }

    // MARK: - Compression (lzfse via Compression framework)

    private static func compress(data: Data) -> Data {
        let sourceSize = data.count
        let destinationSize = sourceSize + 1024 // buffer overflow room
        var destination = Data(count: destinationSize)

        let compressedSize = data.withUnsafeBytes { srcPtr in
            destination.withUnsafeMutableBytes { dstPtr in
                compression_encode_buffer(
                    dstPtr.bindMemory(to: UInt8.self).baseAddress!,
                    destinationSize,
                    srcPtr.bindMemory(to: UInt8.self).baseAddress!,
                    sourceSize,
                    nil,
                    COMPRESSION_LZFSE
                )
            }
        }

        return destination.prefix(compressedSize)
    }

    private static func decompress(data: Data, originalSize: Int) throws -> Data {
        var destination = Data(count: originalSize)

        let decompressedSize = data.withUnsafeBytes { srcPtr in
            destination.withUnsafeMutableBytes { dstPtr in
                compression_decode_buffer(
                    dstPtr.bindMemory(to: UInt8.self).baseAddress!,
                    originalSize,
                    srcPtr.bindMemory(to: UInt8.self).baseAddress!,
                    data.count,
                    nil,
                    COMPRESSION_LZFSE
                )
            }
        }

        guard decompressedSize == originalSize else {
            throw StoreError.decompressionFailed
        }

        return destination
    }
}

// MARK: - Codable Document Data

struct DocumentData: Codable {
    var activeLayerIndex: Int
    var paletteId: String
    var layers: [LayerData]
    var timelines: [TimelineData]

    init(from doc: GRITHDocument) {
        activeLayerIndex = doc.activeLayerIndex
        paletteId = doc.paletteId
        layers = doc.layers.map { LayerData(from: $0) }
        timelines = doc.timelines.map { TimelineData(from: $0) }
    }

    func apply(to doc: GRITHDocument) {
        doc.activeLayerIndex = activeLayerIndex
        doc.paletteId = paletteId
        for (i, ld) in layers.enumerated() where i < doc.layers.count {
            doc.layers[i] = ld.toLayerConfig(index: i)
        }
        for (i, td) in timelines.enumerated() where i < doc.timelines.count {
            doc.timelines[i] = td.toTimeline()
        }
        // Advance corruption for time elapsed since save
        for i in 0..<doc.timelines.count {
            doc.timelines[i].advanceForReopenDrift()
        }
    }
}

struct LayerData: Codable {
    var isVisible: Bool
    var opacity: Float
    var pixelGridSize: Int
    var algorithmConfig: AlgorithmConfigData

    init(from config: LayerConfig) {
        isVisible = config.isVisible
        opacity = config.opacity
        pixelGridSize = config.pixelGridSize
        algorithmConfig = AlgorithmConfigData(from: config.algorithmConfig)
    }

    func toLayerConfig(index: Int) -> LayerConfig {
        var config = LayerConfig(index: index)
        config.isVisible = isVisible
        config.opacity = opacity
        config.pixelGridSize = pixelGridSize
        config.algorithmConfig = algorithmConfig.toConfig()
        return config
    }
}

struct AlgorithmConfigData: Codable {
    var decayRate: Float
    var generationIntensity: Float
    var blendMode: String

    var pixelScatterEnabled: Bool
    var pixelScatterIntensity: Float
    var scanDriftEnabled: Bool
    var scanDriftIntensity: Float
    var compressionRotEnabled: Bool
    var compressionRotIntensity: Float

    var pixelSortEnabled: Bool
    var pixelSortIntensity: Float
    var chromaticBloomEnabled: Bool
    var chromaticBloomIntensity: Float
    var dataMoshEnabled: Bool
    var dataMoshIntensity: Float

    init(from config: AlgorithmConfig) {
        decayRate = config.decayRate
        generationIntensity = config.generationIntensity
        blendMode = config.blendMode.rawValue

        pixelScatterEnabled = config.pixelScatter.isEnabled
        pixelScatterIntensity = config.pixelScatter.intensity
        scanDriftEnabled = config.scanDrift.isEnabled
        scanDriftIntensity = config.scanDrift.intensity
        compressionRotEnabled = config.compressionRot.isEnabled
        compressionRotIntensity = config.compressionRot.intensity

        pixelSortEnabled = config.pixelSortTendrils.isEnabled
        pixelSortIntensity = config.pixelSortTendrils.intensity
        chromaticBloomEnabled = config.chromaticBloom.isEnabled
        chromaticBloomIntensity = config.chromaticBloom.intensity
        dataMoshEnabled = config.dataMoshEcho.isEnabled
        dataMoshIntensity = config.dataMoshEcho.intensity
    }

    func toConfig() -> AlgorithmConfig {
        var c = AlgorithmConfig()
        c.decayRate = decayRate
        c.generationIntensity = generationIntensity
        c.blendMode = AlgorithmBlendMode(rawValue: blendMode) ?? .additive

        c.pixelScatter.isEnabled = pixelScatterEnabled
        c.pixelScatter.intensity = pixelScatterIntensity
        c.scanDrift.isEnabled = scanDriftEnabled
        c.scanDrift.intensity = scanDriftIntensity
        c.compressionRot.isEnabled = compressionRotEnabled
        c.compressionRot.intensity = compressionRotIntensity

        c.pixelSortTendrils.isEnabled = pixelSortEnabled
        c.pixelSortTendrils.intensity = pixelSortIntensity
        c.chromaticBloom.isEnabled = chromaticBloomEnabled
        c.chromaticBloom.intensity = chromaticBloomIntensity
        c.dataMoshEcho.isEnabled = dataMoshEnabled
        c.dataMoshEcho.intensity = dataMoshIntensity
        return c
    }
}

struct TimelineData: Codable {
    var elapsedFrames: UInt64
    var saveDate: Double // timeIntervalSince1970

    init(from timeline: CorruptionTimeline) {
        elapsedFrames = timeline.elapsedFrames
        saveDate = Date().timeIntervalSince1970
    }

    func toTimeline() -> CorruptionTimeline {
        var t = CorruptionTimeline()
        t.elapsedFrames = elapsedFrames
        t.lastSaveDate = Date(timeIntervalSince1970: saveDate)
        return t
    }
}
