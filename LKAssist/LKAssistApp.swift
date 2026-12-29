import SwiftUI

@main
struct LKAssistApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance_mode") private var appearanceMode = "system"

    private var preferredScheme: ColorScheme? {
        switch appearanceMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var body: some Scene {
        WindowGroup {
            ThemeHost {
                RootView()
            }
                .environmentObject(model)
                .preferredColorScheme(preferredScheme)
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


struct ThemeHost<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("appearance_mode") private var appearanceMode = "system"
    @ViewBuilder let content: () -> Content

    var body: some View {
        let dark = appearanceMode == "dark" || (appearanceMode == "system" && colorScheme == .dark)
        AppTheme.isDark = dark
        return content()
            .id("\(appearanceMode)-\(dark)")
    }
}
