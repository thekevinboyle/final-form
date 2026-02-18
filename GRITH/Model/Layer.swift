import Metal

struct Layer {
    var texture: MTLTexture?
    var isVisible: Bool = true
    var opacity: Float = 1.0
    var pixelGridSize: Int = 8
}
