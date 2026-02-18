import Metal

class AlgorithmEngine {

    private let device: MTLDevice
    var pixelScatter: PixelScatter
    var scanDrift: ScanDrift
    var compressionRot: CompressionRot
    var pixelSortTendrils: PixelSortTendrils
    var chromaticBloom: ChromaticBloom
    var dataMoshEcho: DataMoshEcho

    init(device: MTLDevice) {
        self.device = device
        self.pixelScatter = PixelScatter(device: device)
        self.scanDrift = ScanDrift(device: device)
        self.compressionRot = CompressionRot(device: device)
        self.pixelSortTendrils = PixelSortTendrils(device: device)
        self.chromaticBloom = ChromaticBloom(device: device)
        self.dataMoshEcho = DataMoshEcho(device: device)
    }

    func runDecayAlgorithms(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: inout MTLTexture,
        scratchTexture: inout MTLTexture,
        config: AlgorithmConfig,
        time: Float
    ) {
        let rate = config.decayRate

        if config.pixelScatter.isEnabled {
            pixelScatter.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.pixelScatter.intensity * rate,
                time: time
            )
            swap(&sourceTexture, &scratchTexture)
        }

        if config.scanDrift.isEnabled {
            scanDrift.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.scanDrift.intensity * rate,
                time: time
            )
            swap(&sourceTexture, &scratchTexture)
        }

        if config.compressionRot.isEnabled {
            compressionRot.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.compressionRot.intensity * rate,
                time: time
            )
            swap(&sourceTexture, &scratchTexture)
        }
    }

    func runGenerationAlgorithms(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: inout MTLTexture,
        scratchTexture: inout MTLTexture,
        config: AlgorithmConfig,
        time: Float,
        endpointBuffer: MTLBuffer?,
        endpointCount: Int
    ) {
        let genIntensity = config.generationIntensity

        if config.pixelSortTendrils.isEnabled {
            pixelSortTendrils.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.pixelSortTendrils.intensity * genIntensity,
                time: time,
                endpointBuffer: endpointBuffer,
                endpointCount: endpointCount
            )
            swap(&sourceTexture, &scratchTexture)
        }

        if config.chromaticBloom.isEnabled {
            chromaticBloom.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.chromaticBloom.intensity * genIntensity,
                time: time,
                endpointBuffer: endpointBuffer,
                endpointCount: endpointCount
            )
            swap(&sourceTexture, &scratchTexture)
        }

        if config.dataMoshEcho.isEnabled {
            dataMoshEcho.encode(
                commandBuffer: commandBuffer,
                sourceTexture: sourceTexture,
                destTexture: scratchTexture,
                intensity: config.dataMoshEcho.intensity * genIntensity,
                time: time,
                endpointBuffer: endpointBuffer,
                endpointCount: endpointCount
            )
            swap(&sourceTexture, &scratchTexture)
        }
    }
}
