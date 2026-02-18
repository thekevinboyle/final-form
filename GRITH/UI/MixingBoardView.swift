import SwiftUI

struct MixingBoardView: View {
    @ObservedObject var document: GRITHDocument

    private var config: Binding<AlgorithmConfig> {
        Binding(
            get: { document.layers[document.activeLayerIndex].algorithmConfig },
            set: { document.layers[document.activeLayerIndex].algorithmConfig = $0 }
        )
    }

    private var gridSize: Binding<Float> {
        Binding(
            get: { Float(document.layers[document.activeLayerIndex].pixelGridSize) },
            set: { document.layers[document.activeLayerIndex].pixelGridSize = max(2, min(32, Int($0))) }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            Text("MIXING BOARD")
                .font(BrutalistTheme.titleFont)
                .foregroundColor(.white)
                .textCase(.uppercase)
                .padding(.vertical, 10)

            Text("L\(document.activeLayerIndex)")
                .font(BrutalistTheme.labelFont)
                .foregroundColor(.gray)
                .padding(.bottom, 8)

            Divider().background(Color.gray)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    // Decay Rate
                    AlgorithmRow(
                        label: "DECAY RATE",
                        value: config.decayRate,
                        showToggle: false,
                        isEnabled: .constant(true)
                    )

                    Divider().background(Color.gray.opacity(0.3))

                    // Decay Algorithms
                    SectionHeader(title: "DECAY")

                    AlgorithmRow(
                        label: "PIXEL SCATTER",
                        value: config.pixelScatter.intensity,
                        showToggle: true,
                        isEnabled: config.pixelScatter.isEnabled
                    )

                    AlgorithmRow(
                        label: "SCAN DRIFT",
                        value: config.scanDrift.intensity,
                        showToggle: true,
                        isEnabled: config.scanDrift.isEnabled
                    )

                    AlgorithmRow(
                        label: "COMPRESS ROT",
                        value: config.compressionRot.intensity,
                        showToggle: true,
                        isEnabled: config.compressionRot.isEnabled
                    )

                    Divider().background(Color.gray.opacity(0.3))

                    // Generation
                    AlgorithmRow(
                        label: "GEN INTENSITY",
                        value: config.generationIntensity,
                        showToggle: false,
                        isEnabled: .constant(true)
                    )

                    SectionHeader(title: "GENERATION")

                    AlgorithmRow(
                        label: "PIXEL SORT",
                        value: config.pixelSortTendrils.intensity,
                        showToggle: true,
                        isEnabled: config.pixelSortTendrils.isEnabled
                    )

                    AlgorithmRow(
                        label: "CHROMATIC",
                        value: config.chromaticBloom.intensity,
                        showToggle: true,
                        isEnabled: config.chromaticBloom.isEnabled
                    )

                    AlgorithmRow(
                        label: "DATA MOSH",
                        value: config.dataMoshEcho.intensity,
                        showToggle: true,
                        isEnabled: config.dataMoshEcho.isEnabled
                    )

                    Divider().background(Color.gray.opacity(0.3))

                    // Pixel Grid
                    AlgorithmRow(
                        label: "PIXEL GRID",
                        value: gridSize,
                        range: 2...32,
                        showToggle: false,
                        isEnabled: .constant(true)
                    )

                    // Blend Mode
                    BlendModePicker(blendMode: config.blendMode)
                }
                .padding(.vertical, 8)
            }
        }
        .padding(.horizontal, 12)
        .frame(width: 180)
        .background(Color.black.opacity(0.95))
        .border(Color.gray.opacity(0.5), width: BrutalistTheme.borderWidth)
    }
}

struct AlgorithmRow: View {
    let label: String
    @Binding var value: Float
    var range: ClosedRange<Float> = 0...1
    var showToggle: Bool
    @Binding var isEnabled: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(BrutalistTheme.labelFont)
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Spacer()

            if showToggle {
                AlgorithmToggle(name: label, isEnabled: $isEnabled)
            }

            DialControl(label: "", value: $value, range: range)
        }
    }
}

struct SectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(BrutalistTheme.labelFont)
            .foregroundColor(.gray)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct BlendModePicker: View {
    @Binding var blendMode: AlgorithmBlendMode

    var body: some View {
        HStack(spacing: 4) {
            Text("ALGO BLEND")
                .font(BrutalistTheme.labelFont)
                .foregroundColor(.white)

            Spacer()

            ForEach(AlgorithmBlendMode.allCases, id: \.self) { mode in
                Button(action: { blendMode = mode }) {
                    Text(mode.rawValue)
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(blendMode == mode ? .black : .gray)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 4)
                        .background(blendMode == mode ? Color.white : Color.clear)
                }
            }
        }
    }
}
