import Foundation
import Combine

class GRITHDocument: ObservableObject {
    static let layerCount = 3

    @Published var activeLayerIndex: Int = 0
    @Published var layers: [LayerConfig] = (0..<3).map { LayerConfig(index: $0) }
    @Published var paletteId: String = Palette.xcopyVoid.id
    @Published var timelines: [CorruptionTimeline] = (0..<3).map { _ in CorruptionTimeline() }

    var activePalette: Palette {
        Palette.all.first { $0.id == paletteId } ?? .xcopyVoid
    }

    var activeLayer: LayerConfig {
        get { layers[activeLayerIndex] }
        set { layers[activeLayerIndex] = newValue }
    }
}

struct LayerConfig: Identifiable {
    let id: Int
    var isVisible: Bool = true
    var opacity: Float = 1.0
    var pixelGridSize: Int = 8
    var algorithmConfig = AlgorithmConfig()

    init(index: Int) {
        self.id = index
    }
}
