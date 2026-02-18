import SwiftUI

struct FreezeButton: View {
    let snapshotCount: Int
    let onFreeze: () -> Void
    let onShowGallery: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onFreeze) {
                VStack(spacing: 2) {
                    Image(systemName: "snowflake")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                    Text("FREEZE")
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(.white)
                }
                .padding(10)
                .background(Color.black.opacity(0.85))
                .border(Color.white, width: BrutalistTheme.borderWidth)
            }

            if snapshotCount > 0 {
                Button(action: onShowGallery) {
                    Text("\(snapshotCount)")
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(.black)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .background(Color.white)
                }
            }
        }
    }
}
