import SwiftUI
import WatchKit

/// SAFETY.md section 5: people over the app. One tap from Today.
struct SupportView: View {
  var body: some View {
    Page {
      Quiet(text: Copy.supportBody)
      ForEach(Array(Copy.support.enumerated()), id: \.offset) { _, line in
        Button {
          if let url = URL(string: line.url) { WKApplication.shared().openSystemURL(url) }
        } label: {
          VStack(alignment: .leading, spacing: 0) {
            Text(line.label).font(.body).foregroundStyle(Brand.text)
            // watchOS does not say whether a call can start, so the digits are always on screen.
            Quiet(text: line.label.contains(line.number) ? line.detail : line.number)
          }
          .padding(.horizontal, Brand.spaceSm)
          .padding(.vertical, Brand.spaceXs)
          .frame(maxWidth: .infinity, minHeight: Brand.touchMin, alignment: .leading)
          .background(Brand.surface, in: RoundedRectangle(cornerRadius: Brand.radius))
          .overlay(RoundedRectangle(cornerRadius: Brand.radius).strokeBorder(Brand.border, lineWidth: Brand.stroke))
        }
        .buttonStyle(.plain)
      }
    }
    .navigationTitle(Copy.supportTitle)
  }
}
