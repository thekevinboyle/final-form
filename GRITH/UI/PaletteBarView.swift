import SwiftUI

struct PaletteBarView: View {
    let palette: Palette
    @Binding var selectedColorIndex: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(palette.colors.enumerated()), id: \.offset) { index, color in
                let swiftColor = Color(
                    red: Double(color.x),
                    green: Double(color.y),
                    blue: Double(color.z)
                )
                Rectangle()
                    .fill(swiftColor)
                    .frame(width: 44, height: 44)
                    .border(
                        index == selectedColorIndex ? Color.white : Color.clear,
                        width: BrutalistTheme.borderWidth
                    )
                    .onTapGesture {
                        selectedColorIndex = index
                    }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.85))
    }
}
