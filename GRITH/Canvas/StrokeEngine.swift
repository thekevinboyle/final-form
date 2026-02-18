import Metal
import simd

class StrokeEngine {

    private let device: MTLDevice
    private var vertices: [StrokeVertex] = []
    private var vertexBuffer: MTLBuffer?
    private var currentColor: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1) // white default
    private let maxVertices = 1_000_000

    init(device: MTLDevice) {
        self.device = device
        vertexBuffer = device.makeBuffer(
            length: MemoryLayout<StrokeVertex>.stride * maxVertices,
            options: .storageModeShared
        )
    }

    var color: SIMD4<Float> {
        get { currentColor }
        set { currentColor = newValue }
    }

    var vertexCount: Int { vertices.count }
    var buffer: MTLBuffer? { vertexBuffer }

    func addPoint(_ point: StrokePoint) {
        guard vertices.count < maxVertices else { return }
        recentEndpoints.append(point)

        let size = max(6.0, point.force * 40.0)
        let vertex = StrokeVertex(
            position: point.position,
            color: currentColor,
            size: size
        )
        vertices.append(vertex)
        updateBuffer()
    }

    private(set) var recentEndpoints: [StrokePoint] = []

    func addPoints(_ points: [StrokePoint]) {
        recentEndpoints.append(contentsOf: points)
        for point in points {
            guard vertices.count < maxVertices else { return }
            // Pressure maps to point size: light touch = 6, full pressure = 40
            let size = max(6.0, point.force * 40.0)
            let vertex = StrokeVertex(
                position: point.position,
                color: currentColor,
                size: size
            )
            vertices.append(vertex)
        }
        updateBuffer()
    }

    func clear() {
        vertices.removeAll()
    }

    func clearEndpoints() {
        recentEndpoints.removeAll()
    }

    // Endpoint struct matching Metal shader expectations
    struct EndpointGPU {
        var position: SIMD2<Float>
        var force: Float
    }

    private var endpointBuffer: MTLBuffer?
    private let maxEndpoints = 1024

    func makeEndpointBuffer() -> (buffer: MTLBuffer?, count: Int) {
        let endpoints = Array(recentEndpoints.suffix(maxEndpoints))
        guard !endpoints.isEmpty else { return (nil, 0) }

        let gpuEndpoints = endpoints.map { EndpointGPU(position: $0.position, force: $0.force) }
        let size = MemoryLayout<EndpointGPU>.stride * gpuEndpoints.count

        if endpointBuffer == nil || endpointBuffer!.length < size {
            endpointBuffer = device.makeBuffer(length: max(size, MemoryLayout<EndpointGPU>.stride * maxEndpoints), options: .storageModeShared)
        }

        gpuEndpoints.withUnsafeBytes { raw in
            memcpy(endpointBuffer!.contents(), raw.baseAddress!, raw.count)
        }

        return (endpointBuffer, gpuEndpoints.count)
    }

    private func updateBuffer() {
        guard let buffer = vertexBuffer, !vertices.isEmpty else { return }
        let data = vertices.withUnsafeBytes { Data($0) }
        data.copyBytes(
            to: buffer.contents().assumingMemoryBound(to: UInt8.self),
            count: min(data.count, buffer.length)
        )
    }
}
