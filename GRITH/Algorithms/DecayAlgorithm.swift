import Metal

protocol DecayAlgorithm {
    var name: String { get }

    func encode(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destTexture: MTLTexture,
        intensity: Float,
        time: Float
    )
}
