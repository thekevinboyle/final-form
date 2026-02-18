import Foundation
import Metal

struct FrozenSnapshot: Identifiable {
    let id = UUID()
    let timestamp: Date
    let pixelData: Data
    let width: Int
    let height: Int
}

class FreezeStore {
    private(set) var snapshots: [FrozenSnapshot] = []
    var onSnapshotAdded: (() -> Void)?

    func freeze(compositeTexture: MTLTexture, textureManager: TextureManager, commandQueue: MTLCommandQueue) {
        let data = textureManager.readback(texture: compositeTexture, commandQueue: commandQueue)
        let snapshot = FrozenSnapshot(
            timestamp: Date(),
            pixelData: data,
            width: compositeTexture.width,
            height: compositeTexture.height
        )
        snapshots.append(snapshot)
        onSnapshotAdded?()
    }

    var latestSnapshot: FrozenSnapshot? {
        snapshots.last
    }
}
