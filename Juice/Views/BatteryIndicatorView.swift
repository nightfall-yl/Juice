import SwiftUI

/// Shared geometry keeps the menu-bar allocation aligned with the rendered icon.
enum BatteryIndicatorLayout {
    static let bodyWidth: CGFloat = 19
    static let bodyHeight: CGFloat = 12
    static let insideBodyWidth: CGFloat = 24
    static let insideBodyHeight: CGFloat = 13
    static let terminalWidth: CGFloat = 2
    static let terminalHeight: CGFloat = 4
    static let terminalSpacing: CGFloat = 1
    static let outsideTextSpacing: CGFloat = 2
    static let statusInset: CGFloat = 1
    /// Also used by StatusBarManager to measure the menu-bar slot width.
    static let percentageFontSize: CGFloat = 12

    static func width(insidePercentage: Bool) -> CGFloat {
        (insidePercentage ? insideBodyWidth : bodyWidth) + terminalSpacing + terminalWidth
    }
}

struct BatteryIndicatorView: View {
    let batteryLevel: Int
    let chargingMode: ChargingMode
    var isLowPowerModeEnabled: Bool = false
    var percentageDisplayLocation: PercentageDisplayLocation = .hidden
    var showState: Bool = false
    /// Renders only the knockout ink (inverse numerals / glyph) at full
    /// alpha, for the template-snapshot pipeline: the status bar subtracts
    /// this layer from the composited snapshot so the holes are genuinely
    /// transparent in the bitmap (template recolouring flattens colour
    /// contrast, so the hole must live in the alpha channel).
    var holeOnly: Bool = false

    @Environment(\.colorScheme) private var colorScheme

    private var shouldShowInsidePercentage: Bool {
        percentageDisplayLocation == .insideIcon
    }

    private var shouldShowOutsidePercentage: Bool {
        percentageDisplayLocation == .nextToIcon
    }

    private var isCritical: Bool {
        showState && batteryLevel <= 20
    }

    /// macOS 15 draws the menu-bar battery as a monochrome template image: the
    /// outline, the level fill and the terminal all use the menu-bar foreground
    /// colour. Only the two system warnings are tinted (low battery, Low Power
    /// Mode); charging is communicated by the bolt glyph instead of a colour.
    private var fillColor: Color {
        if isCritical { return JuiceTheme.coral }
        if isLowPowerModeEnabled { return JuiceTheme.gold }
        return .primary
    }

    /// Numerals and glyphs sit on top of the solid fill, so they need the
    /// opposite of the menu-bar foreground colour in both appearances.
    private var inverseColor: Color {
        colorScheme == .dark ? Color.black : Color.white
    }

    /// Fully opaque foreground colour, used for the solid glyph drawn over
    /// the transparent part of the cell (macOS-style knockout).
    private var opaqueLabelColor: Color {
        colorScheme == .dark ? .white : .black
    }

    private enum Layout {
        static let cornerRadius: CGFloat = 2.5
        static let strokeWidth: CGFloat = 1
        // 2.0pt keeps every geometry edge on the integer pixel grid at both
        // 1x (secondary displays) and 2x: stroke 1px, gap 1px, cell crisp.
        // The 0.5pt gap at 1.5pt inset was invisible on 1x screens.
        static let inset: CGFloat = 2.0
        static let contentCornerRadius: CGFloat = 1.2
        static var percentageFontSize: CGFloat { BatteryIndicatorLayout.percentageFontSize }
        static let insideFontSize: CGFloat = 9.5
        static let insideFullFontSize: CGFloat = 8.8
        static let levelAnimation: Animation = .easeInOut(duration: 0.25)
    }

    var body: some View {
        if holeOnly {
            holeBody
        } else {
            statusBody
        }
    }

    /// Normal presentation: battery + terminal (+ optional leading text).
    private var statusBody: some View {
        HStack(spacing: BatteryIndicatorLayout.outsideTextSpacing) {
            if shouldShowOutsidePercentage {
                Text("\(batteryLevel)%")
                    .font(.system(size: Layout.percentageFontSize))
                    .monospacedDigit()
            }

            HStack(spacing: BatteryIndicatorLayout.terminalSpacing) {
                batteryBody
                BatteryTerminal(
                    width: BatteryIndicatorLayout.terminalWidth,
                    height: BatteryIndicatorLayout.terminalHeight,
                    cornerRadius: 0.75
                )
            }
        }
        .foregroundStyle(.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    /// Hole-only presentation: identical layout to `statusBody` — the
    /// terminal is present but fully transparent so the battery sits at the
    /// same x as the main snapshot (`.frame` would otherwise centre the
    /// terminal-less body 1.5pt right, and the misaligned subtraction would
    /// eat the outline / terminal and leave ghost edges). Every knockout
    /// element is drawn at full alpha for the alpha-subtraction pass.
    private var holeBody: some View {
        HStack(spacing: BatteryIndicatorLayout.outsideTextSpacing) {
            if shouldShowOutsidePercentage {
                Text("\(batteryLevel)%")
                    .font(.system(size: Layout.percentageFontSize))
                    .monospacedDigit()
                    .hidden()
            }
            HStack(spacing: BatteryIndicatorLayout.terminalSpacing) {
                batteryBody
                BatteryTerminal(
                    width: BatteryIndicatorLayout.terminalWidth,
                    height: BatteryIndicatorLayout.terminalHeight,
                    cornerRadius: 0.75
                )
                .opacity(0)
            }
        }
        .fixedSize()
    }

    private var accessibilityDescription: String {
        var parts = [
            JuiceL10n.t(
                "电池电量 \(batteryLevel)%",
                "Battery level \(batteryLevel)%"
            )
        ]
        switch chargingMode {
        case .charging: parts.append(JuiceL10n.t("正在充电"))
        case .pluggedIn: parts.append(JuiceL10n.t("已接通电源", "Plugged In"))
        case .discharging: break
        }
        if isLowPowerModeEnabled {
            parts.append(JuiceL10n.t("低电量模式", "Low Power Mode"))
        }
        return parts.joined(separator: "，")
    }

    /// The level-fill rect in body coordinates, matching the painted fill.
    private var fillMask: some View {
        GeometryReader { g in
            RoundedRectangle(cornerRadius: Layout.contentCornerRadius)
                .frame(
                    width: fillWidth(usableWidth: g.size.width - Layout.inset * 2),
                    height: g.size.height - Layout.inset * 2
                )
                .padding(Layout.inset)
        }
    }

    /// Knockout ink at full alpha (holeOnly mode).
    @ViewBuilder private var holeInk: some View {
        if shouldShowInsidePercentage {
            insideContent
                .foregroundColor(.black)
        } else if chargingMode != .discharging {
            glyphImage(opacity: 1)
                .foregroundColor(.black)
                .frame(
                    width: BatteryIndicatorLayout.bodyWidth,
                    height: BatteryIndicatorLayout.bodyHeight
                )
                .mask { fillMask }
        }
    }

    private var batteryBody: some View {
        ZStack {
            if holeOnly {
                holeInk
            } else {
                // macOS 15: a crisp single-colour outline over a transparent
                // interior. There is no tinted "track" behind the level fill.
                RoundedRectangle(cornerRadius: Layout.cornerRadius)
                    .strokeBorder(.primary, lineWidth: Layout.strokeWidth)

                if shouldShowInsidePercentage {
                    // Solid cell with inverse-colour numerals and glyph. (The
                    // outside mode uses true knockouts; here the cell is fully
                    // covered by the fill so opaque fill + inverse ink looks
                    // identical.)
                    ZStack {
                        RoundedRectangle(cornerRadius: Layout.contentCornerRadius)
                            .fill(fillColor)
                        insideContent
                            .foregroundColor(inverseColor)
                            .opacity(0.9)
                    }
                } else {
                    // macOS-style knockout without compositing tricks:
                    // 1) glyph solid in the foreground colour (visible over the
                    //    empty interior),
                    // Both glyph layers only render while a power source is
                    // attached; on battery power (.discharging) the cell shows
                    // the bare outline + level fill, matching the system look.
                    if chargingMode != .discharging {
                        glyphImage(opacity: 0.72)
                            .foregroundColor(opaqueLabelColor)
                        // 2) the level fill painted over it,
                        GeometryReader { geo in
                            RoundedRectangle(cornerRadius: Layout.contentCornerRadius)
                                .fill(fillColor)
                                .frame(width: fillWidth(usableWidth: geo.size.width))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .animation(Layout.levelAnimation, value: batteryLevel)
                        }
                        .padding(Layout.inset)
                        // 3) the glyph again in the inverse colour, clipped to the
                        //    fill rect (visible over the fill only) — the same look
                        //    as the system's knocked-out charging glyph, with no
                        //    double-composited backing layer.
                        glyphImage(opacity: 0.72)
                            .foregroundColor(inverseColor)
                            .frame(
                                width: BatteryIndicatorLayout.bodyWidth,
                                height: BatteryIndicatorLayout.bodyHeight
                            )
                            .mask { fillMask }
                    } else {
                        GeometryReader { geo in
                            RoundedRectangle(cornerRadius: Layout.contentCornerRadius)
                                .fill(fillColor)
                                .frame(width: fillWidth(usableWidth: geo.size.width))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .animation(Layout.levelAnimation, value: batteryLevel)
                        }
                        .padding(Layout.inset)
                    }
                }
            }
        }
        .frame(
            width: shouldShowInsidePercentage ? BatteryIndicatorLayout.insideBodyWidth : BatteryIndicatorLayout.bodyWidth,
            height: shouldShowInsidePercentage ? BatteryIndicatorLayout.insideBodyHeight : BatteryIndicatorLayout.bodyHeight
        )
    }

    private func fillWidth(usableWidth: CGFloat) -> CGFloat {
        usableWidth * CGFloat(min(100, max(0, batteryLevel))) / 100
    }

    private var insideContent: some View {
        HStack(spacing: 0.5) {
            Text(verbatim: "\(batteryLevel)")
                .font(.system(
                    size: batteryLevel >= 100
                        ? Layout.insideFullFontSize : Layout.insideFontSize,
                    weight: .semibold
                ))
                .monospacedDigit()
                .fixedSize()
                // Digit ink sits above/below the line-box centre depending on
                // the font size (9.5pt for ≤99, 8.8pt for 100), so the numerals
                // need a per-tier optical nudge to stay vertically centred.
                .transformEffect(CGAffineTransform(
                    translationX: 0,
                    y: batteryLevel >= 100 ? -0.25 : 0.5
                ))
            if chargingMode != .discharging {
                glyphImage(opacity: 0.9)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }

    /// The charging glyph with its optical centring transforms. Drawn twice in
    /// the outside mode (solid foreground glyph + inverse glyph masked to the
    /// fill rect) and once inside the filled cell.
    private func glyphImage(opacity: Double) -> some View {
        Image(systemName: chargingMode == .charging ? "bolt.fill" : "powerplug.fill")
            .resizable()
            .scaledToFit()
            .frame(
                // A1: glyphs scaled up — ink may exceed the cell and touch the
                // frame's inner edge (9pt tall within the 12pt body).
                width: chargingMode == .charging ? 4 * 9 / 6.5 : 9.2,
                height: chargingMode == .charging ? 9.2 : 9.8
            )
            // The plug glyph points right by default; rotate it to point up.
            .rotationEffect(.degrees(chargingMode == .charging ? 0 : -90))
            // SF Symbols render optically offset from their frame centre.
            // Measured (offscreen, 2x): bolt sits 0.25pt low; the rotated
            // plug sits 0.375pt right. Nudge each back to centre (scaled).
            .transformEffect(CGAffineTransform(
                translationX: chargingMode == .charging ? 0 : -0.375 * 9.2 / 6.5,
                y: chargingMode == .charging ? -0.25 * 9 / 6.5 : 0
            ))
            // Softened to 0.72 (≈ terminal's 0.85 × 0.9) so the glyph ink
            // reads slightly lighter than the numerals; the two knockout
            // layers are mutually exclusive so no double-compositing occurs.
            // holeOnly passes 1.0 so the subtraction pass clears the hole
            // fully.
            .opacity(opacity)
    }
}

struct BatteryTerminal: View {
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 0,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: cornerRadius,
            topTrailingRadius: cornerRadius
        )
        .fill(.primary)
        .frame(width: width, height: height)
        .opacity(0.9)
    }
}
