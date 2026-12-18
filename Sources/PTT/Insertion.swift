import AppKit
import ApplicationServices
import Carbon.HIToolbox

@MainActor
enum Insertion {
    static func paste(_ text: String) async throws {
        guard AXIsProcessTrusted() else { throw PTTError("Allow Accessibility so PTT can paste into other apps.") }
        let board = NSPasteboard.general
        let original = try ClipboardSnapshot(board)
        guard let target = NSWorkspace.shared.frontmostApplication, target != .current else {
            throw PTTError("Click a text field in another app before you dictate.")
        }
        guard !isPasswordField(in: target.processIdentifier) else { throw PTTError("PTT does not paste into password fields.") }
        let source = CGEventSource(stateID: .privateState)
        guard let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: true),
              let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: false) else {
            throw PTTError("macOS could not create a paste event.")
        }
        guard board.changeCount == original.changeCount else { throw PTTError("The clipboard changed. Dictate again.") }
        board.clearContents()
        guard board.setString(text, forType: .string) else {
            original.restore(to: board, replacing: board.changeCount)
            throw PTTError("Cannot put text on the clipboard.")
        }
        let change = board.changeCount
        down.flags = .maskCommand
        up.flags = .maskCommand
        down.postToPid(target.processIdentifier)
        up.postToPid(target.processIdentifier)
        defer { original.restore(to: board, replacing: change) }
        try await Task.sleep(for: .milliseconds(450))
    }

    private static func isPasswordField(in pid: pid_t) -> Bool {
        var element: CFTypeRef?
        let app = AXUIElementCreateApplication(pid)
        guard AXUIElementCopyAttributeValue(app, kAXFocusedUIElementAttribute as CFString, &element) == .success,
              let element, CFGetTypeID(element) == AXUIElementGetTypeID() else { return false }
        var subrole: CFTypeRef?
        AXUIElementCopyAttributeValue(element as! AXUIElement, kAXSubroleAttribute as CFString, &subrole)
        return subrole as? String == kAXSecureTextFieldSubrole
    }
}

@MainActor
struct ClipboardSnapshot {
    let changeCount: Int
    private let items: [NSPasteboardItem]

    init(_ board: NSPasteboard) throws {
        changeCount = board.changeCount
        items = try (board.pasteboardItems ?? []).map { item in
            let copy = NSPasteboardItem()
            for type in item.types {
                guard let data = item.data(forType: type), copy.setData(data, forType: type) else {
                    throw PTTError("Cannot preserve the clipboard. Copy some plain text, then try again.")
                }
            }
            return copy
        }
    }

    func restore(to board: NSPasteboard, replacing change: Int) {
        guard board.changeCount == change else { return }
        board.clearContents()
        if !items.isEmpty { board.writeObjects(items) }
    }
}
