import Metal
import MetalKit
import simd

class CanvasRenderer {

    private let device: MTLDevice
    private var strokePipelineState: MTLRenderPipelineState!
    private var compositePipelineState: MTLRenderPipelineState!
    private var compositeOpacityPipelineState: MTLRenderPipelineState!
    private var compositeOpacityFloat16PipelineState: MTLRenderPipelineState!
    private var quantizePipelineState: MTLComputePipelineState!
    private var uniformBuffer: MTLBuffer!

    struct Uniforms {
        var viewportSize: SIMD2<Float>
    }

    init(device: MTLDevice, colorPixelFormat: MTLPixelFormat) {
        self.device = device

        guard let library = device.makeDefaultLibrary() else {
            fatalError("Failed to create Metal library")
        }

        // Stroke pipeline — renders to offscreen rgba16Float texture
        let strokeDesc = MTLRenderPipelineDescriptor()
        strokeDesc.vertexFunction = library.makeFunction(name: "stroke_vertex")
        strokeDesc.fragmentFunction = library.makeFunction(name: "stroke_fragment")
        strokeDesc.colorAttachments[0].pixelFormat = .rgba16Float
        strokeDesc.colorAttachments[0].isBlendingEnabled = true
        strokeDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        strokeDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        strokeDesc.colorAttachments[0].sourceAlphaBlendFactor = .one
        strokeDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            strokePipelineState = try device.makeRenderPipelineState(descriptor: strokeDesc)
        } catch {
            fatalError("Failed to create stroke pipeline: \(error)")
        }

        // Composite pipeline — renders texture to screen
        let compDesc = MTLRenderPipelineDescriptor()
        compDesc.vertexFunction = library.makeFunction(name: "composite_vertex")
        compDesc.fragmentFunction = library.makeFunction(name: "composite_fragment")
        compDesc.colorAttachments[0].pixelFormat = colorPixelFormat

        do {
            compositePipelineState = try device.makeRenderPipelineState(descriptor: compDesc)
        } catch {
            fatalError("Failed to create composite pipeline: \(error)")
        }

        // Composite with opacity — for multi-layer compositing
        let compOpacDesc = MTLRenderPipelineDescriptor()
        compOpacDesc.vertexFunction = library.makeFunction(name: "composite_vertex")
        compOpacDesc.fragmentFunction = library.makeFunction(name: "composite_fragment_opacity")
        compOpacDesc.colorAttachments[0].pixelFormat = colorPixelFormat
        compOpacDesc.colorAttachments[0].isBlendingEnabled = true
        compOpacDesc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        compOpacDesc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        compOpacDesc.colorAttachments[0].sourceAlphaBlendFactor = .one
        compOpacDesc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            compositeOpacityPipelineState = try device.makeRenderPipelineState(descriptor: compOpacDesc)
        } catch {
            fatalError("Failed to create composite opacity pipeline: \(error)")
        }

        // Composite with opacity — for rgba16Float targets (freeze)
        let compOpacF16Desc = MTLRenderPipelineDescriptor()
        compOpacF16Desc.vertexFunction = library.makeFunction(name: "composite_vertex")
        compOpacF16Desc.fragmentFunction = library.makeFunction(name: "composite_fragment_opacity")
        compOpacF16Desc.colorAttachments[0].pixelFormat = .rgba16Float
        compOpacF16Desc.colorAttachments[0].isBlendingEnabled = true
        compOpacF16Desc.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        compOpacF16Desc.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        compOpacF16Desc.colorAttachments[0].sourceAlphaBlendFactor = .one
        compOpacF16Desc.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha

        do {
            compositeOpacityFloat16PipelineState = try device.makeRenderPipelineState(descriptor: compOpacF16Desc)
        } catch {
            fatalError("Failed to create composite opacity float16 pipeline: \(error)")
        }

        // Quantize compute pipeline
        guard let quantizeFunc = library.makeFunction(name: "quantize_kernel") else {
            fatalError("Failed to find quantize_kernel")
        }
        do {
            quantizePipelineState = try device.makeComputePipelineState(function: quantizeFunc)
        } catch {
            fatalError("Failed to create quantize pipeline: \(error)")
        }

        uniformBuffer = device.makeBuffer(
            length: MemoryLayout<Uniforms>.stride,
            options: .storageModeShared
        )
    }

    func updateViewport(size: CGSize) {
        var uniforms = Uniforms(viewportSize: SIMD2<Float>(Float(size.width), Float(size.height)))
        memcpy(uniformBuffer.contents(), &uniforms, MemoryLayout<Uniforms>.stride)
    }

    // Pass 1: Render strokes to offscreen texture
    func encodeStrokesToTexture(
        commandBuffer: MTLCommandBuffer,
        strokeEngine: StrokeEngine,
        texture: MTLTexture
    ) {
        guard strokeEngine.vertexCount > 0, let vertexBuffer = strokeEngine.buffer else { return }

        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = texture
        descriptor.colorAttachments[0].loadAction = .load
        descriptor.colorAttachments[0].storeAction = .store

        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)!
        encoder.setRenderPipelineState(strokePipelineState)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(uniformBuffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: strokeEngine.vertexCount)
        encoder.endEncoding()
    }

    // Pass 2: Render texture to screen
    func encodeTextureToScreen(
        encoder: MTLRenderCommandEncoder,
        texture: MTLTexture
    ) {
        encoder.setRenderPipelineState(compositePipelineState)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    }

    // Render texture with opacity for layer compositing (bgra8 target)
    func encodeTextureWithOpacity(
        encoder: MTLRenderCommandEncoder,
        texture: MTLTexture,
        opacity: Float
    ) {
        encoder.setRenderPipelineState(compositeOpacityPipelineState)
        encoder.setFragmentTexture(texture, index: 0)
        var op = opacity
        encoder.setFragmentBytes(&op, length: MemoryLayout<Float>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    }

    // Render texture with opacity to rgba16Float target (for freeze composite)
    func encodeTextureWithOpacityFloat16(
        encoder: MTLRenderCommandEncoder,
        texture: MTLTexture,
        opacity: Float
    ) {
        encoder.setRenderPipelineState(compositeOpacityFloat16PipelineState)
        encoder.setFragmentTexture(texture, index: 0)
        var op = opacity
        encoder.setFragmentBytes(&op, length: MemoryLayout<Float>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
    }

    // Quantize pass: snap texture to pixel grid
    func encodeQuantize(
        commandBuffer: MTLCommandBuffer,
        sourceTexture: MTLTexture,
        destTexture: MTLTexture,
        gridSize: Int
    ) {
        struct QuantizeParams {
            var gridSize: UInt32
            var textureWidth: UInt32
            var textureHeight: UInt32
        }

        let encoder = commandBuffer.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(quantizePipelineState)
        encoder.setTexture(sourceTexture, index: 0)
        encoder.setTexture(destTexture, index: 1)

        var params = QuantizeParams(
            gridSize: UInt32(gridSize),
            textureWidth: UInt32(sourceTexture.width),
            textureHeight: UInt32(sourceTexture.height)
        )
        encoder.setBytes(&params, length: MemoryLayout<QuantizeParams>.stride, index: 0)

        let threadGroupSize = MTLSize(width: 16, height: 16, depth: 1)
        let threadGroups = MTLSize(
            width: (sourceTexture.width + 15) / 16,
            height: (sourceTexture.height + 15) / 16,
            depth: 1
        )
        encoder.dispatchThreadgroups(threadGroups, threadsPerThreadgroup: threadGroupSize)
        encoder.endEncoding()
    }

    // Legacy single-pass for backward compat
    func encodeStrokes(
        encoder: MTLRenderCommandEncoder,
        strokeEngine: StrokeEngine
    ) {
        guard strokeEngine.vertexCount > 0, let vertexBuffer = strokeEngine.buffer else { return }
        encoder.setRenderPipelineState(strokePipelineState)
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(uniformBuffer, offset: 0, index: 1)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: strokeEngine.vertexCount)
    }
}
