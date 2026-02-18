import Foundation

struct AlgorithmConfig {
    var decayRate: Float = 0.5
    var generationIntensity: Float = 0.5
    var blendMode: AlgorithmBlendMode = .additive

    var pixelScatter = AlgorithmSlot(name: "PIXEL SCATTER", isEnabled: true, intensity: 0.5)
    var scanDrift = AlgorithmSlot(name: "SCAN DRIFT", isEnabled: false, intensity: 0.5)
    var compressionRot = AlgorithmSlot(name: "COMPRESSION ROT", isEnabled: false, intensity: 0.5)

    var pixelSortTendrils = AlgorithmSlot(name: "PIXEL SORT", isEnabled: false, intensity: 0.5)
    var chromaticBloom = AlgorithmSlot(name: "CHROMATIC BLOOM", isEnabled: false, intensity: 0.5)
    var dataMoshEcho = AlgorithmSlot(name: "DATA MOSH ECHO", isEnabled: false, intensity: 0.5)
}

struct AlgorithmSlot {
    var name: String
    var isEnabled: Bool
    var intensity: Float
}

enum AlgorithmBlendMode: String, CaseIterable {
    case additive = "ADD"
    case multiplicative = "MUL"
    case override_ = "OVR"
}
