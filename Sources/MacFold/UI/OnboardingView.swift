import SwiftUI

/// First-launch onboarding window showing Apple Silicon lid sensor status
/// and offering optional Launch at Login (off by default).
struct OnboardingView: View {
    @ObservedObject var coordinator: MacFoldCoordinator
    @ObservedObject var launchAtLogin: LaunchAtLoginService
    let onClose: () -> Void

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLogin.isEnabled },
            set: { launchAtLogin.setEnabled($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: "laptopcomputer.and.arrow.down")
                    .font(.system(size: 36))
                    .foregroundStyle(MacSignatureStyle.accent)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Welcome to MacFold")
                        .font(.title3.weight(.semibold))
                    Text("Real-time Gaussian blur and display dimming driven by your MacBook's lid hinge angle.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(coordinator.sensorConnected ? Color.green : Color.orange)
                        .frame(width: 9, height: 9)
                    Text(coordinator.sensorConnected ? "Lid Angle Sensor Connected" : "Lid Angle Sensor Not Found")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if let angle = coordinator.currentAngle {
                        Text("\(Int(angle))°")
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(MacSignatureStyle.accent)
                    }
                }

                Text(
                    coordinator.sensorConnected
                        ? "No Accessibility permission is required. MacFold affects only your built-in display and wakes crisp every time."
                        : "MacFold requires an Apple Silicon MacBook with an internal lid angle sensor. Connect a supported device or try reconnecting."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                if !coordinator.sensorConnected {
                    Button("Retry Sensor") {
                        coordinator.reconnectSensor()
                    }
                    .adaptiveSecondaryButtonStyle()
                    .controlSize(.small)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adaptiveCardSurface(
                tint: coordinator.sensorConnected ? .green : .orange,
                fillOpacity: 0.10,
                strokeOpacity: 0.18
            )

            VStack(alignment: .leading, spacing: 4) {
                Toggle("Launch MacFold at Login (optional)", isOn: launchAtLoginBinding)
                    .font(.subheadline)
                if let error = launchAtLogin.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Off by default. You can change this anytime in Settings.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .adaptiveCardSurface(tint: .secondary, fillOpacity: 0.08, strokeOpacity: 0.14)

            Spacer()

            HStack {
                Text("Zero telemetry · Local only")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Button("Get Started") {
                    coordinator.markOnboardingCompleted()
                    onClose()
                }
                .adaptivePrimaryButtonStyle()
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(width: 460, height: 430)
        .onAppear {
            coordinator.beginDetailViewing()
            launchAtLogin.refresh()
        }
        .onDisappear {
            coordinator.endDetailViewing()
        }
    }
}
