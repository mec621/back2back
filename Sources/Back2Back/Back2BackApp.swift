import AppKit
import Back2BackCore
import SwiftUI

struct Back2BackApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            DayView()
                .environmentObject(model)
        } label: {
            if let title = model.menuBarTitle {
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                    Text(title)
                }
            } else {
                Image(systemName: "calendar")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppModel.shared.start()
    }
}
