import AppKit
import Darwin
import Foundation

/// Observes display sleep/wake, system sleep/wake, screen parameter changes, and termination signals
/// so MacFold always restores backlight brightness and cursor visibility cleanly.
final class SystemLifecycleObserver {
    private var workspaceObservers: [NSObjectProtocol] = []
    private var appObservers: [NSObjectProtocol] = []
    private var signalSources: [DispatchSourceSignal] = []

    var onSleep: (() -> Void)?
    var onWake: (() -> Void)?
    var onScreensChanged: (() -> Void)?
    var onTerminateSignal: (() -> Void)?

    deinit {
        stop()
    }

    func start() {
        stop()

        let wsCenter = NSWorkspace.shared.notificationCenter
        let sleepNames: [Notification.Name] = [
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.willSleepNotification
        ]
        let wakeNames: [Notification.Name] = [
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.didWakeNotification
        ]

        workspaceObservers += sleepNames.map { name in
            wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.onSleep?()
            }
        }
        workspaceObservers += wakeNames.map { name in
            wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.onWake?()
            }
        }

        let appCenter = NotificationCenter.default
        let screenObserver = appCenter.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onScreensChanged?()
        }
        appObservers = [screenObserver]

        installSignalSource(SIGINT)
        installSignalSource(SIGTERM)
    }

    func stop() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for observer in workspaceObservers {
            wsCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()

        let appCenter = NotificationCenter.default
        for observer in appObservers {
            appCenter.removeObserver(observer)
        }
        appObservers.removeAll()

        for source in signalSources {
            source.cancel()
        }
        signalSources.removeAll()
    }

    private func installSignalSource(_ sig: Int32) {
        signal(sig, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: sig, queue: .main)
        source.setEventHandler { [weak self] in
            self?.onTerminateSignal?()
        }
        source.resume()
        signalSources.append(source)
    }
}
