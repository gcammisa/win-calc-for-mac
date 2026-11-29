import SwiftUI
import AppKit

/// Owns the window's extra sidebar width, separately from the calculator width.
@MainActor final class HistoryWindowLayout: ObservableObject {
    enum Presentation { case hidden, docked, popover }
    static let panelWidth: CGFloat = 280
    static let minimumCalculatorWidth: CGFloat = 340

    @Published private(set) var calculatorWidth: CGFloat?
    @Published private(set) var presentation: Presentation = .hidden
    private weak var window: NSWindow?
    private var resizeObserver: NSObjectProtocol?
    private var fullScreenObservers: [NSObjectProtocol] = []
    private var adjustingWindow = false
    private var wantsHistory = false
    private var transitioningFullScreen = false
    private var windowedLayout: (width: CGFloat, docked: Bool)?

    func attach(_ window: NSWindow, showHistory: Bool) {
        guard self.window !== window else { update(showHistory: showHistory); return }
        detach()
        self.window = window
        wantsHistory = showHistory
        let width = window.contentLayoutRect.width
        // A restored wide window already includes the initially visible panel.
        if showHistory, !window.styleMask.contains(.fullScreen), width >= Self.minimumCalculatorWidth + Self.panelWidth {
            calculatorWidth = width - Self.panelWidth
            presentation = .docked
        } else {
            calculatorWidth = max(Self.minimumCalculatorWidth, width)
            presentation = .hidden
        }
        resizeObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.windowResized() }
        }
        let transitions: [(Notification.Name, () -> Void)] = [
            (NSWindow.willEnterFullScreenNotification, { [weak self] in
                guard let self, let width = self.calculatorWidth else { return }
                self.windowedLayout = (width, self.presentation == .docked)
                self.transitioningFullScreen = true
            }),
            (NSWindow.didEnterFullScreenNotification, { [weak self] in
                guard let self, let window = self.window else { return }
                self.calculatorWidth = window.contentLayoutRect.width
                self.presentation = self.wantsHistory ? .popover : .hidden
                self.transitioningFullScreen = false
                self.setMinimumWidth()
            }),
            (NSWindow.willExitFullScreenNotification, { [weak self] in self?.transitioningFullScreen = true }),
            (NSWindow.didExitFullScreenNotification, { [weak self] in
                guard let self else { return }
                if let saved = self.windowedLayout {
                    self.calculatorWidth = saved.width
                    self.presentation = saved.docked ? .docked : .hidden
                } else { self.windowResized() }
                self.transitioningFullScreen = false
                self.windowedLayout = nil
                self.update(showHistory: self.wantsHistory)
            })
        ]
        for (name, action) in transitions {
            fullScreenObservers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { _ in
                MainActor.assumeIsolated { action() }
            })
        }
        update(showHistory: showHistory)
    }

    func update(showHistory: Bool) {
        wantsHistory = showHistory
        guard !transitioningFullScreen, let window, let calculatorWidth else { return }
        let oldDocked = presentation == .docked
        let fullScreen = window.styleMask.contains(.fullScreen)
        let availableWidth = window.screen?.visibleFrame.width ?? .greatestFiniteMagnitude
        let frameOverhead = window.frame.width - window.contentLayoutRect.width
        let canExtend = !fullScreen && calculatorWidth + Self.panelWidth + frameOverhead <= availableWidth
        let next: Presentation = !showHistory ? .hidden : canExtend ? .docked : .popover
        guard next != presentation else { setMinimumWidth(); return }
        let newDocked = next == .docked
        adjustingWindow = true
        // The calculator has a fixed width during this transaction. Adding/removing
        // the panel changes only the window frame; no intermediate squeeze occurs.
        if oldDocked != newDocked && !fullScreen {
            var frame = window.frame
            frame.size.width = calculatorWidth + (newDocked ? Self.panelWidth : 0) + frameOverhead
            if let screen = window.screen {
                frame.origin.x = min(frame.origin.x, screen.visibleFrame.maxX - frame.width)
                frame.origin.x = max(frame.origin.x, screen.visibleFrame.minX)
            }
            window.contentMinSize.width = Self.minimumCalculatorWidth
            window.setFrame(frame, display: true, animate: false)
        }
        presentation = next
        setMinimumWidth()
        adjustingWindow = false
    }

    private func setMinimumWidth() {
        window?.contentMinSize.width = Self.minimumCalculatorWidth + (presentation == .docked ? Self.panelWidth : 0)
    }

    private func windowResized() {
        guard !adjustingWindow, !transitioningFullScreen, let window else { return }
        let sidebar = presentation == .docked ? Self.panelWidth : 0
        let width = max(Self.minimumCalculatorWidth, window.contentLayoutRect.width - sidebar)
        if calculatorWidth != width { calculatorWidth = width }
    }

    func detach() {
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
        fullScreenObservers.forEach { NotificationCenter.default.removeObserver($0) }
        resizeObserver = nil
        fullScreenObservers = []
        window = nil
    }
}

struct HistoryWindowAttachment: NSViewRepresentable {
    let layout: HistoryWindowLayout
    let showHistory: Bool

    func makeNSView(context: Context) -> Probe {
        let view = Probe()
        view.attached = { [weak view] window in
            DispatchQueue.main.async {
                guard let view else { return }
                layout.attach(window, showHistory: view.showHistory)
            }
        }
        view.showHistory = showHistory
        return view
    }
    func updateNSView(_ view: Probe, context: Context) {
        view.showHistory = showHistory
        DispatchQueue.main.async {
            guard let window = view.window else { return }
            layout.attach(window, showHistory: view.showHistory)
        }
    }
    func makeCoordinator() -> HistoryWindowLayout { layout }
    static func dismantleNSView(_ view: Probe, coordinator: HistoryWindowLayout) {
        view.attached = nil
        coordinator.detach()
    }
    final class Probe: NSView {
        var showHistory = false
        var attached: ((NSWindow) -> Void)?
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { attached?(window) }
        }
    }
}
