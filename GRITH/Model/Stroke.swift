import simd

struct StrokePoint {
    var position: SIMD2<Float>
    var force: Float
    var timestamp: Double
}

struct StrokeVertex {
    var position: SIMD2<Float>
    var color: SIMD4<Float>
    var size: Float
}
