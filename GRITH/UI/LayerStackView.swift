import SwiftUI

struct LayerStackView: View {
    @ObservedObject var document: GRITHDocument

    var body: some View {
        VStack(spacing: 8) {
            Text("LAYERS")
                .font(BrutalistTheme.titleFont)
                .foregroundColor(BrutalistTheme.textColor)
                .textCase(.uppercase)
                .padding(.top, 12)

            ForEach(Array(document.layers.enumerated().reversed()), id: \.element.id) { index, layer in
                HStack(spacing: 8) {
                    // Visibility toggle
                    Button(action: { document.layers[index].isVisible.toggle() }) {
                        Text(layer.isVisible ? "ON" : "OFF")
                            .font(BrutalistTheme.labelFont)
                            .foregroundColor(layer.isVisible ? .white : .gray)
                            .frame(width: 32)
                    }

                    // Layer label
                    Text("L\(index)")
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(.white)

                    Spacer()

                    // Grid size indicator
                    Text("\(layer.pixelGridSize)PX")
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(.gray)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(index == document.activeLayerIndex ? Color.white.opacity(0.15) : Color.clear)
                .border(
                    index == document.activeLayerIndex ? Color.white : Color.gray.opacity(0.3),
                    width: BrutalistTheme.borderWidth
                )
                .onTapGesture {
                    document.activeLayerIndex = index
                }
            }

            Spacer()
        }
        .padding(8)
        .frame(width: 160)
        .background(Color.black.opacity(0.9))
    }
}
