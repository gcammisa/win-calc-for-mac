import AppKit
import XCTest
@testable import MacCalculator

final class HistoryWindowTests: XCTestCase {
    @MainActor func testHistoryAddsWidthAndPreservesManualResizeWhenClosed() async throws {
        _ = NSApplication.shared
        let window = NSWindow(
            contentRect: NSRect(x: 40, y: 80, width: 400, height: 550),
            styleMask: [.titled, .resizable], backing: .buffered, defer: false
        )
        let layout = HistoryWindowLayout()
        defer { layout.detach() }
        try XCTSkipIf((window.screen?.visibleFrame.width ?? 0) < 730, "Docking needs a wide enough display")
        layout.attach(window, showHistory: false)
        let originalFrame = window.frame
        layout.update(showHistory: true)
        XCTAssertEqual(layout.presentation, .docked)
        XCTAssertEqual(layout.calculatorWidth, 400)
        XCTAssertEqual(window.frame.width, originalFrame.width + HistoryWindowLayout.panelWidth)
        layout.update(showHistory: true)
        XCTAssertEqual(window.frame.width, originalFrame.width + HistoryWindowLayout.panelWidth)

        var resized = window.frame
        resized.size.width += 50
        window.setFrame(resized, display: false)
        layout.update(showHistory: false)
        XCTAssertEqual(layout.presentation, .hidden)
        XCTAssertEqual(layout.calculatorWidth, 450)
        XCTAssertEqual(window.frame.width, originalFrame.width + 50)
    }
}
