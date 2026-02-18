import Metal

class TextureManager {

    private let device: MTLDevice
    private(set) var canvasSize: CGSize = .zero

    init(device: MTLDevice) {
        self.device = device
    }

    func makeTexture(width: Int, height: Int, pixelFormat: MTLPixelFormat = .rgba16Float, label: String? = nil) -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pixelFormat,
            width: width,
            height: height,
            mipmapped: false
        )
        descriptor.usage = [.shaderRead, .shaderWrite, .renderTarget]
        descriptor.storageMode = .private

        guard let texture = device.makeTexture(descriptor: descriptor) else {
            fatalError("Failed to create texture: \(label ?? "unnamed")")
        }
        texture.label = label
        return texture
    }

    // Read texture pixels back to CPU (for saving)
    func readback(texture: MTLTexture, commandQueue: MTLCommandQueue) -> Data {
        let w = texture.width
        let h = texture.height
        let bytesPerPixel = 8 // rgba16Float = 4 channels * 2 bytes
        let bytesPerRow = w * bytesPerPixel
        let totalBytes = bytesPerRow * h

        // Create a shared buffer to blit into
        guard let buffer = device.makeBuffer(length: totalBytes, options: .storageModeShared) else {
            return Data()
        }

        let cb = commandQueue.makeCommandBuffer()!
        let blit = cb.makeBlitCommandEncoder()!
        blit.copy(
            from: texture,
            sourceSlice: 0,
            sourceLevel: 0,
            sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
            sourceSize: MTLSize(width: w, height: h, depth: 1),
            to: buffer,
            destinationOffset: 0,
            destinationBytesPerRow: bytesPerRow,
            destinationBytesPerImage: totalBytes
        )
        blit.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()

        return Data(bytes: buffer.contents(), count: totalBytes)
    }

    // Upload pixel data to texture (for loading)
    func upload(data: Data, to texture: MTLTexture, commandQueue: MTLCommandQueue) {
        let w = texture.width
        let h = texture.height
        let bytesPerPixel = 8
        let bytesPerRow = w * bytesPerPixel
        let totalBytes = bytesPerRow * h

        guard data.count >= totalBytes else { return }

        guard let buffer = device.makeBuffer(length: totalBytes, options: .storageModeShared) else { return }
        data.copyBytes(to: buffer.contents().assumingMemoryBound(to: UInt8.self), count: totalBytes)

        let cb = commandQueue.makeCommandBuffer()!
        let blit = cb.makeBlitCommandEncoder()!
        blit.copy(
            from: buffer,
            sourceOffset: 0,
            sourceBytesPerRow: bytesPerRow,
            sourceBytesPerImage: totalBytes,
            sourceSize: MTLSize(width: w, height: h, depth: 1),
            to: texture,
            destinationSlice: 0,
            destinationLevel: 0,
            destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0)
        )
        blit.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
    }

    func clearTexture(_ texture: MTLTexture, commandBuffer: MTLCommandBuffer) {
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = texture
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)

        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)!
        encoder.endEncoding()
    }
}
