import Foundation

// The watch link documents. Mirrors src/lib/watch/contract.ts field for field.

struct LocalHabit: Codable, Equatable {
  var id: String
  var habitKind: String
  var created_at: String
}

struct WatchMoment: Codable, Equatable {
  var id: String
  var habit_id: String
  var created_at: String
  var intensity: Int
  var context: String
  var feelings: [String]
  var outcome: String
  var helpers: [String]
}

enum WatchChange: Codable, Equatable {
  case habit(seq: Int, habit: LocalHabit)
  case moment(seq: Int, moment: WatchMoment)

  var seq: Int {
    switch self {
    case .habit(let seq, _), .moment(let seq, _): return seq
    }
  }

  private enum Keys: String, CodingKey { case seq, kind }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: Keys.self)
    let seq = try c.decode(Int.self, forKey: .seq)
    switch try c.decode(String.self, forKey: .kind) {
    case "habit": self = .habit(seq: seq, habit: try LocalHabit(from: decoder))
    case "moment": self = .moment(seq: seq, moment: try WatchMoment(from: decoder))
    default: throw DecodingError.dataCorruptedError(forKey: .kind, in: c, debugDescription: "unknown change kind")
    }
  }

  func encode(to encoder: Encoder) throws {
    var c = encoder.container(keyedBy: Keys.self)
    try c.encode(seq, forKey: .seq)
    switch self {
    case .habit(_, let habit):
      try c.encode("habit", forKey: .kind)
      try habit.encode(to: encoder)
    case .moment(_, let moment):
      try c.encode("moment", forKey: .kind)
      try moment.encode(to: encoder)
    }
  }
}

/// Written by the watch. `outbox` is empty until the person taps Link.
struct WatchDoc: Codable, Equatable {
  var v = 1
  var watchId: String
  var linked: Bool
  var outbox: [WatchChange]
}

struct PhoneDocHabit: Codable, Equatable {
  var id: String
  var kind: String
  var label: String
  var question: String
  var created_at: String
  var last_used_at: String?
}

struct PhoneDocReason: Codable, Equatable {
  var id: String
  var habit_id: String?
  var text: String
  var sort_order: Int
}

struct PhoneDocMoment: Codable, Equatable {
  var id: String
  var habit_id: String
  var created_at: String
  var intensity: Int
  var outcome: String
  var helpers: [String]
}

struct PhoneAck: Codable, Equatable {
  var watchId: String
  var seq: Int
}

/// Written by the phone, and only after it reads `linked: true`.
struct PhoneDoc: Codable, Equatable {
  var v: Int
  var phoneId: String
  var ack: PhoneAck?
  var habits: [PhoneDocHabit]
  var reasons: [PhoneDocReason]
  var moments: [PhoneDocMoment]
  var feelingTags: [String]
  var helperTags: [String]
}

/// How many changes one WatchDoc carries. A longer history drains over several exchanges.
let maxOutboxPerDoc = 200
