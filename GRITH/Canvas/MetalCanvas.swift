import UIKit
import MetalKit

protocol MetalCanvasTouchDelegate: AnyObject {
    func canvasDidReceiveTouch(_ points: [StrokePoint])
}

class MetalCanvas: MTKView {

    private(set) var commandQueue: MTLCommandQueue!
    var renderer: CanvasRenderer!
    var strokeEngine: StrokeEngine!
    var textureManager: TextureManager!
    var algorithmEngine: AlgorithmEngine!

    // Per-layer ping-pong textures (A/B for algorithms that read+write)
    var layerTexturesA: [MTLTexture?] = [nil, nil, nil]
    var layerTexturesB: [MTLTexture?] = [nil, nil, nil]
    var quantizedTextures: [MTLTexture?] = [nil, nil, nil]
    // Track which buffer is "current" per layer
    var layerPingPong: [Bool] = [false, false, false] // false = A is current, true = B

    // Triple-buffer semaphore for 120fps
    private let frameSemaphore = DispatchSemaphore(value: 3)

    var document: GRITHDocument!
    weak var touchDelegate: MetalCanvasTouchDelegate?

    init(frame: CGRect, document: GRITHDocument) {
        guard let device = MTLCreateSystemDefaultDevice() else {
            fatalError("Metal is not supported on this device")
        }

        self.document = document

        super.init(frame: frame, device: device)

        self.commandQueue = device.makeCommandQueue()!
        self.delegate = self
        self.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        self.colorPixelFormat = .bgra8Unorm
        self.preferredFramesPerSecond = 120
        self.isPaused = false
        self.enableSetNeedsDisplay = false

        self.isMultipleTouchEnabled = false
        self.isUserInteractionEnabled = true

        strokeEngine = StrokeEngine(device: device)
        renderer = CanvasRenderer(device: device, colorPixelFormat: colorPixelFormat)
        textureManager = TextureManager(device: device)
        algorithmEngine = AlgorithmEngine(device: device)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setStrokeColor(_ color: SIMD4<Float>) {
        strokeEngine.color = color
    }

    func currentTexture(for layer: Int) -> MTLTexture? {
        layerPingPong[layer] ? layerTexturesB[layer] : layerTexturesA[layer]
    }

    func scratchTexture(for layer: Int) -> MTLTexture? {
        layerPingPong[layer] ? layerTexturesA[layer] : layerTexturesB[layer]
    }

    // MARK: - Touch Handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouches(touches, with: event)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouches(touches, with: event)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        handleTouches(touches, with: event)
    }

    private func handleTouches(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }

        let coalescedTouches = event?.coalescedTouches(for: touch) ?? [touch]
        var points: [StrokePoint] = []

        for t in coalescedTouches {
            let location = t.location(in: self)
            let force = t.type == .pencil ? t.force : 1.0
            let scale = self.contentScaleFactor
            let point = StrokePoint(
                position: SIMD2<Float>(Float(location.x * scale), Float(location.y * scale)),
                force: Float(force),
                timestamp: t.timestamp
            )
            points.append(point)
        }

        strokeEngine.addPoints(points)
        touchDelegate?.canvasDidReceiveTouch(points)
    }

    // MARK: - Save/Load

    func getLayerPixelData() -> [Data] {
        var result: [Data] = []
        for i in 0..<GRITHDocument.layerCount {
            if let tex = currentTexture(for: i) {
                result.append(textureManager.readback(texture: tex, commandQueue: commandQueue))
            } else {
                result.append(Data())
            }
        }
        return result
    }

    /// Render composite of all layers to an offscreen texture for freeze/export
    func renderComposite() -> MTLTexture? {
        ensureTextures()
        let w = Int(drawableSize.width)
        let h = Int(drawableSize.height)
        guard w > 0, h > 0 else { return nil }

        let compositeTex = textureManager.makeTexture(width: w, height: h, pixelFormat: .rgba16Float, label: "composite")

        let cb = commandQueue.makeCommandBuffer()!
        textureManager.clearTexture(compositeTex, commandBuffer: cb)

        // Composite all visible quantized layers
        let desc = MTLRenderPassDescriptor()
        desc.colorAttachments[0].texture = compositeTex
        desc.colorAttachments[0].loadAction = .load
        desc.colorAttachments[0].storeAction = .store

        // Need a composite pipeline targeting rgba16Float
        // Use the composite_fragment directly since we're drawing to rgba16Float
        let encoder = cb.makeRenderCommandEncoder(descriptor: desc)!
        for i in 0..<GRITHDocument.layerCount {
            let layer = document.layers[i]
            guard layer.isVisible, let tex = quantizedTextures[i] else { continue }
            renderer.encodeTextureWithOpacityFloat16(encoder: encoder, texture: tex, opacity: layer.opacity)
        }
        encoder.endEncoding()

        cb.commit()
        cb.waitUntilCompleted()
        return compositeTex
    }

    func loadLayerPixelData(_ layerData: [Data]) {
        ensureTextures()
        for (i, data) in layerData.enumerated() where i < GRITHDocument.layerCount {
            guard !data.isEmpty, let tex = currentTexture(for: i) else { continue }
            textureManager.upload(data: data, to: tex, commandQueue: commandQueue)
        }
    }

    private func ensureTextures() {
        let w = Int(drawableSize.width)
        let h = Int(drawableSize.height)
        guard w > 0, h > 0 else { return }

        let needsResize = layerTexturesA[0] == nil ||
            layerTexturesA[0]!.width != w ||
            layerTexturesA[0]!.height != h

        if needsResize {
            let cb = commandQueue.makeCommandBuffer()!
            for i in 0..<GRITHDocument.layerCount {
                layerTexturesA[i] = textureManager.makeTexture(width: w, height: h, label: "Layer\(i)_A")
                layerTexturesB[i] = textureManager.makeTexture(width: w, height: h, label: "Layer\(i)_B")
                quantizedTextures[i] = textureManager.makeTexture(width: w, height: h, label: "Layer\(i)_q")
                textureManager.clearTexture(layerTexturesA[i]!, commandBuffer: cb)
                textureManager.clearTexture(layerTexturesB[i]!, commandBuffer: cb)
                textureManager.clearTexture(quantizedTextures[i]!, commandBuffer: cb)
            }
            cb.commit()
            cb.waitUntilCompleted()
        }
    }
}

extension MetalCanvas: MTKViewDelegate {

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        renderer.updateViewport(size: size)
    }

    func draw(in view: MTKView) {
        frameSemaphore.wait()
        ensureTextures()

        guard let drawable = currentDrawable,
              let descriptor = currentRenderPassDescriptor else {
            frameSemaphore.signal()
            return
        }

        let activeIdx = document.activeLayerIndex

        renderer.updateViewport(size: drawableSize)

        let commandBuffer = commandQueue.makeCommandBuffer()!
        commandBuffer.addCompletedHandler { [weak self] _ in
            self?.frameSemaphore.signal()
        }

        // 1. Render new strokes to active layer's current texture
        if let activeLayerTex = currentTexture(for: activeIdx) {
            renderer.encodeStrokesToTexture(
                commandBuffer: commandBuffer,
                strokeEngine: strokeEngine,
                texture: activeLayerTex
            )
            strokeEngine.clear()
        }

        // Get endpoint buffer for generation algorithms
        let (epBuffer, epCount) = strokeEngine.makeEndpointBuffer()

        // 2. Run decay + generation algorithms per layer (ping-pong)
        for i in 0..<GRITHDocument.layerCount {
            let config = document.layers[i].algorithmConfig
            document.timelines[i].advanceFrame()
            let time = Float(document.timelines[i].elapsedSeconds)

            var src = currentTexture(for: i)!
            var dst = scratchTexture(for: i)!

            // Decay
            algorithmEngine.runDecayAlgorithms(
                commandBuffer: commandBuffer,
                sourceTexture: &src,
                scratchTexture: &dst,
                config: config,
                time: time
            )

            // Generation (uses stroke endpoints)
            algorithmEngine.runGenerationAlgorithms(
                commandBuffer: commandBuffer,
                sourceTexture: &src,
                scratchTexture: &dst,
                config: config,
                time: time,
                endpointBuffer: epBuffer,
                endpointCount: epCount
            )

            // Determine if we ended on A or B
            if src === layerTexturesA[i] {
                layerPingPong[i] = false
            } else {
                layerPingPong[i] = true
            }
        }

        strokeEngine.clearEndpoints()

        // 3. Quantize each layer
        for i in 0..<GRITHDocument.layerCount {
            guard let src = currentTexture(for: i),
                  let dst = quantizedTextures[i] else { continue }
            renderer.encodeQuantize(
                commandBuffer: commandBuffer,
                sourceTexture: src,
                destTexture: dst,
                gridSize: document.layers[i].pixelGridSize
            )
        }

        // 4. Composite all layers to screen (back-to-front)
        let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor)!
        for i in 0..<GRITHDocument.layerCount {
            let layer = document.layers[i]
            guard layer.isVisible, let tex = quantizedTextures[i] else { continue }
            renderer.encodeTextureWithOpacity(
                encoder: encoder,
                texture: tex,
                opacity: layer.opacity
            )
        }
        encoder.endEncoding()

        commandBuffer.present(drawable)
        commandBuffer.commit()
    }
}
