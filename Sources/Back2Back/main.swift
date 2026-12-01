import AppKit
import SwiftUI

// `Back2Back --render-previews <folder>` draws the screens with sample data and
// exits. It never touches the calendar. Used for screenshots and checking layout.
let arguments = CommandLine.arguments
if let index = arguments.firstIndex(of: "--render-previews"), arguments.count > index + 1 {
    let folder = URL(fileURLWithPath: arguments[index + 1])
    MainActor.assumeIsolated {
        PreviewRenderer.render(to: folder)
    }
    exit(0)
}

Back2BackApp.main()
