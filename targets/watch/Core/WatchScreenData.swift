import Foundation

struct ScreenHabit: Codable, Equatable, Identifiable {
  var id: String
  var label: String
  var question: String
  var daysSince: Int
  var topHelpers: [String]
  var reasons: [String]
}

struct ScreenMoment: Codable, Equatable, Identifiable {
  var id: String
  var habitId: String
  var created_at: String
  var intensity: Int
}

struct ScreenDefaults {
  var presetLabels: [String: String]
  var presetQuestions: [String: String]
  var feelingTags: [String]
  var helperTags: [String]
}

/// What the screens show, derived from the state. Mirrors `view` in src/lib/watch/reference.ts.
struct WatchScreenData: Codable, Equatable {
  var habits: [ScreenHabit]
  var today: [ScreenMoment]
  var feelingTags: [String]
  var helperTags: [String]

  init(state: WatchState, now: Date, defaults: ScreenDefaults, timeZone: TimeZone = .current) {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    func daysBetween(_ fromIso: String, _ to: Date) -> Int {
      guard let from = Timestamp.date(fromIso) else { return 0 }
      let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: from), to: calendar.startOfDay(for: to)).day ?? 0
      return max(0, days)
    }

    let phoneHabits = state.phone?.habits ?? []
    var pendingHabitIds = Set<String>()
    for case .habit(_, let habit) in state.outbox { pendingHabitIds.insert(habit.id) }
    // Before the first PhoneDoc every local habit shows. After it, only those the phone has not confirmed and does not already track.
    let localOnly = state.localHabits.filter { local in
      (state.phone == nil || pendingHabitIds.contains(local.id)) && !phoneHabits.contains { $0.kind == local.habitKind }
    }

    /// The habit a moment belongs to, as shown: the phone's habit wins over a local one of the same kind.
    func resolve(_ habitId: String) -> String? {
      if phoneHabits.contains(where: { $0.id == habitId }) { return habitId }
      guard let local = state.localHabits.first(where: { $0.id == habitId }) else { return nil }
      if let samePreset = phoneHabits.first(where: { $0.kind == local.habitKind }) { return samePreset.id }
      return localOnly.contains { $0.id == habitId } ? habitId : nil
    }

    var seen = Set<String>()
    var moments: [PhoneDocMoment] = []
    func add(_ m: PhoneDocMoment) {
      guard let habitId = resolve(m.habit_id), !seen.contains(m.id) else { return }
      seen.insert(m.id)
      var shown = m
      shown.habit_id = habitId
      moments.append(shown)
    }
    for case .moment(_, let m) in state.outbox {
      add(PhoneDocMoment(id: m.id, habit_id: m.habit_id, created_at: m.created_at, intensity: m.intensity, outcome: m.outcome, helpers: m.helpers))
    }
    for m in state.phone?.moments ?? [] { add(m) }
    // Newest first; id breaks ties so every platform walks the same order.
    moments.sort { $0.created_at == $1.created_at ? $0.id < $1.id : $0.created_at > $1.created_at }

    func topHelpers(_ habitId: String) -> [String] {
      var order: [String] = []
      var counts: [String: Int] = [:]
      for m in moments where m.habit_id == habitId && m.outcome == "rode_it_out" {
        for helper in m.helpers {
          if counts[helper] == nil { order.append(helper) }
          counts[helper, default: 0] += 1
        }
      }
      // Equal counts keep first-seen order.
      let ranked = order.enumerated().sorted { a, b in
        counts[a.element]! == counts[b.element]! ? a.offset < b.offset : counts[a.element]! > counts[b.element]!
      }
      return ranked.prefix(3).map(\.element)
    }
    func reasons(_ habitId: String) -> [String] {
      let all = (state.phone?.reasons ?? []).enumerated().sorted { a, b in
        a.element.sort_order == b.element.sort_order ? a.offset < b.offset : a.element.sort_order < b.element.sort_order
      }.map(\.element)
      let own = all.filter { $0.habit_id == habitId }
      return (own.isEmpty ? all.filter { $0.habit_id == nil } : own).map(\.text)
    }
    func daysSince(_ habitId: String, _ createdAt: String, _ lastUsedAt: String?) -> Int {
      var from = lastUsedAt
      for m in moments where m.habit_id == habitId && m.outcome == "used" && (from == nil || m.created_at > from!) {
        from = m.created_at
      }
      return daysBetween(from ?? createdAt, now)
    }

    habits = phoneHabits.map { p in
      ScreenHabit(id: p.id, label: p.label, question: p.question,
                  daysSince: daysSince(p.id, p.created_at, p.last_used_at), topHelpers: topHelpers(p.id), reasons: reasons(p.id))
    } + localOnly.map { l in
      ScreenHabit(id: l.id, label: defaults.presetLabels[l.habitKind] ?? l.habitKind, question: defaults.presetQuestions[l.habitKind] ?? "",
                  daysSince: daysSince(l.id, l.created_at, nil), topHelpers: topHelpers(l.id), reasons: reasons(l.id))
    }
    today = moments
      .filter { m in Timestamp.date(m.created_at).map { calendar.isDate($0, inSameDayAs: now) } ?? false }
      .map { ScreenMoment(id: $0.id, habitId: $0.habit_id, created_at: $0.created_at, intensity: $0.intensity) }
    feelingTags = state.phone?.feelingTags ?? defaults.feelingTags
    helperTags = state.phone?.helperTags ?? defaults.helperTags
  }
}

/// Timestamps in the exact form the phone writes (`Date.toISOString()` in JavaScript), so the two sort together as text.
enum Timestamp {
  private static let formatter: DateFormatter = {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = TimeZone(identifier: "UTC")
    f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
    return f
  }()
  private static let lock = NSLock()

  static func string(_ date: Date) -> String {
    lock.lock(); defer { lock.unlock() }
    return formatter.string(from: date)
  }

  static func date(_ iso: String) -> Date? {
    lock.lock(); defer { lock.unlock() }
    return formatter.date(from: iso)
  }
}
