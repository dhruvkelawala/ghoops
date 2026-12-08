import SwiftUI
import GHealthCore

/// HOW HARD IT FELT: one session's rating, 0 to 10, on a meter (effort-rating-spec.md §14.2, direction 2).
/// Letting go saves and closes; there is no commit.
struct EffortRatingSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let workout: Workout
    @State private var value: Int?
    @State private var saving = false
    @State private var saved = 0
    @State private var saveError: String?

    var body: some View {
        GoopTaskSheet(title: "HOW HARD IT FELT", closeIdentifier: "rating-close", fitted: true) {
            VStack(spacing: 0) {
                if let saveError { GoopBanner(text: saveError, symbol: "exclamationmark.triangle", tone: .caution).padding(.top, 4).accessibilityIdentifier("rating-error") }
                Text(value.map { "\($0)" } ?? "—").goop(.scoreLive).foregroundStyle(value == nil ? Goop.Color.text2 : Goop.Color.text1)
                    .frame(height: 76).padding(.top, 20).accessibilityHidden(true).accessibilityIdentifier("rating-number")
                Group {
                    if let value {
                        Text(EffortScale.word(value) ?? "").goop(.labelWorkoutTitle).foregroundStyle(Goop.Color.text1).textCase(.uppercase)
                    } else {
                        Text("How hard was the whole session?").goop(.bodyMid).foregroundStyle(Goop.Color.legendText).multilineTextAlignment(.center)
                    }
                }.frame(maxWidth: .infinity, minHeight: 20).accessibilityHidden(true)
                GoopEffortMeter(value: $value, stored: workout.rpe) { save($0) }.allowsHitTesting(!saving)
                Text("Your rating stays on \(model.hostName.phrase). It doesn't change Strain.").goop(.bodySmall).foregroundStyle(Goop.Color.text2)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 10)
            }
        }
        .sensoryFeedback(.success, trigger: saved)
        .accessibilityElement(children: .contain).accessibilityIdentifier("rating-sheet")
        .onAppear {
            if value == nil { value = workout.rpe }
            #if DEBUG
            // A still of the meter mid-slide for captures: the value a finger would show, unsaved.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-GHealthRatingValue"), args.indices.contains(i + 1), let preview = Int(args[i + 1]) { value = preview }
            #endif
        }
    }

    private func save(_ rpe: Int) {
        guard !saving else { return }
        guard rpe != workout.rpe else { dismiss(); return }
        saving = true
        let change = ChangeBuilder.rate(workout, rpe: rpe, serverURL: model.changeServerURL, now: .now)
        Task {
            do {
                try await model.submit(change)
                saveError = nil
                saved += 1
                try? await Task.sleep(for: .milliseconds(250))
                dismiss()
            } catch {
                saveError = ErrorCopy.message(error, context: .saveRating, protectedDataAvailable: UIApplication.shared.isProtectedDataAvailable, host: model.hostName)
                saving = false
            }
        }
    }
}
