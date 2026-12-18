import AVFoundation
import SwiftUI

struct SettingsView: View {
    @ObservedObject var app: PTTController

    var body: some View {
        Form {
            Section("Dictation") {
                LabeledContent("Shortcut", value: "Hold Fn / Globe")
                Picker("Model", selection: $app.model) {
                    ForEach(SpeechModel.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Picker("Language", selection: $app.language) {
                    ForEach(SpeechLanguage.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Text("Release Fn to insert at the cursor. If Globe opens the emoji picker, set “Press 🌐 key to” to “Do Nothing” in System Settings › Keyboard.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Section("Permissions") {
                permission("Microphone", allowed: app.micAllowed) {
                    if AVCaptureDevice.authorizationStatus(for: .audio) == .notDetermined {
                        Task { _ = await AVCaptureDevice.requestAccess(for: .audio); app.refreshPermissions() }
                    } else { openPrivacy("Microphone") }
                }
                permission("Accessibility (paste)", allowed: app.pasteAllowed) {
                    let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
                    if !AXIsProcessTrustedWithOptions(options) { openPrivacy("Accessibility") }
                }
                permission("Input Monitoring (Fn)", allowed: app.keyAvailable) {
                    if !CGRequestListenEventAccess() { openPrivacy("ListenEvent") }
                    app.refreshPermissions()
                }
                Button("Check permissions again") { app.refreshPermissions() }
            }
            if let problem = app.problem {
                Section("Last problem") { Text(problem).textSelection(.enabled) }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 450)
    }

    private func permission(_ title: String, allowed: Bool, request: @escaping () -> Void) -> some View {
        LabeledContent(title) {
            if allowed { Label("Allowed", systemImage: "checkmark.circle").foregroundStyle(.secondary) }
            else { Button("Allow…", action: request).accessibilityLabel("Allow \(title)") }
        }
    }

    private func openPrivacy(_ pane: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_\(pane)") {
            NSWorkspace.shared.open(url)
        }
    }
}
