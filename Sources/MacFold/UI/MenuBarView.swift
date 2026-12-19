import AppKit
import MacFoldCore
import SwiftUI

/// Native Control Center-style menu bar popover for MacFold.
struct MenuBarView: View {
    @ObservedObject var coordinator: MacFoldCoordinator
    @ObservedObject var updateChecker: GitHubUpdateChecker

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerSection

            if !coordinator.sensorConnected {
                sensorWarningCard
            }

            liveMetricsCard
            toggleActionButton
            quickTogglesSection

            if updateChecker.state != .idle {
                updateBanner
            }

            Divider()
            footerActions
        }
        .padding(14)
        .frame(width: 288)
        .onAppear {
            coordinator.beginDetailViewing()
        }
        .onDisappear {
            coordinator.endDetailViewing()
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("MacFold")
                    .font(.headline)
                Text("v\(updateChecker.currentVersionString)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.secondary.opacity(0.12)))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Status: \(statusLabel)")
        }
    }

    private var statusColor: Color {
        if !coordinator.sensorConnected { return .orange }
        return coordinator.settings.isEnabled ? .green : .secondary
    }

    private var statusLabel: String {
        if !coordinator.sensorConnected { return "No Sensor" }
        return coordinator.settings.isEnabled ? "Active" : "Paused"
    }

    private var sensorWarningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sensor.tag.radiowaves.forward")
                    .foregroundStyle(.orange)
                Text("Lid Sensor Unavailable")
                    .font(.subheadline.weight(.semibold))
            }
            Text("MacFold requires an Apple Silicon MacBook with an internal lid angle sensor.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Button("Reconnect Sensor") {
                coordinator.reconnectSensor()
            }
            .adaptivePrimaryButtonStyle()
            .tint(.orange)
            .controlSize(.small)
        }
        .padding(10)
        .adaptiveCardSurface(tint: .orange, fillOpacity: 0.12, strokeOpacity: 0.22)
    }

    private var liveMetricsCard: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Lid Angle")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(coordinator.currentAngle.map { "\(Int($0))°" } ?? "—")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                HStack(spacing: 4) {
                    Text("Blur")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(coordinator.currentBlurRadius) px")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(MacSignatureStyle.accent)
                }
                HStack(spacing: 4) {
                    Text("Dim")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(coordinator.currentDimPercent)%")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .adaptiveCardSurface(tint: .secondary, fillOpacity: 0.09, strokeOpacity: 0.16)
    }

    private var toggleActionButton: some View {
        Button {
            coordinator.toggleEnabled()
        } label: {
            HStack {
                Image(systemName: coordinator.settings.isEnabled ? "pause.fill" : "play.fill")
                Text(coordinator.settings.isEnabled ? "Pause MacFold" : "Resume MacFold")
                    .fontWeight(.semibold)
                Spacer()
                Text("⌘P")
                    .font(.caption2.monospaced())
                    .opacity(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
        .adaptivePrimaryButtonStyle()
        .controlSize(.large)
        .keyboardShortcut("p", modifiers: .command)
    }

    private var quickTogglesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Show Angle in Menu Bar", isOn: $coordinator.settings.showAngleInMenuBar)
                .font(.subheadline)
            Toggle("Stage-2 Dimming", isOn: $coordinator.settings.fadeOutEnabled)
                .font(.subheadline)
        }
    }

    @ViewBuilder
    private var updateBanner: some View {
        HStack(spacing: 8) {
            switch updateChecker.state {
            case .idle:
                EmptyView()
            case .checking:
                ProgressView()
                    .controlSize(.small)
                Text("Checking GitHub Releases…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            case let .upToDate(current):
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text("Up to date (v\(current))")
                    .font(.caption)
                    .monospacedDigit()
            case let .updateAvailable(latest, url):
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(MacSignatureStyle.accent)
                Text("v\(latest) available")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                Spacer()
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.mini)
            case let .failed(message):
                Image(systemName: "wifi.exclamationmark")
                    .foregroundStyle(.orange)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Releases") {
                    NSWorkspace.shared.open(GitHubUpdateChecker.releasesPageURL)
                }
                .adaptiveSecondaryButtonStyle()
                .controlSize(.mini)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .adaptiveCardSurface(tint: .secondary, fillOpacity: 0.10, strokeOpacity: 0.16)
    }

    private var footerActions: some View {
        VStack(spacing: 6) {
            HStack {
                Button("Settings…") {
                    coordinator.onRequestSettingsWindow?()
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .keyboardShortcut(",", modifiers: .command)

                Spacer()

                Button("Check for Updates…") {
                    updateChecker.checkForUpdates()
                }
                .buttonStyle(.plain)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .disabled(updateChecker.state == .checking)
            }

            HStack {
                Spacer()
                Button("Quit MacFold") {
                    coordinator.emergencyCleanup()
                    NSApp.terminate(nil)
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(.secondary)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}
