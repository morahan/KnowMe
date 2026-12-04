import Foundation

/// Everything the watch keeps. Mirrors `WatchState` in src/lib/watch/reference.ts.
struct WatchState: Codable, Equatable {
  var watchId: String
  var linked = false
  var nextSeq = 1
  /// Presets picked on the watch. Kept for good: they name habits in changes the phone has not confirmed.
  var localHabits: [LocalHabit] = []
  var outbox: [WatchChange] = []
  /// The last PhoneDoc applied. Nil until the first one arrives.
  var phone: PhoneDoc?

  mutating func pickHabits(_ habits: [LocalHabit]) {
    for habit in habits where !localHabits.contains(where: { $0.habitKind == habit.habitKind }) {
      localHabits.append(habit)
      outbox.append(.habit(seq: nextSeq, habit: habit))
      nextSeq += 1
    }
  }

  mutating func logMoment(_ moment: WatchMoment) {
    outbox.append(.moment(seq: nextSeq, moment: moment))
    nextSeq += 1
  }

  mutating func link() { linked = true }
  mutating func notNow() { linked = false }

  /// Takes the phone's copy. Only a linked watch does; a new phone install asks again.
  mutating func apply(_ doc: PhoneDoc) {
    guard linked else { return }
    if let phone, phone.phoneId != doc.phoneId {
      linked = false
      return
    }
    let acked = doc.ack?.watchId == watchId ? doc.ack?.seq ?? 0 : 0
    phone = doc
    outbox.removeAll { $0.seq <= acked }
  }

  /// What the watch publishes. Nothing but its id leaves the watch before Link.
  var watchDoc: WatchDoc {
    WatchDoc(watchId: watchId, linked: linked, outbox: linked ? Array(outbox.prefix(maxOutboxPerDoc)) : [])
  }
}
