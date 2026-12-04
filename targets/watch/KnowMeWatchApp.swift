import SwiftUI

@main
struct KnowMeWatchApp: App {
  @StateObject private var model = AppModel()
  @Environment(\.scenePhase) private var scenePhase

  var body: some Scene {
    WindowGroup {
      RootView().environmentObject(model)
    }
    .onChange(of: scenePhase) { _, phase in
      // Coming back may be a new day; leaving is a second chance to write.
      if phase == .active { model.refresh() } else { model.persist() }
    }
  }
}

enum Route: Hashable {
  case log, inIt, support
}

struct RootView: View {
  @EnvironmentObject private var model: AppModel
  @State private var path: [Route] = []

  var body: some View {
    NavigationStack(path: $path) {
      Group {
        if model.screen.habits.isEmpty { SetupView() } else { TodayView() }
      }
      .navigationDestination(for: Route.self) { route in
        switch route {
        case .log: LogView()
        case .inIt: InItView()
        case .support: SupportView()
        }
      }
    }
    .tint(Brand.accent)
    // The question waits for Today: it never comes up over a breath or a half-made log.
    .sheet(
      isPresented: Binding(get: { model.askingToLink && path.isEmpty }, set: { model.askingToLink = $0 }),
      onDismiss: model.closedLinkQuestion
    ) {
      LinkView().environmentObject(model)
    }
    // A session cut short by the system picks up where its clock says it is.
    .onAppear { if model.session != nil { path = [.inIt] } }
  }
}
