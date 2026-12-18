import AppKit
import Testing
@testable import PTT

@MainActor
struct ClipboardTests {
    @Test func restoresRichClipboardAfterPaste() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let item = NSPasteboardItem()
        let rtf = Data(#"{\rtf1 Original}"#.utf8)
        item.setString("Original", forType: .string)
        item.setData(rtf, forType: .rtf)
        board.writeObjects([item])
        let snapshot = try ClipboardSnapshot(board)
        board.clearContents()
        board.setString("dictation", forType: .string)
        snapshot.restore(to: board, replacing: board.changeCount)
        #expect(board.string(forType: .string) == "Original")
        #expect(board.data(forType: .rtf) == rtf)
    }

    @Test func leavesNewerUserCopyAlone() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let snapshot = try ClipboardSnapshot(board)
        board.setString("dictation", forType: .string)
        let change = board.changeCount
        board.clearContents()
        board.setString("copied by user", forType: .string)
        snapshot.restore(to: board, replacing: change)
        #expect(board.string(forType: .string) == "copied by user")
    }
}
