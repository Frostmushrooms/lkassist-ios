import SwiftUI

@main
struct LKAssistApp: App {
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("ui_theme") private var uiTheme = "snow"

    // 主题决定明暗：墨夜固定深色，雪境 / 冰川仪表固定浅色（显示模式开关已移除）
    private var preferredScheme: ColorScheme? {
        uiTheme == "ink" ? .dark : .light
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
    @AppStorage("ui_theme") private var uiTheme = "snow"
    @ViewBuilder let content: () -> Content

    var body: some View {
        let dark = uiTheme == "ink"
        AppTheme.style = uiTheme
        AppTheme.isDark = dark
        return content()
            .id("\(uiTheme)-\(dark)")
    }
}
