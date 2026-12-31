import SwiftUI

struct GoalsSectionView: View {
    @Environment(StepModel.self) private var stepModel
    @Environment(\.appTheme) private var theme
    @ScaledMetric private var presetWidth = 68

    private let goalPresets = [6_000, 8_000, 10_000, 12_000]

    var body: some View {
        Section {
            Stepper(value: goalBinding, in: 1_000...100_000, step: 500) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daily step goal")
                    Text(stepModel.goalSteps, format: .number)
                        .font(.system(.title, design: .rounded, weight: .bold))
                        .foregroundStyle(theme.accent)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Quick choices")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: presetWidth), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(goalPresets, id: \.self) { goal in
                        presetButton(for: goal)
                    }
                }
            }
            .padding(.vertical, 4)
        } header: {
            Text("Daily goal")
        } footer: {
            Text("Your goal is saved automatically and used to calculate today’s progress.")
        }
    }

    private func presetButton(for goal: Int) -> some View {
        Button {
            Task {
                await stepModel.updateGoal(goal)
            }
        } label: {
            Text(goal, format: .number)
                .font(.subheadline.bold())
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(theme.accent.opacity(goal == stepModel.goalSteps ? 0.16 : 0.04), in: .rect(cornerRadius: 12))
                .overlay {
                    if goal == stepModel.goalSteps {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(theme.accent, lineWidth: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(goal == stepModel.goalSteps ? .isSelected : [])
        .accessibilityLabel("Set daily goal to \(goal.formatted()) steps")
    }

    private var goalBinding: Binding<Int> {
        Binding(
            get: { stepModel.goalSteps },
            set: { goal in
                Task {
                    await stepModel.updateGoal(goal)
                }
            }
        )
    }
}
