import SwiftUI

struct DialControl: View {
    let label: String
    @Binding var value: Float
    var range: ClosedRange<Float> = 0...1

    @State private var lastAngle: Double = 0

    private var normalizedValue: Double {
        Double((value - range.lowerBound) / (range.upperBound - range.lowerBound))
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                // Track arc
                Circle()
                    .trim(from: 0.15, to: 0.85)
                    .rotation(.degrees(90))
                    .stroke(Color.gray.opacity(0.3), lineWidth: 3)
                    .frame(width: 40, height: 40)

                // Value arc
                Circle()
                    .trim(from: 0.15, to: 0.15 + 0.7 * normalizedValue)
                    .rotation(.degrees(90))
                    .stroke(Color.white, lineWidth: 3)
                    .frame(width: 40, height: 40)

                // Indicator dot
                let angle = Angle.degrees(90 + 360 * (0.15 + 0.7 * normalizedValue))
                Circle()
                    .fill(Color.white)
                    .frame(width: 8, height: 8)
                    .offset(
                        x: 20 * cos(CGFloat(angle.radians)),
                        y: 20 * sin(CGFloat(angle.radians))
                    )
            }
            .frame(width: 48, height: 48)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let center = CGPoint(x: 24, y: 24)
                        let delta = CGPoint(
                            x: gesture.location.x - center.x,
                            y: gesture.location.y - center.y
                        )
                        let currentAngle = atan2(delta.y, delta.x)
                        let angleDelta = currentAngle - lastAngle

                        if abs(angleDelta) < .pi {
                            let sensitivity: Float = 0.15
                            let change = Float(angleDelta) * sensitivity * (range.upperBound - range.lowerBound)
                            value = min(max(value + change, range.lowerBound), range.upperBound)
                        }
                        lastAngle = currentAngle
                    }
            )

            Text(label)
                .font(BrutalistTheme.labelFont)
                .foregroundColor(.gray)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }
}
