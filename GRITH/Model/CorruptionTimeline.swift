import Foundation

struct CorruptionTimeline {
    var startDate: Date = Date()
    var elapsedFrames: UInt64 = 0
    var lastSaveDate: Date?

    var elapsedSeconds: Double {
        return Double(elapsedFrames) / 120.0
    }

    mutating func advanceFrame() {
        elapsedFrames += 1
    }

    mutating func advanceForReopenDrift() {
        guard let saved = lastSaveDate else { return }
        let secondsSinceSave = Date().timeIntervalSince(saved)
        let driftFrames = UInt64(secondsSinceSave * 30.0) // 30fps equivalent drift rate
        elapsedFrames += driftFrames
        lastSaveDate = Date()
    }
}
