import SwiftUI

struct DailyGoalView: View {
    let steps: Int
    let goal: Int
    let progress: Double
    @Environment(\.appTheme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("celebrationsEnabled") private var celebrationsEnabled = true
    @AppStorage("lastCelebration") private var lastCelebration = 0.0
    @State private var celebration = 0

    private var achieved: Bool { steps >= goal }
    private var today: Date { Calendar.autoupdatingCurrent.startOfDay(for: .now) }

    var body: some View {
        VStack(spacing: 18) {
            Text(today, format: .dateTime.weekday(.wide).month(.wide).day())
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.85))

            if typeSize.isAccessibilitySize {
                StepCounterView(steps: steps, progress: progress)
                ProgressView(value: progress).tint(theme.glow)
            } else {
                progressRing
            }

            if achieved {
                Label("Daily goal achieved", systemImage: "trophy.fill")
                    .foregroundStyle(theme.glow)
                    .font(.headline)
                    .symbolEffect(.bounce, options: .repeat(2), value: celebration)
            }

            goalFooter
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 28)
                .fill(Color(red: 0.055, green: 0.08, blue: 0.15))
                .overlay {
                    RoundedRectangle(cornerRadius: 28)
                        .fill(LinearGradient(
                            colors: [theme.companion.opacity(0.36), .clear, theme.glow.opacity(0.17)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ))
                }
        }
        .onChange(of: achieved, initial: true) { _, reached in
            guard reached, celebrationsEnabled, lastCelebration != today.timeIntervalSince1970 else { return }
            lastCelebration = today.timeIntervalSince1970
            if !reduceMotion { celebration += 1 }
        }
        .sensoryFeedback(.success, trigger: celebration)
    }

    private var progressRing: some View {
        Circle()
            .stroke(.white.opacity(0.11), lineWidth: 18)
            .overlay {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [theme.companion, theme.glow, theme.glow, theme.companion],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 18, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .smooth, value: progress)
            }
            .overlay {
                StepCounterView(steps: steps, progress: progress)
                    .padding(20)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 242)
            .padding(10)
    }

    private var goalFooter: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { goalValues }
            VStack(spacing: 8) { goalValues }
        }
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(.white.opacity(0.09), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var goalValues: some View {
        Label {
            Text("Goal: \(goal.formatted())")
        } icon: {
            Image(systemName: "flag.fill").foregroundStyle(theme.glow)
        }
        if !achieved {
            Text("\((goal - steps).formatted()) left")
                .foregroundStyle(.white.opacity(0.8))
        }
    }
}
