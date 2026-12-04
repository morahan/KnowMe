import SwiftUI

/// First run: pick what to look at. Own words and reasons are written on the phone.
struct SetupView: View {
  @EnvironmentObject private var model: AppModel
  @State private var picked: Set<String> = []

  var body: some View {
    Page(title: Copy.setupTitle) {
      Quiet(text: Copy.setupBody)
      ForEach(Copy.presetKinds, id: \.self) { kind in
        Chip(label: Copy.presetLabels[kind] ?? kind, selected: picked.contains(kind)) {
          if picked.contains(kind) { picked.remove(kind) } else { picked.insert(kind) }
        }
      }
      PrimaryButton(label: Copy.done, disabled: picked.isEmpty) {
        model.pickHabits(Copy.presetKinds.filter(picked.contains))
      }
      .padding(.top, Brand.spaceSm)
      Quiet(text: Copy.setupMore)
      NavigationLink(value: Route.support) { QuietLabel(text: Copy.supportTitle) }.buttonStyle(.plain)
    }
  }
}
