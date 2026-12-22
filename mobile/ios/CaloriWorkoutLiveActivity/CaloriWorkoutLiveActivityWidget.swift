import ActivityKit
import SwiftUI
import WidgetKit

#if canImport(AppIntents)
import AppIntents
#endif

@available(iOS 16.2, *)
struct CaloriWorkoutLiveActivityWidget: Widget {
  private static let obsidianBg = Color(red: 18 / 255, green: 16 / 255, blue: 14 / 255)
  private static let obsidianRestBg = Color(red: 15 / 255, green: 19 / 255, blue: 17 / 255)
  private static let emberPrimary = Color(red: 224 / 255, green: 99 / 255, blue: 36 / 255)
  private static let emberHighlight = Color(red: 242 / 255, green: 139 / 255, blue: 69 / 255)
  private static let emeraldPrimary = Color(red: 37 / 255, green: 122 / 255, blue: 99 / 255)
  private static let emeraldBright = Color(red: 52 / 255, green: 211 / 255, blue: 153 / 255)
  private static let kiboGold = Color(red: 242 / 255, green: 183 / 255, blue: 5 / 255)
  private static let textPrimary = Color(red: 250 / 255, green: 247 / 255, blue: 242 / 255)
  private static let textSecondary = Color(red: 184 / 255, green: 174 / 255, blue: 164 / 255)

  var body: some WidgetConfiguration {
    ActivityConfiguration(for: CaloriWorkoutAttributes.self) { context in
      lockScreenView(context: context)
        .activityBackgroundTint(
          context.state.isResting ? Self.obsidianRestBg : Self.obsidianBg
        )
        .activitySystemActionForegroundColor(Self.textPrimary)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          let accent = context.state.isResting ? Self.emeraldBright : Self.emberHighlight
          HStack(spacing: 5) {
            Circle()
              .fill(accent)
              .frame(width: 7, height: 7)
            Text(context.state.isResting ? (context.state.isTurkish ? "DİNLENME" : "REST") : "CALORI")
              .font(.system(size: 11, weight: .bold, design: .rounded))
              .foregroundColor(accent)
          }
          .padding(.leading, 4)
        }

        DynamicIslandExpandedRegion(.trailing) {
          timerLabel(context: context, fontSize: 13)
            .padding(.trailing, 4)
        }

        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
              Text(
                context.state.isSuperset
                  ? "⚡ \(context.state.exerciseTitle)"
                  : context.state.exerciseTitle
              )
              .font(.system(size: 14, weight: .bold, design: .rounded))
              .foregroundColor(Self.textPrimary)
              .lineLimit(1)

              Spacer(minLength: 6)

              if !context.state.isFinished {
                Text("SET \(context.state.currentSet)/\(context.state.totalSets)")
                  .font(.system(size: 11, weight: .bold, design: .rounded))
                  .monospacedDigit()
                  .foregroundColor(context.state.isResting ? Self.emeraldBright : Self.emberHighlight)
              }
            }

            if !context.state.detailText.isEmpty {
              Text(context.state.detailText)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(Self.textSecondary)
                .lineLimit(1)
            }

            progressBar(state: context.state)

            if !context.state.isFinished {
              actionButtonsRow(state: context.state, compact: true)
            }
          }
          .padding(.horizontal, 4)
          .padding(.top, 2)
        }
      } compactLeading: {
        let accent = context.state.isResting ? Self.emeraldBright : Self.emberHighlight
        HStack(spacing: 4) {
          Circle()
            .fill(accent)
            .frame(width: 7, height: 7)
          Text(
            context.state.isFinished
              ? "✓"
              : "\(context.state.currentSet)/\(context.state.totalSets)"
          )
          .font(.system(size: 12, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundColor(Self.textPrimary)
        }
      } compactTrailing: {
        timerLabel(context: context, fontSize: 12)
      } minimal: {
        let accent = context.state.isResting ? Self.emeraldBright : Self.emberHighlight
        ZStack {
          Circle()
            .stroke(Color.white.opacity(0.18), lineWidth: 2.5)
          Circle()
            .trim(from: 0, to: context.state.progressFraction)
            .stroke(accent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            .rotationEffect(.degrees(-90))
          Text("\(context.state.currentSet)")
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(Self.textPrimary)
        }
        .padding(2)
      }
    }
  }

  @ViewBuilder
  private func lockScreenView(context: ActivityViewContext<CaloriWorkoutAttributes>) -> some View {
    let state = context.state
    let isRest = state.isResting && !state.isFinished
    let isTr = state.isTurkish

    ZStack {
      // Subtle radial Obsidian Amber / Emerald sheen
      RadialGradient(
        gradient: Gradient(colors: [
          (isRest ? Self.emeraldPrimary : Self.emberPrimary).opacity(0.24),
          Color.clear,
        ]),
        center: .topLeading,
        startRadius: 8,
        endRadius: 210
      )

      VStack(alignment: .leading, spacing: 10) {
        // Header Row
        HStack(alignment: .center) {
          if isRest {
            HStack(spacing: 6) {
              Circle()
                .fill(Self.emeraldBright)
                .frame(width: 7, height: 7)
              Text("\(isTr ? "DİNLENME" : "REST") • \(context.attributes.workoutTitle.uppercased())")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundColor(Self.emeraldBright)
                .lineLimit(1)
            }
          } else if state.isSuperset && !state.isFinished {
            HStack(spacing: 4) {
              Text(isTr ? "⚡ SÜPER SET" : "⚡ SUPERSET")
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundColor(Self.kiboGold)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Self.kiboGold.opacity(0.18))
                .clipShape(Capsule())
            }
          } else {
            HStack(spacing: 6) {
              Circle()
                .fill(state.isFinished ? Self.emeraldBright : Self.emberPrimary)
                .frame(width: 7, height: 7)
              Text("CALORI • \(context.attributes.workoutTitle.uppercased())")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundColor(Self.textSecondary)
                .lineLimit(1)
            }
          }

          Spacer(minLength: 8)
          timerLabel(context: context, fontSize: isRest ? 14 : 12.5)
        }

        // Main Exercise Row
        if state.isFinished {
          VStack(alignment: .leading, spacing: 4) {
            Text(isTr ? "Antrenman Tamamlandı 🎉" : "Workout Complete 🎉")
              .font(.system(size: 16, weight: .bold, design: .rounded))
              .foregroundColor(Self.textPrimary)
            Text(
              isTr
                ? "Tüm \(state.plannedSetsTotal)/\(state.plannedSetsTotal) set bitti. Kaydetmek için CALORI'yi aç."
                : "All \(state.plannedSetsTotal)/\(state.plannedSetsTotal) sets done. Open CALORI to save."
            )
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundColor(Self.textSecondary)
            .lineLimit(2)
          }
        } else {
          HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
              Text(
                isRest
                  ? "\(isTr ? "Sıradaki: " : "Up next: ")\(state.exerciseTitle)"
                  : state.exerciseTitle
              )
              .font(.system(size: 15.5, weight: .bold, design: .rounded))
              .foregroundColor(Self.textPrimary)
              .lineLimit(2)

              if !state.detailText.isEmpty {
                Text(state.detailText)
                  .font(.system(size: 12.5, weight: .medium, design: .rounded))
                  .monospacedDigit()
                  .foregroundColor(Self.textSecondary)
                  .lineLimit(1)
              }
            }

            Spacer(minLength: 6)

            Text("SET \(state.currentSet)/\(state.totalSets)")
              .font(.system(size: 11.5, weight: .bold, design: .rounded))
              .monospacedDigit()
              .foregroundColor(isRest ? Self.emeraldBright : Self.emberHighlight)
              .padding(.horizontal, 10)
              .padding(.vertical, 5)
              .background(
                (isRest ? Self.emeraldPrimary : Self.emberPrimary).opacity(0.24)
              )
              .overlay(
                Capsule()
                  .stroke((isRest ? Self.emeraldBright : Self.emberHighlight).opacity(0.35), lineWidth: 1)
              )
              .clipShape(Capsule())
          }
        }

        // Progress Bar + Set Counter
        VStack(spacing: 4) {
          progressBar(state: state)
          HStack {
            Text(isTr ? "Toplam İlerleme" : "Total Progress")
              .font(.system(size: 11, weight: .medium, design: .rounded))
              .foregroundColor(Self.textSecondary.opacity(0.85))
            Spacer()
            Text("\(state.completedSetsTotal)/\(state.plannedSetsTotal) \(isTr ? "set" : "sets") (%\(state.progressPercent))")
              .font(.system(size: 11, weight: .semibold, design: .rounded))
              .monospacedDigit()
              .foregroundColor(Self.textSecondary)
          }
        }

        // Interactive 1-Tap Action Row (iOS 17+)
        if !state.isFinished {
          actionButtonsRow(state: state, compact: false)
        }
      }
      .padding(16)
    }
  }

  @ViewBuilder
  private func timerLabel(
    context: ActivityViewContext<CaloriWorkoutAttributes>,
    fontSize: CGFloat
  ) -> some View {
    if let restEnd = context.state.restEndDate, context.state.isResting, !context.state.isFinished {
      if restEnd > Date() {
        Text(timerInterval: Date()...restEnd, countsDown: true)
          .font(.system(size: fontSize, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundColor(Self.emeraldBright)
          .frame(minWidth: 44, alignment: .trailing)
      } else {
        Text("0:00")
          .font(.system(size: fontSize, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundColor(Self.emeraldBright)
      }
    } else {
      Text(context.attributes.startedAtDate, style: .timer)
        .font(.system(size: fontSize, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .foregroundColor(Self.textPrimary.opacity(0.8))
        .frame(minWidth: 44, alignment: .trailing)
    }
  }

  @ViewBuilder
  private func progressBar(state: CaloriWorkoutAttributes.ContentState) -> some View {
    let isRest = state.isResting || state.isFinished
    GeometryReader { geo in
      ZStack(alignment: .leading) {
        Capsule()
          .fill(Color.white.opacity(0.12))
          .frame(height: 6)
        Capsule()
          .fill(
            LinearGradient(
              colors: isRest
                ? [Self.emeraldPrimary, Self.emeraldBright]
                : [Self.emberPrimary, Self.emberHighlight],
              startPoint: .leading,
              endPoint: .trailing
            )
          )
          .frame(
            width: max(6, geo.size.width * CGFloat(state.progressFraction)),
            height: 6
          )
      }
    }
    .frame(height: 6)
  }

  @ViewBuilder
  private func actionButtonsRow(
    state: CaloriWorkoutAttributes.ContentState,
    compact: Bool
  ) -> some View {
    #if canImport(AppIntents)
    if #available(iOS 17.0, *) {
      let isTr = state.isTurkish
      let vPad: CGFloat = compact ? 7 : 9

      if state.isResting {
        HStack(spacing: 8) {
          Button(intent: StartOrExtendRestIntent(seconds: 30)) {
            Text("+30sn")
              .font(.system(size: 12, weight: .bold, design: .rounded))
              .foregroundColor(Self.emeraldBright)
              .padding(.horizontal, 12)
              .padding(.vertical, vPad)
              .background(Self.emeraldPrimary.opacity(0.32))
              .overlay(
                Capsule().stroke(Self.emeraldBright.opacity(0.35), lineWidth: 1)
              )
              .clipShape(Capsule())
          }
          .buttonStyle(.plain)

          Button(intent: SkipRestIntent()) {
            Text(isTr ? "Dinlenmeyi Geç" : "Skip Rest")
              .font(.system(size: 12, weight: .semibold, design: .rounded))
              .foregroundColor(Self.textPrimary)
              .frame(maxWidth: .infinity)
              .padding(.vertical, vPad)
              .background(Color.white.opacity(0.11))
              .clipShape(Capsule())
          }
          .buttonStyle(.plain)

          Button(intent: CompleteWorkoutSetIntent()) {
            Text(isTr ? "✓ Bitir" : "✓ Done")
              .font(.system(size: 12, weight: .bold, design: .rounded))
              .foregroundColor(.white)
              .padding(.horizontal, 14)
              .padding(.vertical, vPad)
              .background(
                LinearGradient(
                  colors: [Self.emberPrimary, Self.emberHighlight],
                  startPoint: .leading,
                  endPoint: .trailing
                )
              )
              .clipShape(Capsule())
          }
          .buttonStyle(.plain)
        }
      } else {
        HStack(spacing: 8) {
          Button(intent: CompleteWorkoutSetIntent()) {
            Text(
              state.isSuperset
                ? (isTr ? "✓ Süper Seti Bitir" : "✓ Finish Superset")
                : (isTr ? "✓ Seti Bitir" : "✓ Finish Set")
            )
            .font(.system(size: 12.5, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, vPad)
            .background(
              LinearGradient(
                colors: [Self.emberPrimary, Self.emberHighlight],
                startPoint: .leading,
                endPoint: .trailing
              )
            )
            .clipShape(Capsule())
          }
          .buttonStyle(.plain)

          if !compact {
            Button(intent: StartOrExtendRestIntent(seconds: 90)) {
              Text(isTr ? "⏱ Dinlen" : "⏱ Rest")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(Self.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, vPad)
                .background(Color.white.opacity(0.11))
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
          }

          Button(intent: SkipWorkoutExerciseIntent()) {
            Text(compact ? (isTr ? "⏭ Sonraki" : "⏭ Next") : "⏭")
              .font(.system(size: 12, weight: .semibold, design: .rounded))
              .foregroundColor(Self.textPrimary)
              .padding(.horizontal, 12)
              .padding(.vertical, vPad)
              .background(Color.white.opacity(0.11))
              .clipShape(Capsule())
          }
          .buttonStyle(.plain)
        }
      }
    }
    #endif
  }
}
