import SwiftUI

/// The one question that lets anything pass between the watch and its phone.
struct LinkView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    Page(title: Copy.linkTitle) {
      Quiet(text: Copy.linkBody)
      // Two equal answers, side by side. Neither is the one we push.
      HStack(spacing: Brand.spaceSm) {
        Chip(label: Copy.link, selected: model.linked) { model.link() }
        Chip(label: Copy.notNow) { model.notNow() }
      }
      .padding(.top, Brand.spaceSm)
    }
    // A sheet is see-through by default, and Today's amber button showed through it.
    .presentationBackground(Brand.bg)
  }
}
