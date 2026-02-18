import Metal

class PixelSortTendrils: GenerationAlgorithm {
    let name = "Pixel Sort Tendrils"

    private let pipelineState: MTLComputePipelineState

    init(device: MTLDevice) {
        guard let library = device.makeDefaultLibrary(),
              let function = library.makeFunction(name: "pixel_sort_tendrils_kernel") else {
            fatalError("Failed to find pixel_sort_tendrils_kernel")
        }
        do {
            pipelineState = try device.makeComputePipelineState(function: function)
        } catch {
            fatalError("Failed to create pixel sort tendrils pipeline: \(error)")
        }
    }

    func encode(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destTexture: MTLTexture,
        intensity: Float,
        time: Float,
        endpointBuffer: MTLBuffer?,
        endpointCount: Int
    ) {
        struct Params {
            var intensity: Float
            var time: Float
            var width: UInt32
            var height: UInt32
            var endpointCount: UInt32
        }

        let encoder = commandBuffer.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(pipelineState)
        encoder.setTexture(sourceTexture, index: 0)
        encoder.setTexture(destTexture, index: 1)

        var params = Params(
            intensity: intensity,
            time: time,
            width: UInt32(sourceTexture.width),
            height: UInt32(sourceTexture.height),
            endpointCount: UInt32(endpointCount)
        )
        encoder.setBytes(&params, length: MemoryLayout<Params>.stride, index: 0)

        if let epBuf = endpointBuffer {
            encoder.setBuffer(epBuf, offset: 0, index: 1)
        }

        let tgs = MTLSize(width: 16, height: 16, depth: 1)
        let tg = MTLSize(
            width: (sourceTexture.width + 15) / 16,
            height: (sourceTexture.height + 15) / 16,
            depth: 1
        )
        encoder.dispatchThreadgroups(tg, threadsPerThreadgroup: tgs)
        encoder.endEncoding()
    }
}
