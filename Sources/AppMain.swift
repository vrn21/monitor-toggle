import AppKit
import Darwin
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: AppController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            let appController = try AppController.make()
            self.controller = appController
            appController.start()
        } catch {
            presentFatalErrorAndTerminate(error.localizedDescription)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller?.stop()
    }

    private func presentFatalErrorAndTerminate(_ message: String) {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = "Monitor Toggle failed to start"
        alert.informativeText = message
        alert.addButton(withTitle: "Quit")
        alert.runModal()
        NSApp.terminate(nil)
    }
}

@main
enum MonitorToggleAppMain {
    private static let appDelegate = AppDelegate()

    static func main() {
        if let exitCode = HeadlessCommandRunner.runIfRequested(arguments: CommandLine.arguments) {
            Darwin.exit(exitCode)
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = appDelegate
        app.run()
    }
}
