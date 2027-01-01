import AppKit
import Defaults
import SwiftUI

@MainActor
final class StatusBarManager: NSObject, NSWindowDelegate {
    private let statusItem: NSStatusItem
    private let viewModel: MenuViewModel
    private let settingsWindowController: SettingsWindowController
    /// Borderless panel that replaces NSPopover for the menu-bar dropdown.
    /// NSPopover draws an unavoidable arrow on some macOS builds even with
    /// `hasFullSizeContent`, so the dashboard is presented in a custom panel
    /// anchored under the status item — guaranteed arrow-free.
    private var menuPanel: NSPanel?
    private var outsideClickMonitors: [Any] = []
    /// Top edge (screen Y) the panel is anchored to, so height changes keep the
    /// top fixed and grow the panel downward instead of upward.
    private var menuPanelAnchorTopY: CGFloat = 0
    private var displayObservation: Task<Void, Never>?
    private var powerWidthObservation: Task<Void, Never>?
    private var appearanceObservation: Task<Void, Never>?
    private var systemAppearanceObservation: NSKeyValueObservation?
    private var reduceMotionObservation: NSKeyValueObservation?
    private var previewWindow: NSWindow?
    private var dashboardWindow: NSWindow?

    /// Charging sip animation. BatteryGlyph implements the sip as a pure phase
    /// function (`sip` 0..<1 over `BatteryGlyph.sipPeriod`); Juice only has to
    /// feed a phase each frame. The timer runs while charging and stops outside
    /// it (and under Reduce Motion), so an idle menu bar costs zero frames.
    private var animationTimer: Timer?
    private var sipEpoch: CFTimeInterval = 0
    private var sipPhase: CGFloat?
    /// True while a menu-panel show/close transition is in flight, to drop
    /// re-entrant status-bar clicks that would otherwise double-toggle.
    private var isPresenting = false

    init(
        viewModel: MenuViewModel,
        settingsWindowController: SettingsWindowController
    ) {
        self.viewModel = viewModel
        self.settingsWindowController = settingsWindowController
        statusItem = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        super.init()

        setupPersistentHostingView()
        startDisplayObservation()
        startAppearanceObservation()
    }

    /// Resolves the user's appearance choice into the AppKit appearance used by
    /// the menu panel and the standalone menu windows, so the menu-bar surface
    /// matches the "Appearance" setting in the settings page.
    private var appearanceForSetting: NSAppearance? {
        Defaults[.appAppearance].nsAppearance
    }

    /// 仪表盘呈现来源。同一个 SwiftUI 根视图用在三个容器里，齿轮回调需要
    /// 知道点击来自哪一个，才能决定设置页弹出时要收起哪些容器。
    private enum DashboardPresentationSource {
        case menuPanel
        case dashboardWindow
        case previewWindow
    }

    private func makeDashboardRootView(
        canSampleBackdrop: Bool = true,
        source: DashboardPresentationSource
    ) -> some View {
        DashboardPopoverView(
            viewModel: viewModel,
            onOpenSettings: { [weak self] tab in
                guard let self else { return }
                self.closeMenuPanel()
                self.previewWindow?.close()
                switch source {
                case .dashboardWindow:
                    // 独立仪表盘保留：启动台打开后点齿轮，窗口留在设置页后面。
                    break
                case .menuPanel, .previewWindow:
                    // 菜单栏 / 预览路径：独立仪表盘保持消失。
                    self.dashboardWindow?.close()
                }
                self.settingsWindowController.showSettings(tab: tab)
            },
            onQuit: { [weak self] in
                self?.viewModel.quit()
            },
            onHeightChange: { [weak self] height in
                self?.applyContentHeight(height)
            }
        )
        .environment(\.juiceCanSampleBackdrop, canSampleBackdrop)
    }

    /// Keep every presentation container in sync with the measured SwiftUI
    /// content height, so hiding cards shrinks the panel instead of leaving
    /// an empty area at the bottom.
    private func applyContentHeight(_ height: CGFloat) {
        if let menuPanel {
            // Atomic top-anchored resize: size and origin land in the window
            // server in one call (2026-11-21 BounceDiag 实测 anchor 恒定、
            // 逐帧无跳变，这套几何是编辑态高度动画的基础).
            let frame = NSRect(
                x: menuPanel.frame.origin.x,
                y: menuPanelAnchorTopY - height,
                width: DashboardLayout.width,
                height: height
            )
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0
                context.allowsImplicitAnimation = false
                menuPanel.setFrame(frame, display: true)
            }
        }
        if let dashboardWindow { dashboardWindow.setContentSize(NSSize(width: DashboardLayout.width, height: height)) }
        if let previewWindow { previewWindow.setContentSize(NSSize(width: DashboardLayout.width, height: height)) }
    }

    private func setupPersistentHostingView() {
        guard let button = statusItem.button else { return }

        button.subviews.forEach { $0.removeFromSuperview() }
        button.title = ""
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        refreshStatusIcon()
    }

    /// Rebuilds the menu-bar item from `BatteryGlyph` (MPL-2.0, see
    /// THIRD_PARTY_NOTICES.md). The glyph is a drawing-handler `NSImage`, so
    /// AppKit rasterizes it at each menu bar's own scale — no 1x/2x snapshot
    /// pair or alpha-subtraction pass is needed; `BatteryGlyph` already cuts
    /// its own holes through the alpha channel. Plain states come back as a
    /// template image (recoloured per menu bar), coloured states as regular
    /// images that keep their fill.
    private func refreshStatusIcon() {
        guard let button = statusItem.button else { return }
        syncSipAnimation()
        let image = makeStatusImage()
        statusItem.length = ceil(image.size.width) + BatteryIndicatorLayout.statusInset * 2
        button.image = image
        button.toolTip = statusTooltip
    }

    /// Matches the per-frame sip driver to the current charge state. BatteryGlyph
    /// draws the sip from a 0..<1 phase; we advance that phase on a timer only
    /// while charging. Outside charging — or under Reduce Motion — the timer is
    /// invalidated and the phase cleared, so the glyph renders its static
    /// mid-drink pose with no background frame cost.
    private func syncSipAnimation() {
        let charging = viewModel.chargingMode == .charging
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if charging && !reduceMotion {
            guard animationTimer == nil else { return }
            sipEpoch = CACurrentMediaTime()
            sipPhase = 0
            let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in self?.tickSipAnimation() }
            }
            RunLoop.main.add(timer, forMode: .common)
            animationTimer = timer
        } else if animationTimer != nil {
            stopSipAnimation()
        }
    }

    @MainActor
    private func tickSipAnimation() {
        guard animationTimer != nil else { return }
        // Reduce Motion can be toggled mid-charge with no glyph refresh to
        // re-sync on, so re-check here and stop on the next frame.
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            || viewModel.chargingMode != .charging {
            stopSipAnimation()
            refreshStatusIcon()
            return
        }
        let elapsed = CACurrentMediaTime() - sipEpoch
        sipPhase = CGFloat(elapsed.truncatingRemainder(dividingBy: BatteryGlyph.sipPeriod)
                            / BatteryGlyph.sipPeriod)
        refreshStatusIcon()
    }

    private func stopSipAnimation() {
        animationTimer?.invalidate()
        animationTimer = nil
        sipPhase = nil
    }

    /// Maps Juice's view model onto the glyph's parameters. The trailing
    /// time text and the estimating clock are deliberately unused: Juice
    /// shows no time estimate in the menu bar.
    private func makeStatusImage() -> NSImage {
        let pct = max(0, min(100, viewModel.displayPercentage))
        let readoutStyle = Defaults[.menuBarReadoutStyle]
        let location = Defaults[.batteryPercentageDisplayLocation]
        let showState = Defaults[.showBatteryStateInStatusIcon]

        let lead: String
        let trailing: String
        switch readoutStyle {
        case .batteryPercentage:
            // "图标内" was removed from the settings picker; a previously
            // saved value still shows the percentage, next to the glyph.
            lead = location == .hidden ? "" : "\(pct)%"
            trailing = ""
        case .systemPower:
            lead = ""
            trailing = formattedPower
        case .batteryAndPower:
            lead = "\(pct)%"
            trailing = formattedPower
        }

        let mode = viewModel.chargingMode
        // 「使用颜色显示电池状态」门控全部彩色状态（低电量红优先于低电量模式黄；
        // 充电绿 / 插电鼓胀由 BatteryGlyph 依据 charging / plugged 绘制），关闭时
        // 图标回归纯 template 单色。
        let fillKind: BatteryFill = {
            guard showState else { return .none }
            if pct <= 20 { return .red }
            if viewModel.isLowPowerModeEnabled { return .yellow }
            return .none
        }()

        // Opaque, appearance-resolving ink, as in upstream battery-time-menubar:
        // the provider runs at DRAW time under each menu bar's real appearance
        // (white in dark, black in light). That makes even the coloured states
        // adapt per display — including the fullscreen-reveal dark bar — without
        // sampling effectiveAppearance (which oscillates during the reveal).
        // It must be fully opaque: labelColor is only ~85% alpha and would paint
        // the glyph translucent grey instead of solid menu-bar ink.
        let ink = NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? .white
                : NSColor(calibratedWhite: 0.11, alpha: 1)
        }

        return BatteryGlyph.image(
            pct: pct,
            charging: showState && mode == .charging,
            plugged: showState && mode == .pluggedIn,
            lead: lead,
            trailing: trailing,
            ink: ink,
            fill: fillKind,
            face: true,
            sip: sipPhase
        )
    }

    private var formattedPower: String {
        String(format: "%.2f W", abs(viewModel.systemPower))
    }

    private var statusTooltip: String {
        JuiceL10n.t(
            "电量 \(viewModel.displayPercentage)% · 系统功率 \(formattedPower)",
            "Battery \(viewModel.displayPercentage)% · System power \(formattedPower)"
        )
    }

    private func startDisplayObservation() {
        displayObservation = Task { [weak self] in
            for await _ in Defaults.updates(
                [.menuBarReadoutStyle, .batteryPercentageDisplayLocation,
                 .showBatteryStateInStatusIcon],
                initial: true
            ) {
                self?.refreshStatusIcon()
            }
        }
        powerWidthObservation = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                refreshStatusIcon()
                await withCheckedContinuation { continuation in
                    withObservationTracking {
                        _ = self.viewModel.systemPower
                        _ = self.viewModel.displayPercentage
                        _ = self.viewModel.chargingMode
                        _ = self.viewModel.isLowPowerModeEnabled
                    } onChange: {
                        Task { @MainActor in continuation.resume() }
                    }
                }
            }
        }
    }

    /// Keeps the appearance of every open dashboard container in sync with the
    /// "Appearance" setting. Without this, switching to「自动」leaves windows
    /// pinned to the NSAppearance captured at creation time (dark stays dark,
    /// light stays light) because `.preferredColorScheme(nil)` falls back to
    /// the stale window environment.
    private func startAppearanceObservation() {
        appearanceObservation = Task { [weak self] in
            for await _ in Defaults.updates([.appAppearance], initial: false) {
                self?.applyAppearanceToOpenContainers()
            }
        }
        // While「自动」is selected (resolved to a concrete appearance), follow
        // live system appearance flips for the open containers. The menu-bar
        // glyph needs no redraw: its ink resolves at draw time under each menu
        // bar's own appearance (and sampling effectiveAppearance here would
        // re-bake one colour for all displays, and oscillate during a reveal).
        systemAppearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            Task { @MainActor in
                self?.applyAppearanceToOpenContainers()
            }
        }
        // Reduce Motion may be flipped while charging with no glyph refresh
        // pending; re-sync the sip driver on change so it stops immediately and
        // restarts if the user turns it back off mid-charge.
        reduceMotionObservation = NSWorkspace.shared.observe(\.accessibilityDisplayShouldReduceMotion) { [weak self] _, _ in
            Task { @MainActor in self?.refreshStatusIcon() }
        }
    }

    private func applyAppearanceToOpenContainers() {
        let appearance = JuiceAppearanceResolver.resolved(Defaults[.appAppearance])
        menuPanel?.appearance = appearance
        dashboardWindow?.appearance = appearance
        previewWindow?.appearance = appearance
    }

    @objc private func togglePopover(_ sender: NSStatusBarButton) {
        // Drop clicks that arrive while a show/close transition is in flight, so
        // rapid clicks cannot double-toggle the menu panel.
        if isPresenting { return }

        if let menuPanel, menuPanel.isVisible {
            closeMenuPanel()
            return
        }

        if let dashboardWindow, dashboardWindow.isVisible {
            dashboardWindow.close()
            isPresenting = true
            Task { [weak self] in
                await Task.yield()
                guard let self else { return }
                self.isPresenting = false
                self.presentMenuPanel(relativeTo: sender)
            }
            return
        }

        presentMenuPanel(relativeTo: sender)
    }

    /// Presents the dashboard in a borderless panel anchored beneath the status
    /// item. Replaces NSPopover so there is no arrow on any macOS build.
    private func presentMenuPanel(relativeTo sender: NSStatusBarButton?) {
        isPresenting = true
        if menuPanel == nil {
            let hostingController = NSHostingController(
                rootView: makeDashboardRootView(canSampleBackdrop: true, source: .menuPanel)
            )
            let panel = JuicePreviewPanel(contentViewController: hostingController)
            panel.styleMask = [.borderless]
            panel.appearance = appearanceForSetting
            panel.setContentSize(NSSize(
                width: DashboardLayout.width,
                height: DashboardLayout.maxHeight
            ))
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.isReleasedWhenClosed = false
            panel.delegate = self
            hostingController.view.wantsLayer = true
            hostingController.view.layer?.cornerRadius = 15
            hostingController.view.layer?.masksToBounds = true
            menuPanel = panel
        } else {
            menuPanel?.appearance = appearanceForSetting
        }
        positionMenuPanel(relativeTo: sender)
        viewModel.menuWillOpen()
        NSApp.activate(ignoringOtherApps: true)
        menuPanel?.makeKeyAndOrderFront(nil)
        menuPanel?.orderFrontRegardless()
        installOutsideClickMonitor()
        isPresenting = false
    }

    /// Anchors the menu panel directly beneath the status-item button (no arrow,
    /// unlike NSPopover). Falls back to centering on the primary screen when the
    /// button is unavailable.
    private func positionMenuPanel(relativeTo button: NSStatusBarButton?) {
        guard let panel = menuPanel else { return }
        let size = panel.frame.size
        if let button, let window = button.window {
            let buttonFrameInWindow = button.convert(button.bounds, to: nil)
            let buttonFrameInScreen = window.convertToScreen(buttonFrameInWindow)
            let xPos = buttonFrameInScreen.midX - size.width / 2
            let topY = buttonFrameInScreen.minY - 4
            menuPanelAnchorTopY = topY
            let yPos = topY - size.height
            panel.setFrameOrigin(NSPoint(x: xPos, y: yPos))
        } else if let screen = NSScreen.screens.first {
            let visibleFrame = screen.visibleFrame
            menuPanelAnchorTopY = visibleFrame.minY + visibleFrame.height
            panel.setFrameOrigin(NSPoint(
                x: visibleFrame.midX - size.width / 2,
                y: visibleFrame.midY - size.height / 2
            ))
        }
    }

    private func installOutsideClickMonitor() {
        guard outsideClickMonitors.isEmpty else { return }
        // Local monitor catches clicks inside our app (desktop, other windows);
        // the global monitor catches clicks on other apps. The status-item
        // button rectangle is excluded so the toggle action handles it instead
        // of being treated as an outside click (avoids a close→reopen flip).
        let local = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            self?.handleOutsideClick(event)
            return event
        }
        let global = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            self?.handleOutsideClick(event)
        }
        if let local { outsideClickMonitors.append(local) }
        if let global { outsideClickMonitors.append(global) }
    }

    private func handleOutsideClick(_ event: NSEvent) {
        guard let panel = menuPanel, panel.isVisible else { return }
        let screenPoint: NSPoint
        if let window = event.window {
            screenPoint = window.convertToScreen(NSRect(origin: event.locationInWindow, size: .zero)).origin
        } else {
            screenPoint = event.locationInWindow
        }
        if panel.frame.contains(screenPoint) { return }
        if let button = statusItem.button, let buttonWindow = button.window {
            let buttonFrame = buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
            if buttonFrame.contains(screenPoint) { return }
        }
        closeMenuPanel()
    }

    func closeMenuPanel() {
        removeOutsideClickMonitor()
        menuPanel?.close()
    }

    private func removeOutsideClickMonitor() {
        for monitor in outsideClickMonitors {
            NSEvent.removeMonitor(monitor)
        }
        outsideClickMonitors.removeAll()
    }

    func showDashboardWindow() {
        if let dashboardWindow {
            dashboardWindow.appearance = appearanceForSetting
            dashboardWindow.makeKeyAndOrderFront(nil)
            dashboardWindow.orderFrontRegardless()
            JuiceDockVisibility.sync()
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        if let menuPanel, menuPanel.isVisible {
            closeMenuPanel()
            Task { [weak self] in
                await Task.yield()
                self?.presentDashboardWindow()
            }
            return
        }

        presentDashboardWindow()
    }

    private func presentDashboardWindow() {
        guard dashboardWindow == nil else { return }

        let hostingController = NSHostingController(
            rootView: makeDashboardRootView(canSampleBackdrop: true, source: .dashboardWindow)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = JuiceL10n.t("Juice 仪表盘", "Juice Dashboard")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.appearance = appearanceForSetting
        window.setContentSize(NSSize(
            width: DashboardLayout.width,
            height: DashboardLayout.maxHeight
        ))
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        hostingController.view.wantsLayer = true
        hostingController.view.layer?.cornerRadius = 15
        hostingController.view.layer?.masksToBounds = true

        dashboardWindow = window
        viewModel.menuWillOpen()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        JuiceDockVisibility.sync()
        NSApp.activate(ignoringOtherApps: true)
    }

    func showPopoverForPreview() {
        guard let button = statusItem.button, menuPanel?.isVisible != true, !isPresenting else { return }
        presentMenuPanel(relativeTo: button)
    }

    func showWindowForPreview() {
        guard previewWindow == nil else { return }

        let hostingController = NSHostingController(
            rootView: makeDashboardRootView(canSampleBackdrop: true, source: .previewWindow)
        )
        let panel = JuicePreviewPanel(contentViewController: hostingController)
        panel.styleMask = [.borderless]
        panel.appearance = appearanceForSetting
        panel.setContentSize(NSSize(
            width: DashboardLayout.width,
            height: DashboardLayout.maxHeight
        ))
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        if let screen = NSScreen.screens.first {
            let visibleFrame = screen.visibleFrame
            panel.setFrameOrigin(
                NSPoint(
                    x: visibleFrame.midX - DashboardLayout.width / 2,
                    y: visibleFrame.midY - DashboardLayout.maxHeight / 2
                )
            )
        } else {
            panel.center()
        }

        hostingController.view.wantsLayer = true
        hostingController.view.layer?.cornerRadius = 15
        hostingController.view.layer?.masksToBounds = true

        previewWindow = panel
        viewModel.menuWillOpen()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
    }

    nonisolated func windowWillClose(_ notification: Notification) {
        MainActor.assumeIsolated {
            guard let closedWindow = notification.object as? NSWindow else { return }
            JuiceDockVisibility.sync(excluding: closedWindow)
            if closedWindow === dashboardWindow {
                dashboardWindow = nil
                viewModel.menuDidClose()
            } else if closedWindow === previewWindow {
                previewWindow = nil
                viewModel.menuDidClose()
            } else if closedWindow === menuPanel {
                menuPanel = nil
                removeOutsideClickMonitor()
                viewModel.menuDidClose()
            }
        }
    }

    deinit {
        animationTimer?.invalidate()
        displayObservation?.cancel()
        powerWidthObservation?.cancel()
        appearanceObservation?.cancel()
        systemAppearanceObservation?.invalidate()
        reduceMotionObservation?.invalidate()
    }
}

private final class JuicePreviewPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}
