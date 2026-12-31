import SwiftUI

struct StepCounterView: View {
    let steps: Int
    let progress: Double
    @ScaledMetric(relativeTo: .largeTitle) private var countSize = 48
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.appTheme) private var theme

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "figure.walk.motion")
                .font(.title2)
                .foregroundStyle(theme.glow)
            Text(steps, format: .number)
                .font(.system(size: countSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .contentTransition(.numericText(value: Double(steps)))
                .animation(reduceMotion ? nil : .snappy, value: steps)
            Text("steps")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.85))
            Text(progress, format: .percent.precision(.fractionLength(0)))
                .font(.headline)
                .foregroundStyle(theme.glow)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Daily steps")
        .accessibilityValue("\(steps.formatted()) steps, \(Int((progress * 100).rounded())) percent")
    }
}
