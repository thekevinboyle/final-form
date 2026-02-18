import SwiftUI

struct AlgorithmToggle: View {
    let name: String
    @Binding var isEnabled: Bool

    var body: some View {
        Button(action: { isEnabled.toggle() }) {
            Text(isEnabled ? "ON" : "OFF")
                .font(BrutalistTheme.labelFont)
                .foregroundColor(isEnabled ? .white : .gray)
                .frame(width: 36, height: 24)
                .background(isEnabled ? Color.white.opacity(0.2) : Color.clear)
                .border(Color.gray.opacity(0.5), width: 1)
        }
    }
}
