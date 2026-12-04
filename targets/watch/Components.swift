import SwiftUI

/// A scrolling screen on the watch's true-black background.
struct Page<Content: View>: View {
  var title: String?
  @ViewBuilder var content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: Brand.spaceSm) {
        if let title { PageTitle(text: title) }
        content
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, Brand.spaceXs)
    }
    .containerBackground(Brand.bg, for: .navigation)
  }
}

struct PageTitle: View {
  let text: String

  var body: some View {
    Text(text).font(.headline).foregroundStyle(Brand.text)
      .accessibilityAddTraits(.isHeader)
  }
}

struct Quiet: View {
  let text: String

  var body: some View {
    Text(text).font(.footnote).foregroundStyle(Brand.muted)
  }
}

/// Theme rule 3: accent fill, onAccent text.
struct PrimaryLabel: View {
  let text: String

  var body: some View {
    Text(text).font(.body.weight(.semibold)).foregroundStyle(Brand.onAccent)
      .multilineTextAlignment(.center)
      .padding(.horizontal, Brand.spaceSm)
      .frame(maxWidth: .infinity, minHeight: Brand.touchMin)
      .background(Brand.accent, in: RoundedRectangle(cornerRadius: Brand.radius))
  }
}

/// Theme rule 3: text only, no border.
struct QuietLabel: View {
  let text: String

  var body: some View {
    Text(text).font(.body).foregroundStyle(Brand.text)
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: Brand.touchMin)
      .contentShape(Rectangle())
  }
}

struct PrimaryButton: View {
  let label: String
  var disabled = false
  let action: () -> Void

  var body: some View {
    Button(action: action) { PrimaryLabel(text: label) }
      .buttonStyle(.plain)
      .disabled(disabled)
      .opacity(disabled ? 0.6 : 1)
  }
}

/// Theme rule 4: off is an outline and text, on is an accent fill.
struct Chip: View {
  let label: String
  var selected = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(label).font(.body).foregroundStyle(selected ? Brand.onAccent : Brand.text)
        .multilineTextAlignment(.center)
        .padding(.horizontal, Brand.spaceSm)
        .frame(maxWidth: .infinity, minHeight: Brand.touchMin)
        .background(selected ? Brand.accent : Brand.surface, in: RoundedRectangle(cornerRadius: Brand.radius))
        .overlay(RoundedRectangle(cornerRadius: Brand.radius).strokeBorder(selected ? Brand.accent : Brand.border, lineWidth: Brand.stroke))
    }
    .buttonStyle(.plain)
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// One question, one number, one button. It does not scroll, so the crown is free to turn the number.
struct IntensityPage: View {
  let title: String
  @Binding var value: Int
  let action: String
  let onAction: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: Brand.spaceSm) {
      PageTitle(text: title).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true).layoutPriority(1)
      Spacer(minLength: 0)
      IntensityControl(label: title, value: $value)
      Spacer(minLength: 0)
      PrimaryButton(label: action, action: onAction)
    }
    .padding(.horizontal, Brand.spaceXs)
    .containerBackground(Brand.bg, for: .navigation)
  }
}

/// 1 to 10 with the Digital Crown, or the two buttons.
struct IntensityControl: View {
  let label: String
  @Binding var value: Int
  @FocusState private var focused: Bool

  var body: some View {
    HStack(spacing: Brand.spaceSm) {
      step("minus", by: -1)
      Text("\(value)").font(.system(.largeTitle).weight(.semibold)).monospacedDigit()
        .foregroundStyle(Brand.text)
        .frame(maxWidth: .infinity)
      step("plus", by: 1)
    }
    .focusable()
    .focused($focused)
    .digitalCrownRotation(
      Binding(get: { Double(value) }, set: { value = Int($0.rounded()) }),
      from: 1, through: 10, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
    .onAppear { focused = true }
    .accessibilityElement(children: .ignore)
    .accessibilityIdentifier("intensity")
    .accessibilityLabel(label)
    .accessibilityValue("\(value)")
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: move(1)
      case .decrement: move(-1)
      @unknown default: break
      }
    }
  }

  private func move(_ by: Int) { value = min(10, max(1, value + by)) }

  private func step(_ symbol: String, by: Int) -> some View {
    Button { move(by) } label: {
      Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(Brand.text)
        .frame(width: Brand.touchMin, height: Brand.touchMin)
        .background(Brand.surface, in: Circle())
        .overlay(Circle().strokeBorder(Brand.border, lineWidth: Brand.stroke))
    }
    .buttonStyle(.plain)
  }
}
