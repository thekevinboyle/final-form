import simd

struct Palette: Identifiable {
    let id: String
    let name: String
    let colors: [SIMD4<Float>]

    static let xcopyVoid = Palette(
        id: "xcopy_void",
        name: "XCOPY VOID",
        colors: [
            SIMD4<Float>(1.0, 0.08, 0.08, 1.0),    // neon red
            SIMD4<Float>(1.0, 0.95, 0.0, 1.0),      // electric yellow
            SIMD4<Float>(0.0, 1.0, 0.2, 1.0),        // acid green
            SIMD4<Float>(0.0, 0.0, 0.0, 1.0),        // pure black
            SIMD4<Float>(1.0, 1.0, 1.0, 1.0),        // white flash
        ]
    )

    static let crtPhosphor = Palette(
        id: "crt_phosphor",
        name: "CRT PHOSPHOR",
        colors: [
            SIMD4<Float>(0.0, 1.0, 0.3, 1.0),       // terminal green
            SIMD4<Float>(0.0, 0.7, 0.2, 1.0),        // dark green
            SIMD4<Float>(1.0, 0.7, 0.0, 1.0),        // amber
            SIMD4<Float>(0.9, 0.9, 0.85, 1.0),       // scan line white
            SIMD4<Float>(0.05, 0.05, 0.02, 1.0),     // crt black
        ]
    )

    static let y2kChrome = Palette(
        id: "y2k_chrome",
        name: "Y2K CHROME",
        colors: [
            SIMD4<Float>(0.6, 0.85, 1.0, 1.0),      // icy blue
            SIMD4<Float>(0.78, 0.78, 0.82, 1.0),     // silver
            SIMD4<Float>(1.0, 0.4, 0.7, 1.0),        // holographic pink
            SIMD4<Float>(0.7, 1.0, 0.2, 1.0),        // lime accent
            SIMD4<Float>(0.15, 0.15, 0.25, 1.0),     // deep space
        ]
    )

    static let brutalistSlab = Palette(
        id: "brutalist_slab",
        name: "BRUTALIST SLAB",
        colors: [
            SIMD4<Float>(0.85, 0.1, 0.1, 1.0),      // red
            SIMD4<Float>(0.0, 0.0, 0.0, 1.0),        // black
            SIMD4<Float>(1.0, 1.0, 1.0, 1.0),        // white
            SIMD4<Float>(0.6, 0.58, 0.55, 1.0),      // raw concrete grey
        ]
    )

    static let all: [Palette] = [xcopyVoid, crtPhosphor, y2kChrome, brutalistSlab]
}
