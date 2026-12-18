import AppKit
import AVFoundation
import SwiftUI

@main
struct PTT {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = PTTController()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class PTTController: NSObject, NSApplicationDelegate, NSMenuDelegate, ObservableObject {
    enum Phase: String {
        case idle = "Hold Fn to dictate", recording = "Recording", transcribing = "Transcribing"
        var symbol: String {
            switch self {
            case .idle: "mic"
            case .recording: "mic.fill"
            case .transcribing: "ellipsis.circle"
            }
        }
    }

    @Published var model = UserDefaults.standard.string(forKey: "model").flatMap(SpeechModel.init(rawValue:)) ?? .nano {
        didSet { UserDefaults.standard.set(model.rawValue, forKey: "model") }
    }
    @Published var language = UserDefaults.standard.string(forKey: "language").flatMap(SpeechLanguage.init(rawValue:)) ?? .auto {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: "language") }
    }
    @Published private(set) var phase: Phase = .idle { didSet { updateIcon() } }
    @Published private(set) var problem: String? { didSet { updateIcon() } }
    @Published private(set) var micAllowed = false
    @Published private(set) var pasteAllowed = false
    @Published private(set) var keyAvailable = false
    private var ready: Bool { micAllowed && pasteAllowed && keyAvailable }

    private let recognizer = Recognizer()
    private var capture: (mic: Microphone, model: SpeechModel, language: SpeechLanguage)?
    private lazy var globe = GlobeKey(changed: { [weak self] down in self?.keyChanged(down) },
                                      interrupted: { [weak self] in self?.cancelCapture() })
    private var status: NSStatusItem?
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu(title: "PTT")
        menu.delegate = self
        status?.menu = menu
        refreshPermissions()
        updateIcon()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(cancelCapture),
                                                          name: NSWorkspace.willSleepNotification, object: nil)
        if !ready { showSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationDidBecomeActive(_ notification: Notification) { refreshPermissions() }

    func refreshPermissions() {
        micAllowed = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        pasteAllowed = AXIsProcessTrusted()
        keyAvailable = (CGPreflightListenEventAccess() || pasteAllowed) && globe.install()
    }

    private func updateIcon() {
        let label = "PTT: \(problem ?? phase.rawValue)"
        status?.button?.image = NSImage(systemSymbolName: problem == nil ? phase.symbol : "exclamationmark.circle",
                                        accessibilityDescription: label)
        status?.button?.contentTintColor = phase == .recording ? .systemRed : nil
        status?.button?.toolTip = label
        status?.button?.setAccessibilityLabel(label)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle: problem ?? phase.rawValue, action: nil, keyEquivalent: "")
        menu.addItem(.separator())
        for choice in SpeechModel.allCases {
            let item = menu.addItem(withTitle: choice.title, action: #selector(selectModel(_:)), keyEquivalent: "")
            item.representedObject = choice.rawValue
            item.target = self
            item.state = choice == model ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Quit PTT", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
    }

    @objc private func selectModel(_ item: NSMenuItem) {
        if let id = item.representedObject as? String, let choice = SpeechModel(rawValue: id) { model = choice }
    }

    @objc private func showSettings() {
        refreshPermissions()
        if window == nil {
            let settings = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(app: self)))
            settings.title = "PTT Settings"
            settings.styleMask = [.titled, .closable, .miniaturizable]
            settings.isReleasedWhenClosed = false
            settings.center()
            window = settings
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func keyChanged(_ down: Bool) {
        if down {
            guard phase == .idle else { return }
            refreshPermissions()
            guard ready else { showSettings(); return }
            problem = nil
            let mic = Microphone()
            capture = (mic, model, language)
            phase = .recording
            mic.start()
        } else {
            finishCapture(insert: true)
        }
    }

    @objc private func cancelCapture() { finishCapture(insert: false) }

    private func finishCapture(insert: Bool) {
        guard let recording = capture else { return }
        capture = nil
        phase = .transcribing
        Task {
            defer { phase = .idle }
            do {
                let samples = try await recording.mic.stop()
                guard insert else { return }
                guard !samples.isEmpty else { throw PTTError("No microphone audio arrived. Hold Fn and speak again.") }
                let text = try await recognizer.text(for: samples, model: recording.model, language: recording.language)
                if !text.isEmpty { try await Insertion.paste(text) }
            } catch {
                problem = error.localizedDescription
            }
        }
    }
}
