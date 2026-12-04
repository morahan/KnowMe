import SwiftUI
import WatchKit

/// The urge screen: your reasons, what has helped, a slow breath on the wrist, then one question.
struct InItView: View {
  @EnvironmentObject private var model: AppModel
  @Environment(\.dismiss) private var dismiss
  @State private var checking = false
  @State private var intensity = AppModel.startIntensity
  @State private var runtime = RuntimeSession()
  @State private var page = SessionPage.words

  var body: some View {
    let habits = model.screen.habits
    // One container, so leaving the screen ends the session and swapping its pages does not.
    ZStack {
      if let session = model.session, let habit = habits.first(where: { $0.id == session.habitId }) {
        if checking {
          IntensityPage(title: Copy.whereNow, value: $intensity, action: Copy.save) {
            // Same record as the phone's I'm in it.
            model.logMoment(habitId: habit.id, intensity: intensity, outcome: "rode_it_out")
            WKInterfaceDevice.current().play(.success)
            dismiss()
          }
          .transition(.opacity)
        } else {
          TabView(selection: $page) {
            if !habit.reasons.isEmpty || !habit.topHelpers.isEmpty {
              WordsPage(habit: habit) {
                withAnimation(.easeOut(duration: Brand.baseSeconds)) { page = .breath }
              }
              .tag(SessionPage.words)
            }
            BreathPage(endsAt: session.endsAt) { finish() }.tag(SessionPage.breath)
          }
          .tabViewStyle(.verticalPage)
          .navigationTitle(habits.count > 1 ? habit.label : "")
          .task(id: session.endsAt) {
            // Against the clock, so time with the wrist down still counts.
            try? await Task.sleep(for: .seconds(max(0, session.endsAt.timeIntervalSinceNow)))
            if !Task.isCancelled { finish() }
          }
          .onAppear { runtime.start() }
          .onDisappear { runtime.stop() }
        }
      } else {
        Page(title: Copy.logHabit) {
          ForEach(habits) { habit in
            Chip(label: habit.label) { model.startSession(habitId: habit.id) }
          }
        }
      }
    }
    .containerBackground(Brand.bg, for: .navigation)
    .onAppear {
      if model.session == nil, habits.count == 1 { model.startSession(habitId: habits[0].id) }
    }
    .onDisappear { model.endSession() }
  }

  private func finish() {
    withAnimation(.easeOut(duration: Brand.baseSeconds)) { checking = true }
  }
}

private enum SessionPage { case words, breath }

/// Your own words first. Next, or a swipe, moves on to the breath.
private struct WordsPage: View {
  let habit: ScreenHabit
  let onNext: () -> Void
  @State private var shown = 0

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Brand.spaceSm) {
        if !habit.reasons.isEmpty {
          Quiet(text: Copy.yourReasons)
          ForEach(Array(habit.reasons.enumerated()), id: \.offset) { index, reason in
            Text(reason).font(.body).foregroundStyle(Brand.text).opacity(index < shown ? 1 : 0)
          }
        }
        if !habit.topHelpers.isEmpty {
          Quiet(text: Copy.whatHelps).padding(.top, Brand.spaceSm)
          Text(habit.topHelpers.joined(separator: " · ")).font(.body).foregroundStyle(Brand.text)
        }
        PrimaryButton(label: Copy.next, action: onNext).padding(.top, Brand.spaceSm)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Brand.spaceXs)
      .privacySensitive()
    }
    .task {
      // One at a time, slowly.
      for index in habit.reasons.indices {
        try? await Task.sleep(for: .seconds(Brand.slowSeconds))
        withAnimation(.easeOut(duration: Brand.slowSeconds)) { shown = index + 1 }
      }
    }
  }
}

/// 4 seconds in, 6 seconds out, with a tap on the wrist at each turn. Still when Reduce Motion is on.
private struct BreathPage: View {
  let endsAt: Date
  let onThrough: () -> Void
  @State private var inhaled = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack(spacing: Brand.spaceSm) {
      GeometryReader { room in
        // A layer at scale 1 fills the room. The faint outer layers spill past it.
        let base = min(room.size.width, room.size.height)
        ZStack {
          ForEach(Array(Brand.breathLayers.enumerated()), id: \.offset) { _, layer in
            Circle().fill(Brand.accent)
              .opacity(inhaled ? layer.opacityIn : layer.opacityOut)
              .frame(width: base, height: base)
              .scaleEffect(inhaled && !reduceMotion ? layer.scaleIn : layer.scaleOut)
          }
          VStack(spacing: 0) {
            Text(inhaled ? Copy.breatheIn : Copy.breatheOut).font(.body).foregroundStyle(Brand.text)
              .contentTransition(.opacity)
              // The word turns at once; only the circle takes the whole breath.
              .transaction { $0.animation = .easeOut(duration: Brand.baseSeconds) }
            Text(timerInterval: min(Date(), endsAt)...endsAt, countsDown: true)
              .font(.footnote).monospacedDigit().foregroundStyle(Brand.muted)
          }
        }
        .frame(width: room.size.width, height: room.size.height)
      }
      // The top bar holds only Back and the clock, so the circle may use that room.
      .ignoresSafeArea(edges: .top)
      .accessibilityElement(children: .combine)
      PrimaryButton(label: Copy.through, action: onThrough)
    }
    .task {
      let wrist = WKInterfaceDevice.current()
      while !Task.isCancelled {
        wrist.play(.directionUp)
        withAnimation(.easeInOut(duration: Brand.breathInSeconds)) { inhaled = true }
        try? await Task.sleep(for: .seconds(Brand.breathInSeconds))
        if Task.isCancelled { break }
        wrist.play(.directionDown)
        withAnimation(.easeInOut(duration: Brand.breathOutSeconds)) { inhaled = false }
        try? await Task.sleep(for: .seconds(Brand.breathOutSeconds))
      }
    }
  }
}

/// Asks the system to keep the breath going with the wrist down. If it says no, the breath still runs while the screen is on.
private final class RuntimeSession: NSObject, WKExtendedRuntimeSessionDelegate {
  private var session: WKExtendedRuntimeSession?

  func start() {
    guard session == nil else { return }
    let started = WKExtendedRuntimeSession()
    started.delegate = self
    started.start()
    session = started
  }

  func stop() {
    session?.invalidate()
    session = nil
  }

  func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}
  func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}
  func extendedRuntimeSession(_ extendedRuntimeSession: WKExtendedRuntimeSession, didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
    session = nil
  }
}
