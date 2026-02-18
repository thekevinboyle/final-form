import Metal

protocol GenerationAlgorithm {
    var name: String { get }

    func encode(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destTexture: MTLTexture,
        intensity: Float,
        time: Float,
        endpointBuffer: MTLBuffer?,
        endpointCount: Int
    )
}
