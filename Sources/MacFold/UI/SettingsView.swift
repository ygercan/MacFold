import AppKit
import MacFoldCore
import SwiftUI

/// Grouped English macOS settings window for blur/dim curves, Launch at Login, updates, and privacy info.
struct SettingsView: View {
    @ObservedObject var coordinator: MacFoldCoordinator
    @ObservedObject var updateChecker: GitHubUpdateChecker
    @ObservedObject var launchAtLogin: LaunchAtLoginService

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { launchAtLogin.setEnabled($0) }
        )
    }

    var body: some View {
        Form {
            Section("Lid Sensor") {
                LabeledContent("Status") {
                    HStack(spacing: 8) {
                        Text(coordinator.sensorConnected ? "Connected" : "Not Found")
                            .foregroundStyle(coordinator.sensorConnected ? Color.green : Color.orange)
                        if !coordinator.sensorConnected {
                            Button("Reconnect") {
                                coordinator.reconnectSensor()
                            }
                            .controlSize(.small)
                        }
                    }
                }

                LabeledContent("Live Reading") {
                    HStack(spacing: 12) {
                        Text(coordinator.currentAngle.map { "\(Int($0))°" } ?? "—")
                            .monospacedDigit()
                            .fontWeight(.semibold)
                        Text("Blur \(coordinator.currentBlurRadius) px")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Text("Dim \(coordinator.currentDimPercent)%")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                }
            }

            Section("General") {
                Toggle("Enable MacFold", isOn: $coordinator.settings.isEnabled)
                Toggle("Show lid angle in menu bar", isOn: $coordinator.settings.showAngleInMenuBar)
            }

            Section("Stage 1 — Gaussian Blur") {
                sliderRow(
                    title: "Start Angle",
                    valueText: "\(Int(coordinator.settings.blurStartAngle))°",
                    value: $coordinator.settings.blurStartAngle,
                    range: MacFoldSettings.blurStartRange,
                    step: 1
                )
                .onChange(of: coordinator.settings.blurStartAngle) { _, newValue in
                    if newValue <= coordinator.settings.blurEndAngle + MacFoldSettings.minimumAngleGap {
                        coordinator.settings.blurEndAngle = max(
                            MacFoldSettings.blurEndRange.lowerBound,
                            newValue - MacFoldSettings.minimumAngleGap
                        )
                    }
                }

                sliderRow(
                    title: "Full Blur Angle",
                    valueText: "\(Int(coordinator.settings.blurEndAngle))°",
                    value: $coordinator.settings.blurEndAngle,
                    range: MacFoldSettings.blurEndRange,
                    step: 1
                )
                .onChange(of: coordinator.settings.blurEndAngle) { _, newValue in
                    if newValue >= coordinator.settings.blurStartAngle - MacFoldSettings.minimumAngleGap {
                        coordinator.settings.blurStartAngle = min(
                            MacFoldSettings.blurStartRange.upperBound,
                            newValue + MacFoldSettings.minimumAngleGap
                        )
                    }
                }

                sliderRow(
                    title: "Maximum Blur Radius",
                    valueText: "\(Int(coordinator.settings.maxBlurRadius)) px",
                    value: $coordinator.settings.maxBlurRadius,
                    range: MacFoldSettings.maxBlurRadiusRange,
                    step: 1
                )
            }

            Section("Stage 2 — Dimming & Backlight") {
                Toggle("Enable Stage-2 Dimming", isOn: $coordinator.settings.fadeOutEnabled)

                if coordinator.settings.fadeOutEnabled {
                    Toggle("Dim Hardware Backlight", isOn: $coordinator.settings.hardwareDimEnabled)
                        .disabled(!coordinator.isBacklightControlAvailable)

                    sliderRow(
                        title: "Dim Start Angle",
                        valueText: "\(Int(coordinator.settings.dimStartAngle))°",
                        value: $coordinator.settings.dimStartAngle,
                        range: MacFoldSettings.dimStartRange,
                        step: 1
                    )
                    .onChange(of: coordinator.settings.dimStartAngle) { _, newValue in
                        if newValue <= coordinator.settings.dimEndAngle + MacFoldSettings.minimumAngleGap {
                            coordinator.settings.dimEndAngle = max(
                                MacFoldSettings.dimEndRange.lowerBound,
                                newValue - MacFoldSettings.minimumAngleGap
                            )
                        }
                    }

                    sliderRow(
                        title: "Full Dim Angle",
                        valueText: "\(Int(coordinator.settings.dimEndAngle))°",
                        value: $coordinator.settings.dimEndAngle,
                        range: MacFoldSettings.dimEndRange,
                        step: 1
                    )
                    .onChange(of: coordinator.settings.dimEndAngle) { _, newValue in
                        if newValue >= coordinator.settings.dimStartAngle - MacFoldSettings.minimumAngleGap {
                            coordinator.settings.dimStartAngle = min(
                                MacFoldSettings.dimStartRange.upperBound,
                                newValue + MacFoldSettings.minimumAngleGap
                            )
                        }
                    }

                    sliderRow(
                        title: "Maximum Darkness",
                        valueText: "\(Int((coordinator.settings.maxDarkness * 100).rounded()))%",
                        value: $coordinator.settings.maxDarkness,
                        range: MacFoldSettings.maxDarknessRange,
                        step: 0.05
                    )
                }
            }

            Section("Transition Curve") {
                sliderRow(
                    title: "Easing Curve",
                    valueText: String(format: "%.1f", coordinator.settings.easingPower),
                    value: $coordinator.settings.easingPower,
                    range: MacFoldSettings.easingPowerRange,
                    step: 0.1
                )
            }

            Section("Startup, Updates & Privacy") {
                Toggle("Launch at Login", isOn: launchAtLoginBinding)

                if let error = launchAtLogin.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Toggle("Check for updates automatically (weekly)", isOn: $coordinator.settings.autoCheckUpdatesWeekly)

                LabeledContent("Version \(updateChecker.currentVersionString)") {
                    updateStatusControl
                }

                Text("Privacy: Zero telemetry. No screen content is recorded or transmitted. Network requests occur only when you click Check for Updates or enable optional weekly checks.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Spacer()
                    Button("Reset to Defaults", role: .destructive) {
                        coordinator.resetSettingsToDefaults()
                    }
                    Spacer()
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 620)
        .onAppear {
            coordinator.beginDetailViewing()
            launchAtLogin.refresh()
        }
        .onDisappear {
            coordinator.endDetailViewing()
        }
    }

    private func sliderRow(
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                Spacer()
                Text(valueText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
        }
    }

    @ViewBuilder
    private var updateStatusControl: some View {
        switch updateChecker.state {
        case .idle:
            Button("Check for Updates…") {
                updateChecker.checkForUpdates()
            }
            .controlSize(.small)
        case .checking:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case let .upToDate(current):
            HStack(spacing: 6) {
                Text("Up to date (v\(current))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.green)
                Button("Recheck") {
                    updateChecker.checkForUpdates()
                }
                .controlSize(.small)
            }
        case let .updateAvailable(latest, url):
            HStack(spacing: 6) {
                Text("v\(latest) available")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(MacSignatureStyle.accent)
                Button("Download") {
                    NSWorkspace.shared.open(url)
                }
                .adaptivePrimaryButtonStyle()
                .controlSize(.small)
            }
        case let .failed(message):
            HStack(spacing: 6) {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                Button("Retry") {
                    updateChecker.checkForUpdates()
                }
                .controlSize(.small)
                Button("Releases") {
                    NSWorkspace.shared.open(GitHubUpdateChecker.releasesPageURL)
                }
                .controlSize(.small)
            }
        }
    }
}
