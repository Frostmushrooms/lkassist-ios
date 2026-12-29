import SwiftUI

@main
struct LKAssistApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .preferredColorScheme(.light)
                .onChange(of: scenePhase) { phase in
                    if phase == .active {
                        Task {
                            if model.loggedIn {
                                await model.refreshCloud(loud: false, full: false)
                            }
                            await model.maybeAutoSign()
                        }
                    }
                }
        }
    }
}
