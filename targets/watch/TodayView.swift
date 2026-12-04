import SwiftUI

struct TodayView: View {
  @EnvironmentObject private var model: AppModel

  var body: some View {
    let screen = model.screen
    Page {
      ForEach(screen.habits) { habit in
        VStack(alignment: .leading, spacing: 0) {
          Text("\(habit.daysSince)").font(.system(.largeTitle).weight(.semibold)).foregroundStyle(Brand.text)
          // One habit needs no name, and a wrist is easy to read from the next seat.
          Quiet(text: (habit.daysSince == 1 ? Copy.daySince : Copy.daysSince) + (screen.habits.count > 1 ? " · \(habit.label)" : ""))
        }
        .accessibilityElement(children: .combine)
        // Hidden on the dimmed always-on screen when the person hides sensitive content.
        .privacySensitive()
      }
      NavigationLink(value: Route.inIt) { PrimaryLabel(text: Copy.imInIt) }.buttonStyle(.plain)
        .padding(.top, Brand.spaceSm)
      NavigationLink(value: Route.log) { QuietLabel(text: Copy.logMoment) }.buttonStyle(.plain)
      Quiet(text: screen.today.isEmpty
        ? Copy.todayEmpty
        : "\(screen.today.count) \(screen.today.count == 1 ? Copy.momentToday : Copy.momentsToday)")
      Quiet(text: Copy.moreOnPhone)
      if model.phoneHasApp || model.linked {
        Button { model.askingToLink = true } label: { QuietLabel(text: model.linked ? Copy.linked : Copy.linkOffer) }
          .buttonStyle(.plain)
      }
      NavigationLink(value: Route.support) { QuietLabel(text: Copy.supportTitle) }.buttonStyle(.plain)
    }
    .navigationTitle(Copy.todayTitle)
  }
}
