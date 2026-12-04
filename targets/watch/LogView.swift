import SwiftUI
import WatchKit

/// One question per page. Back leaves without saving.
struct LogView: View {
  private enum Step { case habit, intensity, context, feelings, outcome, helpers, noted }

  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss
  @State private var chosenStep: Step?
  @State private var habitId: String?
  @State private var intensity = AppModel.startIntensity
  @State private var context = "home"
  @State private var feelings: Set<String> = []
  @State private var helpers: Set<String> = []

  var body: some View {
    let screen = model.screen
    let habit = screen.habits.first { $0.id == habitId } ?? screen.habits.first
    let step = chosenStep ?? (screen.habits.count > 1 ? .habit : .intensity)
    Group {
      switch step {
      case .habit:
        Page(title: Copy.logHabit) {
          ForEach(screen.habits) { option in
            Chip(label: option.label) {
              habitId = option.id
              go(.intensity)
            }
          }
        }
      case .intensity:
        IntensityPage(title: Copy.logIntensity, value: $intensity, action: Copy.next) { go(.context) }
      case .context:
        Page(title: Copy.logContext) {
          ForEach(Copy.contexts, id: \.self) { option in
            Chip(label: option) {
              context = option
              go(.feelings)
            }
          }
        }
      case .feelings:
        Page(title: Copy.logFeelings) {
          tags(screen.feelingTags, in: $feelings)
          PrimaryButton(label: feelings.isEmpty ? Copy.skip : Copy.next) { go(.outcome) }
            .padding(.top, Brand.spaceSm)
        }
      case .outcome:
        Page(title: habit?.question) {
          // Yes and No look the same: an answer is an observation, not a verdict.
          HStack(spacing: Brand.spaceSm) {
            Chip(label: Copy.yes) { save(habit, outcome: "used") }
            Chip(label: Copy.no) { go(.helpers) }
          }
          .padding(.top, Brand.spaceSm)
        }
      case .helpers:
        Page(title: Copy.logHelpers) {
          tags(screen.helperTags, in: $helpers)
          PrimaryButton(label: Copy.save) { save(habit, outcome: "rode_it_out") }
            .padding(.top, Brand.spaceSm)
        }
      case .noted:
        Text(Copy.noted).font(.headline).foregroundStyle(Brand.text)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
          .containerBackground(Brand.bg, for: .navigation)
          .task {
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { dismiss() }
          }
      }
    }
    .transition(.opacity)
    .id(step)
  }

  private func go(_ next: Step) {
    withAnimation(.easeOut(duration: Brand.baseSeconds)) { chosenStep = next }
  }

  private func tags(_ all: [String], in picked: Binding<Set<String>>) -> some View {
    ForEach(all, id: \.self) { tag in
      Chip(label: tag, selected: picked.wrappedValue.contains(tag)) {
        if picked.wrappedValue.contains(tag) { picked.wrappedValue.remove(tag) } else { picked.wrappedValue.insert(tag) }
      }
    }
  }

  private func save(_ habit: ScreenHabit?, outcome: String) {
    guard let habit else { return }
    let screen = model.screen
    model.logMoment(
      habitId: habit.id, intensity: intensity, context: context,
      feelings: screen.feelingTags.filter(feelings.contains), outcome: outcome,
      helpers: outcome == "rode_it_out" ? screen.helperTags.filter(helpers.contains) : [])
    WKInterfaceDevice.current().play(.success)
    go(.noted)
  }
}
