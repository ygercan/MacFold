import AppKit
import Darwin
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = MacFoldCoordinator()
    let windowController = AppWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        atexit {
            DisplayBrightnessController.emergencyRestore()
            CursorHider.emergencyRestore()
        }

        coordinator.onRequestSettingsWindow = { [weak self] in
            guard let self else { return }
            self.windowController.showSettings(coordinator: self.coordinator)
        }

        coordinator.start()

        if coordinator.shouldShowOnboarding {
            windowController.showOnboarding(coordinator: coordinator)
        }
        coordinator.runAutomaticUpdateCheckIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.emergencyCleanup()
    }
}

private struct MenuBarStatusLabel: View {
    @ObservedObject var coordinator: MacFoldCoordinator

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: coordinator.settings.isEnabled ? "circle.lefthalf.filled" : "circle")
            if coordinator.settings.showAngleInMenuBar, let angle = coordinator.displayedMenuBarAngle {
                Text("\(angle)°")
                    .monospacedDigit()
            }
        }
        .accessibilityLabel("MacFold")
    }
}

@main
struct MacFoldApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(
                coordinator: appDelegate.coordinator,
                updateChecker: appDelegate.coordinator.updateChecker
            )
        } label: {
            MenuBarStatusLabel(coordinator: appDelegate.coordinator)
        }
        .menuBarExtraStyle(.window)
    }
}
