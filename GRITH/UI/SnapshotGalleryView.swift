import SwiftUI

struct SnapshotGalleryView: View {
    let snapshots: [FrozenSnapshot]
    let onExport: (FrozenSnapshot) -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("FROZEN SNAPSHOTS")
                    .font(BrutalistTheme.titleFont)
                    .foregroundColor(.white)
                    .textCase(.uppercase)

                Spacer()

                Button(action: onDismiss) {
                    Text("CLOSE")
                        .font(BrutalistTheme.labelFont)
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .border(Color.white, width: 1)
                }
            }
            .padding(12)

            if snapshots.isEmpty {
                Text("NO SNAPSHOTS YET")
                    .font(BrutalistTheme.labelFont)
                    .foregroundColor(.gray)
                    .padding(40)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(snapshots.enumerated().reversed()), id: \.element.id) { _, snapshot in
                            VStack(spacing: 4) {
                                Rectangle()
                                    .fill(Color.gray.opacity(0.3))
                                    .frame(width: 120, height: 80)
                                    .overlay(
                                        Text(formatDate(snapshot.timestamp))
                                            .font(BrutalistTheme.labelFont)
                                            .foregroundColor(.white)
                                    )
                                    .border(Color.white, width: 1)

                                Button(action: { onExport(snapshot) }) {
                                    Text("EXPORT PNG")
                                        .font(BrutalistTheme.labelFont)
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.white)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
        }
        .padding(.bottom, 12)
        .background(Color.black.opacity(0.95))
        .border(Color.gray.opacity(0.5), width: BrutalistTheme.borderWidth)
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}
