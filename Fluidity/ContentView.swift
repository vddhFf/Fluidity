import SwiftUI
import UIKit

struct ContentView: View {
    private enum Phase: Int {
        case idle = 0
        case kaslr = 1
        case exploit = 2
        case find = 3
        case remote = 4        // applying settings... (1/3)
        case done = 5
        case failed = 6
        case remote2 = 7       // applying settings... (2/3)
        case remote3 = 8       // applying settings... (3/3)
    }

    @AppStorage("animEnabled") private var enabled = true
    @AppStorage("animOpenSpeed") private var openSpeed = 0.70
    @AppStorage("animCloseSpeed") private var closeSpeed = 0.70
    @AppStorage("animSyncHome") private var syncHome = true
    @State private var phase: Phase = .idle
    @State private var autoRunsRemaining = 0
    @State private var supported = FluidityIsSupportedDevice()
    @State private var showLog = false

    private var isRunning: Bool {
        phase != .idle && phase != .done && phase != .failed
    }

    private var progressTitle: String {
        switch phase {
        case .kaslr:
            return "Defeating KASLR…"
        case .exploit:
            return "Running exploit…"
        case .find:
            return "Finding SpringBoard…"
        case .remote, .remote2:
            return "Applying settings…"
        case .remote3:
            return "Finishing…"
        default:
            return ""
        }
    }

    private var actionButtonTitle: String {
        if isRunning { return progressTitle }
        if phase == .failed { return "Try Again" }
        if phase == .done { return "Apply Again" }
        return "Apply to SpringBoard"
    }

    private var statusText: String {
        switch phase {
        case .idle:
            return "Ready."
        case .failed:
            return "Failed — reboot if retrying does not work."
        case .done:
            return "Applied. You can change values and apply again without rebooting."
        default:
            return progressTitle
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.cyan, .blue],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Image(systemName: "drop.fill")
                            .font(.system(size: 25, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 52, height: 52)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fluidity")
                            .font(.title2.weight(.bold))
                        Text("Live SpringBoard animation speed")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 2)
            }

            if !supported {
                Section {
                    Label("Unsupported device or build", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Fluidity supports iPhone19,4 / 24A94425, iPhone19,2 / 24A446, iPhone18,1 / 24B156, iPhone15,4 / 24B119, and iPhone14,2 / 24B156.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Compatibility")
                }
            }

            Section {
                Toggle("Enable", isOn: $enabled)
                    .disabled(isRunning)

                speedSlider(title: "Open Animation Speed", value: $openSpeed)

                speedSlider(title: "Close Animation Speed", value: $closeSpeed)

                Toggle("Sync Home Screen & Wallpaper", isOn: $syncHome)
                    .disabled(isRunning || !enabled)
            } header: {
                Text("App Animation Speed")
            } footer: {
                Text("1.00 = stock. Lower values make app open/close animations slower and smoother; higher values make them faster. Values are saved automatically.")
            }

            Section {
                Button(action: runAnimationSpeed) {
                    HStack(spacing: 8) {
                        if isRunning {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        }
                        Text(actionButtonTitle)
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isRunning || !supported)
            } footer: {
                Text("Applies live to SpringBoard via RemoteCall without respring. You can re-apply while Fluidity remains open; if a later apply fails, reboot and try again.")
            }

            if phase != .idle {
                Section("Status") {
                    HStack(spacing: 8) {
                        if phase == .failed {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.red)
                        } else if phase == .done {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        } else {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(statusText)
                            .foregroundStyle(phase == .failed ? .red : .primary)
                    }
                    Button {
                        showLog = true
                    } label: {
                        Label("View Log", systemImage: "doc.text.magnifyingglass")
                    }
                }
            }
        }
        .navigationTitle("Fluidity")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            supported = FluidityIsSupportedDevice()
            applyArgumentOverrides()
            if CommandLine.arguments.contains("--auto-run") {
                // Give the first frame a moment to render before starting.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    runAnimationSpeed()
                }
            }
        }
        .sheet(isPresented: $showLog) {
            LogView()
        }
    }

    private func speedSlider(title: String, value: Binding<Double>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(String(format: "%.2fx", value.wrappedValue))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0.25...2.0, step: 0.05)
                .disabled(isRunning || !enabled)
        }
    }

    private func applyArgumentOverrides() {
        let arguments = CommandLine.arguments
        func value(after prefix: String) -> String? {
            for argument in arguments where argument.hasPrefix(prefix) {
                return String(argument.dropFirst(prefix.count))
            }
            return nil
        }
        if let text = value(after: "--anim-enabled=") {
            enabled = (text as NSString).boolValue
        }
        if let text = value(after: "--anim-open="), let parsed = Double(text) {
            openSpeed = min(max(parsed, 0.15), 3.0)
        }
        if let text = value(after: "--anim-close="), let parsed = Double(text) {
            closeSpeed = min(max(parsed, 0.15), 3.0)
        }
        if let text = value(after: "--anim-sync=") {
            syncHome = (text as NSString).boolValue
        }
        if let text = value(after: "--anim-runs="), let parsed = Int(text), parsed > 0 {
            autoRunsRemaining = parsed - 1
        }
    }

    private func finishPhase(_ newPhase: FluidityPhase) {
        guard let mapped = Phase(rawValue: Int(newPhase.rawValue)) else { return }
        phase = mapped
        if mapped == .failed {
            UIApplication.shared.isIdleTimerDisabled = false
        } else if mapped == .done {
            UIApplication.shared.isIdleTimerDisabled = false
            if autoRunsRemaining > 0 {
                autoRunsRemaining -= 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    runAnimationSpeed()
                }
            }
        }
    }

    private func runAnimationSpeed() {
        guard !isRunning, supported else { return }
        phase = .kaslr
        showLog = false
        UIApplication.shared.isIdleTimerDisabled = true
        FluidityApplyAnimationSpeed(enabled, openSpeed, closeSpeed, syncHome) { newPhase in
            DispatchQueue.main.async {
                finishPhase(newPhase)
            }
        }
    }
}

private struct LogView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var logText = ""

    var body: some View {
        NavigationStack {
            Group {
                if logText.isEmpty {
                    ContentUnavailableView(
                        "No Log Yet",
                        systemImage: "doc.text",
                        description: Text("Run an apply to generate logs.")
                    )
                } else {
                    ScrollView {
                        Text(logText)
                            .font(.system(.caption, design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                    }
                }
            }
            .navigationTitle("Fluidity Log")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
            .onAppear(perform: loadLog)
        }
    }

    private func loadLog() {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Fluidity.log")
        logText = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }
}
