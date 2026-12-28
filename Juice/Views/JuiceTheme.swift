import AppKit
import Defaults
import SwiftUI

enum JuiceTheme {
    static let jade = Color(red: 0.18, green: 0.84, blue: 0.50)
    static let mint = Color(red: 0.40, green: 0.92, blue: 0.68)
    static let ocean = Color(red: 0.24, green: 0.56, blue: 0.98)
    static let sky = Color(red: 0.36, green: 0.74, blue: 0.98)
    static let violet = Color(red: 0.55, green: 0.42, blue: 0.98)
    static let pink = Color(red: 0.90, green: 0.38, blue: 0.86)
    static let amber = Color(red: 1.00, green: 0.59, blue: 0.18)
    static let gold = Color(red: 1.00, green: 0.76, blue: 0.27)
    static let coral = Color(red: 0.98, green: 0.34, blue: 0.30)

    // Deep "ink" variants for colored TEXT / small ICONS on light surfaces.
    // The accents above are tuned for dark surfaces and wash out on the light,
    // translucent dashboard cards; only foreground uses switch to these inks.
    // The red / orange / green inks match the hero card's existing deep values.
    static let coralInk = Color(red: 0.80, green: 0.16, blue: 0.14)
    static let amberInk = Color(red: 0.78, green: 0.40, blue: 0.04)
    static let jadeInk = Color(red: 0.05, green: 0.52, blue: 0.28)
    static let oceanInk = Color(red: 0.06, green: 0.40, blue: 0.80)
    static let violetInk = Color(red: 0.42, green: 0.28, blue: 0.85)

    /// Semantic compensation for colored foreground on translucent light cards.
    /// Maps every accent to a deeper readable ink in light mode; dark mode is
    /// untouched. Decorative fills (bars, gradients, glows, badge backgrounds,
    /// legend swatches, flow lines) keep calling the vivid accents directly —
    /// this is for text glyphs and small monochrome icons only.
    static func legibleTextTint(_ color: Color, scheme: ColorScheme) -> Color {
        guard scheme == .light else { return color }
        if color == jade || color == mint { return jadeInk }
        if color == amber || color == gold { return amberInk }
        if color == coral || color == pink { return coralInk }
        if color == ocean || color == sky { return oceanInk }
        if color == violet { return violetInk }
        return color
    }

    static let generalColors = [ocean, sky]
    static let dashboardColors = [violet, pink]
    static let chargingColors = [jade, mint]
    static let automationColors = [amber, gold]
    /// Fixed sRGB #5856D6 (the HTML prototype's `advanced` pair). The old
    /// `Color.indigo` is a dynamic system color, which made the badge gradient
    /// shift between light and dark appearance.
    static let advancedColors = [Color(red: 0.345, green: 0.337, blue: 0.839), violet]
    static let aboutColors = [coral, amber]

    /// Settings sidebar "Permissions" tab identity: ocean→violet, distinct
    /// from General's pure blue pair.
    static let permissionColors = [ocean, violet]
}

// MARK: - Settings card color context (Assets/HTML/settings-prototype.html, 2026-11-11)

/// A settings card publishes its color pair to every descendant so
/// "one card = one color pair" holds without rewriting each row's call site.
/// `nil` means outside a settings card (dashboard, sheets, sidebar), where
/// components keep their classic translucent badge painting unchanged.
private struct JuiceCardColorsKey: EnvironmentKey {
    static let defaultValue: [Color]? = nil
}

extension EnvironmentValues {
    var juiceCardColors: [Color]? {
        get { self[JuiceCardColorsKey.self] }
        set { self[JuiceCardColorsKey.self] = newValue }
    }
}

/// Settings-window-only L2 card fill. The global card token (#FCFCFC) reads
/// close to pure white against the settings grey detail pane, so the settings
/// window switches its cards to a dimmer neutral. The dashboard and menu views
/// never set this flag and keep the global token.
private struct JuiceSettingsCardFillKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var juiceUsesSettingsCardFill: Bool {
        get { self[JuiceSettingsCardFillKey.self] }
        set { self[JuiceSettingsCardFillKey.self] = newValue }
    }
}

extension JuiceTheme {
    /// Detail-area badges use the sidebar's 135° solid gradient but at 90%
    /// saturation (HSL saturation × 0.9 ≡ mixing 10% same-lightness grey),
    /// matching `BADGE_SATURATION` in the HTML prototype. Sidebar badges stay
    /// at 100% because they are drawn directly in `SettingsView.sidebarRow`.
    static func badgeColors(_ colors: [Color]) -> [Color] {
        colors.map { desaturated($0, factor: 0.9) }
    }

    private static func desaturated(_ color: Color, factor: CGFloat) -> Color {
        guard let rgb = NSColor(color).usingColorSpace(.sRGB) else {
            return color
        }
        let r = rgb.redComponent
        let g = rgb.greenComponent
        let b = rgb.blueComponent
        let l = (max(r, g, b) + min(r, g, b)) / 2
        return Color(
            red: l + factor * (r - l),
            green: l + factor * (g - l),
            blue: l + factor * (b - l)
        )
    }
}

// MARK: - New Glass surface system (`Assets/HTML/material-evolution.html`, plan A + B + L4)

/// macOS supplies the glass on surfaces that can sample a backdrop; the app
/// owns one fixed neutral level scale and one readability promise.
/// L0 window / L1 chrome / L2 card / L3 emphasis. L4 controls carry only a
/// hairline fill and are drawn by their own views.
enum JuiceSurfaceLevel {
    case window
    case chrome
    case card
    case emphasis
}

enum JuiceSurfaceTokens {
    /// Fixed values from `Assets/HTML/material-evolution.html` §02 (ex gross-glass):
    /// light #F4F5F6 / #F8F8F8 /
    /// #FCFCFC, dark #232326 / #28282B / #2D2D31. L1 > L0 and L2 > L0 stay
    /// constant across appearance, container and system state.
    static func color(
        _ level: JuiceSurfaceLevel,
        scheme: ColorScheme
    ) -> Color {
        let light = scheme != .dark
        switch level {
        case .window: return light ? rgb(244, 245, 246) : rgb(35, 35, 38)
        case .chrome: return light ? rgb(248, 248, 248) : rgb(40, 40, 43)
        case .card: return light ? rgb(252, 252, 252) : rgb(45, 45, 49)
        case .emphasis: return light ? rgb(233, 246, 239) : rgb(26, 46, 36)
        }
    }

    private static func rgb(
        _ red: CGFloat,
        _ green: CGFloat,
        _ blue: CGFloat
    ) -> Color {
        Color(
            nsColor: NSColor(
                calibratedRed: red / 255,
                green: green / 255,
                blue: blue / 255,
                alpha: 1
            )
        )
    }

    /// Settings-window card fill. Sits a shade below the global `.card` token
    /// so cards don't read as pure white on the grey settings detail pane;
    /// dark keeps the global token. Only the settings window opts in via
    /// `juiceUsesSettingsCardFill`.
    static func settingsCardColor(scheme: ColorScheme) -> Color {
        scheme == .dark ? color(.card, scheme: .dark) : rgb(245, 245, 247)
    }

    /// One 1pt neutral stroke is the only hierarchy signal on a card.
    static func stroke(scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.10)
            : Color.black.opacity(0.09)
    }

    /// L4 controls: a barely-there fill so the 1pt border stays legible on
    /// top of live glass. Values from `Assets/HTML/material-evolution.html` §02.
    static func controlFill(scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.055)
            : Color.white.opacity(0.24)
    }

    /// A tint over the live backdrop material. Dark stays at the frozen
    /// rgb(30,30,34) 0.24 to keep the dark glass's solid, frosted feel. Light is
    /// now fully transparent: on a light wallpaper any white lift flattened the
    /// backdrop's contrast and made the glass read as opaque, so the system
    /// material is left untinted. AppKit's `.popover` carries its own tint.
    static func glassTint(scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 30 / 255, green: 30 / 255, blue: 34 / 255).opacity(0.24)
            : Color.clear
    }

    /// Dashboard card fill alpha: the L2 token paint is drawn at this opacity
    /// so the L0 glass sampled by the window shows through (方案 A). Only the
    /// dashboard opts in; settings cards keep the fully opaque token color.
    /// Light is thinner (0.3 vs dark 0.4): translucent white lifts and flattens
    /// a light backdrop, while dark paint only dims it and keeps contours, so
    /// the same alpha reads as "see-through" in dark but "milky" in light.
    static func dashboardCardAlpha(scheme: ColorScheme) -> CGFloat {
        scheme == .dark ? 0.4 : 0.3
    }
}

/// Frozen parameters of the "方案 A" glass prototype. The rim-light alpha is
/// the one master knob; every other layer scales off it with the same fixed
/// coefficients as the prototype CSS. The user confirmed the coupling
/// (rim thickness follows rim light) should stay as-is.
private enum JuiceGlassTokens {
    static let rimLightAlpha: CGFloat = 0.20
    static let rimWidth: CGFloat = 40
    static let rimAlphaScale: CGFloat = 0.55
    static let topHighlightScale: CGFloat = 0.30
    static let innerGlowScale: CGFloat = 0.07
    static let bottomRightScale: CGFloat = 0.55
    static let darkRimLightScale: CGFloat = 0.38
    static let darkBottomRightScale: CGFloat = 0.18
    static let darkTopHighlightScale: CGFloat = 0.12
    static let darkEdgeShadeScale: CGFloat = 0.34
    static let lightEdgeShadeScale: CGFloat = 0.16
}

/// Static glass approximation: rim thickness, inset glow, top highlight and a
/// 1pt corner-to-corner gradient stroke. Everything is SwiftUI drawing, so it
/// needs no backdrop bitmap and works from macOS 14 on. This corresponds to
/// layers 3 / 5 and the 1pt stroke of the glasswork material; blur, saturation
/// and brightness stay with the system `NSVisualEffectView`, and dispersion
/// (layer 2 of the lens) is deliberately not implemented.
private struct JuiceGlassOverlay: View {
    let shape: RoundedRectangle
    let scheme: ColorScheme

    private var dark: Bool { scheme == .dark }
    private var light: CGFloat { JuiceGlassTokens.rimLightAlpha }
    private var rim: CGFloat { JuiceGlassTokens.rimWidth }
    private var rimAlpha: CGFloat { light * JuiceGlassTokens.rimAlphaScale }

    var body: some View {
        let topLeft = light * (dark ? JuiceGlassTokens.darkRimLightScale : 1)
        let bottomRight = light * (dark
            ? JuiceGlassTokens.darkBottomRightScale
            : JuiceGlassTokens.bottomRightScale)
        let topHighlight = light * (dark
            ? JuiceGlassTokens.darkTopHighlightScale
            : JuiceGlassTokens.topHighlightScale)
        let edgeShade = rimAlpha * (dark
            ? JuiceGlassTokens.darkEdgeShadeScale
            : JuiceGlassTokens.lightEdgeShadeScale)

        ZStack {
            // 3 - rim thickness: clear in the middle, shaded toward the edge.
            shape.fill(
                RadialGradient(
                    colors: [.clear, Color.black.opacity(edgeShade)],
                    center: .center,
                    startRadius: 0,
                    endRadius: rim * 2
                )
            )
            // 5a - soft inset glow.
            shape.strokeBorder(
                Color.white.opacity(light * JuiceGlassTokens.innerGlowScale),
                lineWidth: rim / 8
            )
            // 5b - top highlight.
            shape.fill(
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(topHighlight), location: 0),
                        .init(color: .clear, location: 0.16)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            // 5c - top-left / bottom-right rim light as a 1pt gradient stroke.
            shape.strokeBorder(
                LinearGradient(
                    stops: [
                        .init(color: Color.white.opacity(topLeft), location: 0),
                        .init(color: .clear, location: 0.26),
                        .init(color: .clear, location: 0.70),
                        .init(color: Color.white.opacity(bottomRight), location: 1)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1
            )
        }
    }
}

/// Real backdrop-sampling material for macOS 15 and earlier. On macOS 26+
/// `glassEffect` replaces it; that version branch lives in
/// `JuiceLevelSurface` only.
struct JuiceBackdropMaterial: NSViewRepresentable {
    @Default(.appAppearance) private var appAppearance

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = appAppearance.nsAppearance
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.appearance = appAppearance.nsAppearance
    }
}

extension AppAppearance {
    var nsAppearance: NSAppearance? {
        switch self {
        case .auto: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

/// Observes the **system** appearance so「自动」can be resolved to a concrete
/// ColorScheme. Needed because `.preferredColorScheme(nil)` is sticky in an
/// AppKit-hosted SwiftUI hierarchy: switching from an explicit value back to
/// nil does not clear the previous override, so「自动」must be re-applied as an
/// explicit value derived from the system appearance instead.
@MainActor
final class SystemAppearanceMonitor: ObservableObject {
    @Published var isDark: Bool

    private var observation: NSKeyValueObservation?

    init() {
        isDark = Self.currentSystemIsDark()
        observation = NSApp.observe(\.effectiveAppearance) { [weak self] app, _ in
            let dark = Self.isDark(app.effectiveAppearance)
            Task { @MainActor in
                self?.isDark = dark
            }
        }
    }

    deinit {
        observation?.invalidate()
    }

    nonisolated private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    /// Called only from `init()`, which is on the main actor, so this inherits
    /// the class isolation and may read `NSApp.effectiveAppearance` directly.
    /// `isDark(_:)` stays nonisolated because the KVO callback needs it.
    private static func currentSystemIsDark() -> Bool {
        isDark(NSApp.effectiveAppearance)
    }
}

enum JuiceAppearanceResolver {
    /// Concrete NSAppearance for a user setting. 「自动」resolves to the current
    /// system appearance (aqua / darkAqua) instead of returning nil, so windows
    /// always receive a real appearance change and can never stay pinned to
    /// the value captured when they were created.
    @MainActor
    static func resolved(_ setting: AppAppearance) -> NSAppearance? {
        switch setting {
        case .light:
            return NSAppearance(named: .aqua)
        case .dark:
            return NSAppearance(named: .darkAqua)
        case .auto:
            let systemIsDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSAppearance(named: systemIsDark ? .darkAqua : .aqua)
        }
    }
}

private struct JuiceBackdropSamplingKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Whether the hosting AppKit container can sample the content behind it.
    /// An `NSPopover` can; the transparent settings `NSWindow`, the
    /// standalone dashboard `NSWindow` and the preview `NSPanel` cannot.
    var juiceCanSampleBackdrop: Bool {
        get { self[JuiceBackdropSamplingKey.self] }
        set { self[JuiceBackdropSamplingKey.self] = newValue }
    }
}

enum JuiceReadabilityStrategy: String {
    case systemMaterial
    case compatible
    case opaque
}

enum JuiceReadabilitySource: String {
    case followSystem
    case systemReduceTransparency
    case containerFallback
}

struct JuiceReadabilityResolution {
    let strategy: JuiceReadabilityStrategy
    let source: JuiceReadabilitySource
}

enum JuiceReadability {
    /// The only version branch in the app. On macOS 26+ `glassEffect` is the
    /// system material; older systems use `NSVisualEffectView(.popover)`,
    /// which is also real backdrop-sampling glass, not a solid fallback.
    static var supportsSystemMaterial: Bool {
        if #available(macOS 26, *) { return true }
        return false
    }

    /// Priority: system Reduce Transparency > container capability >
    /// follow system.
    static func resolve(
        reduceTransparency: Bool,
        canSampleBackdrop: Bool
    ) -> JuiceReadabilityResolution {
        if reduceTransparency {
            return JuiceReadabilityResolution(
                strategy: .opaque, source: .systemReduceTransparency)
        }
        if !canSampleBackdrop {
            return JuiceReadabilityResolution(
                strategy: .opaque, source: .containerFallback)
        }
        return JuiceReadabilityResolution(
            strategy: supportsSystemMaterial ? .systemMaterial : .compatible,
            source: .followSystem
        )
    }

    /// Dashboard cards are translucent only when the container is actually
    /// showing L0 glass. Under any opaque strategy (system Reduce Transparency
    /// or a container that cannot sample a backdrop) the card paint returns to
    /// fully opaque so text contrast stays measurable.
    static func dashboardCardAlpha(
        reduceTransparency: Bool,
        canSampleBackdrop: Bool,
        scheme: ColorScheme
    ) -> CGFloat {
        let resolution = resolve(
            reduceTransparency: reduceTransparency,
            canSampleBackdrop: canSampleBackdrop
        )
        return resolution.strategy == .opaque
            ? 1
            : JuiceSurfaceTokens.dashboardCardAlpha(scheme: scheme)
    }
}

/// The single painting outlet. No other view owns a material, gradient,
/// blur or overall opacity.
struct JuiceLevelSurface: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.juiceCanSampleBackdrop) private var canSampleBackdrop
    @Environment(\.juiceUsesSettingsCardFill) private var usesSettingsCardFill

    let level: JuiceSurfaceLevel
    var cornerRadius: CGFloat = 0
    /// Dashboard cards only: draw the opaque token paint translucent so the
    /// L0 glass underneath shows through. Settings / sheets never pass this,
    /// so their `.card` surfaces stay fully opaque. Forced back to 1 whenever
    /// the readability resolution is opaque.
    var translucentCard = false

    private var resolution: JuiceReadabilityResolution {
        JuiceReadability.resolve(
            reduceTransparency: reduceTransparency,
            canSampleBackdrop: canSampleBackdrop
        )
    }

    private var cardFillAlpha: CGFloat {
        guard translucentCard, level == .card else { return 1 }
        return JuiceReadability.dashboardCardAlpha(
            reduceTransparency: reduceTransparency,
            canSampleBackdrop: canSampleBackdrop,
            scheme: colorScheme
        )
    }

    /// Only L0 can carry live glass, and only on a container that can sample
    /// a backdrop when neither the system nor the user asked for opacity.
    /// macOS 26+ uses `glassEffect`; macOS 15 and earlier use the real
    /// `.popover` / `.behindWindow` material. L1/L2/L3 stay on the authored
    /// tokens so their fixed offsets remain measurable.
    private var usesBackdropMaterial: Bool {
        resolution.strategy != .opaque && level == .window
    }

    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: cornerRadius,
            style: .continuous
        )
        let base = usesSettingsCardFill && level == .card
            ? JuiceSurfaceTokens.settingsCardColor(scheme: colorScheme)
            : JuiceSurfaceTokens.color(level, scheme: colorScheme)

        ZStack {
            if usesBackdropMaterial {
                if #available(macOS 26, *) {
                    Color.clear
                        .glassEffect(.regular, in: shape)
                } else {
                    JuiceBackdropMaterial()
                }
                shape.fill(JuiceSurfaceTokens.glassTint(scheme: colorScheme))
                // macOS 26+ owns the highlight and refraction already; adding
                // the drawn approximation there would double the glass.
                if !JuiceReadability.supportsSystemMaterial {
                    JuiceGlassOverlay(shape: shape, scheme: colorScheme)
                }
            } else {
                shape.fill(base.opacity(cardFillAlpha))
            }
        }
        .clipShape(shape)
        .allowsHitTesting(false)
    }
}

struct JuiceWindowBackdrop: View {
    var body: some View {
        JuiceLevelSurface(level: .window)
            .ignoresSafeArea()
    }
}

struct JuiceMaterialLayer: View {
    var cornerRadius: CGFloat = 0
    /// Dashboard-only: let the L0 glass show through the card paint. Settings
    /// and sheets keep the default `false` and stay fully opaque.
    var translucent = false

    var body: some View {
        JuiceLevelSurface(
            level: .card,
            cornerRadius: cornerRadius,
            translucentCard: translucent
        )
    }
}

/// Hover-only tint band in the dashboard's bottom 11pt gap (2026-11-21 v2):
/// ocean gradient rising from the panel bottom edge plus a hairline. The
/// dashboard shows it on hover; painting lives here with the other outlets so
/// the fixed L0–L3 level scale stays measurable.
struct JuiceFooterHintSurface: View {
    @Environment(\.colorScheme) private var colorScheme

    private var tintAlpha: Double {
        colorScheme == .dark ? 0.16 : 0.09
    }

    private var edgeAlpha: Double {
        colorScheme == .dark ? 0.34 : 0.25
    }

    var body: some View {
        LinearGradient(
            colors: [
                Color.clear,
                JuiceTheme.ocean.opacity(tintAlpha),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(JuiceTheme.ocean.opacity(edgeAlpha))
                .frame(height: 1)
        }
        .allowsHitTesting(false)
    }
}

/// The settings window and its sheets cannot sample a backdrop. Force the
/// capability flag here instead of relying on environment inheritance.
struct JuiceSettingsBackground: View {
    var body: some View {
        JuiceWindowBackdrop()
            .environment(\.juiceCanSampleBackdrop, false)
    }
}

struct JuiceIconBadge: View {
    @Environment(\.juiceCardColors) private var cardColors

    let icon: String
    let colors: [Color]
    var size: CGFloat = 36
    var cornerRadius: CGFloat? = nil
    /// Force the legacy tint + stroke painting (16% fill / 34% border / tail
    /// glyph, no drop shadow) even inside a settings card. `JuiceNotice`
    /// uses this so its icon follows the theme like the panel it sits in.
    var legacyStyle: Bool = false

    /// Inside a settings card every badge inherits the card's color pair;
    /// outside (dashboard / sheets) the caller's own pair still applies.
    private var effectiveColors: [Color] { cardColors ?? colors }

    var body: some View {
        let radius = cornerRadius ?? max(6, size * 0.27)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let tint = effectiveColors.first ?? JuiceTheme.jade
        let iconTint = effectiveColors.last ?? tint
        let useGradient = (cardColors != nil) && !legacyStyle

        let gradientBadge = ZStack {
            shape.fill(
                LinearGradient(
                    colors: JuiceTheme.badgeColors(effectiveColors),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            JuiceBadgeIcon(icon: icon, size: size * 0.46)
                .foregroundStyle(.white)
        }

        let tintedBadge = ZStack {
            shape.fill(tint.opacity(0.16))
            shape.strokeBorder(tint.opacity(0.34), lineWidth: 1)
            JuiceBadgeIcon(icon: icon, size: size * 0.46)
                .foregroundStyle(iconTint)
        }

        return Group {
            if useGradient {
                gradientBadge
            } else if legacyStyle {
                tintedBadge
            } else {
                tintedBadge
                    .shadow(color: tint.opacity(0.16), radius: 4, y: 2)
            }
        }
        .frame(width: size, height: size)
    }
}

/// 蓝牙符文 ᛒ。本机 SF Symbols 无 `bluetooth` 符号，自绘路线与 HTML 原型
/// 的 Lucide `bluetooth` 路径一致（`m7 7 10 10-5 5V2l5 5L7 17`）。
struct JuiceBluetoothGlyph: View {
    let size: CGFloat

    var body: some View {
        Path { path in
            let s = size / 24
            path.move(to: CGPoint(x: 7 * s, y: 7 * s))
            path.addLine(to: CGPoint(x: 17 * s, y: 17 * s))
            path.addLine(to: CGPoint(x: 12 * s, y: 22 * s))
            path.addLine(to: CGPoint(x: 12 * s, y: 2 * s))
            path.addLine(to: CGPoint(x: 17 * s, y: 7 * s))
            path.addLine(to: CGPoint(x: 7 * s, y: 17 * s))
        }
        .stroke(
            style: StrokeStyle(
                lineWidth: size / 12,
                lineCap: .round,
                lineJoin: .round
            )
        )
        .frame(width: size, height: size)
    }
}

/// 徽章图标统一入口：`bluetooth` 走自绘符文，其余走 SF Symbol。
struct JuiceBadgeIcon: View {
    let icon: String
    let size: CGFloat

    var body: some View {
        if icon == "bluetooth" {
            JuiceBluetoothGlyph(size: size)
        } else {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .symbolRenderingMode(.monochrome)
        }
    }
}

/// A phrase inside a card subtitle that opens a URL when tapped. The linked
/// words use the system primary text color and carry no underline; all other
/// words stay secondary, so the link does not need an accent tint.
struct JuiceCardSubtitleLink {
    let phrase: String
    let englishPhrase: String
    let url: URL

    var localizedPhrase: String {
        JuiceL10n.isEnglish ? englishPhrase : phrase
    }
}

/// Shared linked-subtitle builder for card headers and row subtitles. Only
/// the linked phrase uses the system primary text color; the rest stays
/// secondary, matching the prototype's inline link treatment.
func juiceAttributedSubtitle(
    _ subtitle: String,
    link: JuiceCardSubtitleLink
) -> AttributedString? {
    let localized = JuiceL10n.t(subtitle)
    let phrase = link.localizedPhrase
    guard let range = localized.range(of: phrase) else { return nil }

    var result = AttributedString(String(localized[..<range.lowerBound]))
    result.foregroundColor = .secondary

    var linked = AttributedString(phrase)
    linked.foregroundColor = .primary
    linked.link = link.url
    result.append(linked)

    var tail = AttributedString(String(localized[range.upperBound...]))
    tail.foregroundColor = .secondary
    result.append(tail)
    return result
}

/// One option in the prototype's single-click popup list. `title` is already
/// localized by the caller; the menu shows it with a checkmark on the left.
struct JuiceMenuOption<Value: Hashable>: Identifiable {
    let title: String
    let value: Value
    var id: Value { value }

    /// Build one option per `CaseIterable` case, titled by the given key path
    /// (every picker enum exposes a localized `title`). Replaces the
    /// `allCases.map { JuiceMenuOption(title: $0.title, value: $0) }`
    /// boilerplate repeated at every call site.
    static func options(
        for title: KeyPath<Value, String>
    ) -> [JuiceMenuOption<Value>] where Value: CaseIterable {
        Value.allCases.map { JuiceMenuOption(title: $0[keyPath: title], value: $0) }
    }
}

/// Standard gating for rows that depend on a device capability: disabled plus
/// 50% opacity, matching the prototype's dimmed state. Replaces the repeated
/// `.disabled(!x).opacity(x ? 1 : 0.5)` pair.
private struct JuiceCapabilityGate: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content
            .disabled(!isEnabled)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

extension View {
    func juiceGated(_ isEnabled: Bool) -> some View {
        modifier(JuiceCapabilityGate(isEnabled: isEnabled))
    }
}

/// Prototype v2's popup list: a compact current-value button that opens a
/// checkmarked menu, replacing segmented controls and inline Pickers.
struct JuiceMenuPicker<Value: Hashable>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Default(.appLanguage) private var appLanguage

    let options: [JuiceMenuOption<Value>]
    @Binding var selection: Value

    private var selectedTitle: String {
        options.first { $0.value == selection }?.title ?? ""
    }

    @State private var isPresented = false
    /// Hovered option in the open popover, mirroring native menu highlight.
    @State private var hoveredOption: Value?

    var body: some View {
        // A native SwiftUI Menu draws its own trailing disclosure chevron in
        // addition to any custom label image. Use a plain Button + popover so
        // the control has exactly one indicator: our up/down chevrons right
        // after the value, with system text color throughout.
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 4) {
                Text(selectedTitle)
                    .lineLimit(1)
                    .foregroundStyle(Color.primary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Color.primary.opacity(0.08))
                    )
            }
            .font(.system(size: 12.5))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(JuiceSurfaceTokens.controlFill(scheme: colorScheme))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(JuiceSurfaceTokens.stroke(scheme: colorScheme))
            }
            .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            // Keep the ideal (intrinsic) width so the button hugs the value and
            // the chevrons instead of stretching across the whole row.
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(options) { option in
                    let isHovered = hoveredOption == option.value
                    Button {
                        selection = option.value
                        isPresented = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(isHovered ? Color.white : Color.primary)
                                .opacity(option.value == selection ? 1 : 0)
                                .frame(width: 13, alignment: .center)
                            Text(option.title)
                                .font(.system(size: 12.5))
                                .foregroundStyle(isHovered ? Color.white : Color.primary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(isHovered ? Color.accentColor : Color.clear)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        hoveredOption = hovering ? option.value : nil
                    }
                }
            }
            .padding(4)
            .fixedSize()
        }
    }
}

struct JuiceSectionHeader: View {
    @Default(.appLanguage) private var appLanguage

    let title: String
    let subtitle: String?
    let subtitleLink: JuiceCardSubtitleLink?
    let icon: String
    let colors: [Color]
    let accessory: AnyView?
    /// Prototype v2 puts the header outside the card for Inset / setting-row
    /// cards and drops its badge there. Header-only cards keep the badge.
    let showsBadge: Bool

    init(
        _ title: String,
        subtitle: String? = nil,
        subtitleLink: JuiceCardSubtitleLink? = nil,
        icon: String,
        colors: [Color],
        accessory: AnyView? = nil,
        showsBadge: Bool = true
    ) {
        self.title = title
        self.subtitle = subtitle
        self.subtitleLink = subtitleLink
        self.icon = icon
        self.colors = colors
        self.accessory = accessory
        self.showsBadge = showsBadge
    }

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            if showsBadge {
                JuiceIconBadge(icon: icon, colors: colors, size: 26)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(JuiceL10n.t(title))
                    .font(.system(size: 14, weight: .semibold))
                if let subtitle {
                    if let link = subtitleLink,
                        let attributed = juiceAttributedSubtitle(subtitle, link: link)
                    {
                        Text(attributed)
                            .font(.system(size: 11.5))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(JuiceL10n.t(subtitle))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            Spacer(minLength: 0)

            if let accessory {
                accessory
            }
        }
    }
}

struct JuiceCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme

    let title: String
    let subtitle: String?
    let subtitleLink: JuiceCardSubtitleLink?
    let icon: String
    let colors: [Color]
    let showDivider: Bool
    let headerAccessory: AnyView
    /// Prototype v2: cards with Inset / setting rows put the header above the
    /// card (no badge, no divider); headless cards drop the header entirely.
    let headerOutside: Bool
    let showsHeaderBadge: Bool
    let headless: Bool
    @ViewBuilder let content: Content

    /// Existing call sites: no card-header button and no subtitle link.
    init(
        _ title: String,
        subtitle: String? = nil,
        icon: String,
        colors: [Color],
        showDivider: Bool = true,
        subtitleLink: JuiceCardSubtitleLink? = nil,
        headerOutside: Bool = false,
        showsHeaderBadge: Bool = true,
        headless: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.init(
            title,
            subtitle: subtitle,
            icon: icon,
            colors: colors,
            showDivider: showDivider,
            subtitleLink: subtitleLink,
            headerOutside: headerOutside,
            showsHeaderBadge: showsHeaderBadge,
            headless: headless,
            headerAccessory: { EmptyView() },
            content: content
        )
    }

    /// Card header with a trailing action button (e.g. "添加计划任务").
    init<Accessory: View>(
        _ title: String,
        subtitle: String? = nil,
        icon: String,
        colors: [Color],
        showDivider: Bool = true,
        subtitleLink: JuiceCardSubtitleLink? = nil,
        headerOutside: Bool = false,
        showsHeaderBadge: Bool = true,
        headless: Bool = false,
        @ViewBuilder headerAccessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.subtitleLink = subtitleLink
        self.icon = icon
        self.colors = colors
        self.showDivider = showDivider
        self.headerOutside = headerOutside
        self.showsHeaderBadge = showsHeaderBadge
        self.headless = headless
        self.headerAccessory = AnyView(headerAccessory())
        self.content = content()
    }

    // Prototype `.card` radius (12px). Window shell and dark-mode ring use
    // the same 12pt value so the whole chrome reads as one family.
    private let cardCornerRadius: CGFloat = 12

    private var strokeOverlay: some View {
        RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
            .strokeBorder(
                JuiceSurfaceTokens.stroke(scheme: colorScheme),
                lineWidth: 1
            )
    }

    @ViewBuilder
    private var headerView: some View {
        JuiceSectionHeader(
            title,
            subtitle: subtitle,
            subtitleLink: subtitleLink,
            icon: icon,
            colors: colors,
            accessory: headerAccessory,
            showsBadge: showsHeaderBadge
        )
    }

    @ViewBuilder
    private var cardSurface: some View {
        if headerOutside || headless {
            // v2: the card itself only holds rows, with symmetric 6/16 padding.
            // Prototype rows carry 11pt vertical padding; Swift rows carry 2pt.
            // Add 7pt around the whole content so the first/last row sits
            // ~15pt from the card edge instead of looking flush.
            VStack(alignment: .leading, spacing: 11) {
                content
            }
            .padding(.vertical, 7)
            .padding(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            .background { JuiceMaterialLayer(cornerRadius: cardCornerRadius) }
            .overlay { strokeOverlay }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                headerView

                if showDivider {
                    Rectangle()
                        .fill(.primary.opacity(0.10))
                        .frame(height: 1)
                }

                VStack(alignment: .leading, spacing: 11) {
                    content
                }
            }
            .padding(16)
            .background { JuiceMaterialLayer(cornerRadius: cardCornerRadius) }
            .overlay { strokeOverlay }
        }
    }

    @ViewBuilder
    private var contentBody: some View {
        if headerOutside {
            // Header sits just above the card, aligned to the card's content.
            VStack(alignment: .leading, spacing: 8) {
                headerView
                    .padding(.horizontal, 16)
                cardSurface
            }
        } else {
            cardSurface
        }
    }

    var body: some View {
        contentBody
        // One card = one color pair: every badge, toggle tint, notice,
        // action button and numeric value below inherits `colors` here.
        // Call sites keep their 6.1.3 baseline values for traceability.
        .environment(\.juiceCardColors, colors)
        // Native controls (Picker / Slider / Stepper) inherit the card's
        // first color instead of the page-wide jade tint.
        .tint(colors.first ?? JuiceTheme.jade)
    }
}

struct JuiceSettingsPage<Content: View>: View {
    @ViewBuilder let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The settings detail pane owns the ScrollView; the page header is a
    /// sibling above it and stays pinned. Keep this container free of a nested
    /// ScrollView, otherwise the cards scroll independently of the pane.
    var body: some View {
        LazyVStack(spacing: 16) {
            content
        }
        .padding(20)
        .frame(maxWidth: 740)
        .frame(maxWidth: .infinity)
        .background(Color.clear)
        .tint(JuiceTheme.jade)
    }
}

struct JuiceSettingToggle: View {
    @Default(.appLanguage) private var appLanguage
    @Environment(\.juiceCardColors) private var cardColors

    let title: String
    let subtitle: String?
    let subtitleLink: JuiceCardSubtitleLink?
    let icon: String
    let colors: [Color]
    /// Row badge size. Defaults to 26 (option-row band); the schedule-task
    /// sheet overrides this to 22 for its legacy status-text style badges.
    let badgeSize: CGFloat
    /// Draw the row badge in the legacy status-text style (16% fill / 34%
    /// border / tail glyph) instead of the gradient solid. Used by the
    /// "任务设置" sheet card so its rows read as a subgroup of the header.
    let legacyStyle: Bool
    @Binding var isOn: Bool

    private var effectiveColors: [Color] { cardColors ?? colors }

    init(
        _ title: String,
        subtitle: String? = nil,
        subtitleLink: JuiceCardSubtitleLink? = nil,
        icon: String,
        colors: [Color],
        badgeSize: CGFloat = 26,
        legacyStyle: Bool = false,
        isOn: Binding<Bool>
    ) {
        self.title = title
        self.subtitle = subtitle
        self.subtitleLink = subtitleLink
        self.icon = icon
        self.colors = colors
        self.badgeSize = badgeSize
        self.legacyStyle = legacyStyle
        _isOn = isOn
    }

    var body: some View {
        HStack(spacing: 10) {
            // Right-edge align the 26/22px row badge inside a fixed 26px slot
            // so it shares the card-header badge's right edge (grouped look).
            JuiceIconBadge(
                icon: icon,
                colors: colors,
                size: badgeSize,
                legacyStyle: legacyStyle
            )
            .frame(width: 26, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
                Text(JuiceL10n.t(title))
                    .font(.system(size: 13, weight: .medium))
                if let subtitle {
                    if let link = subtitleLink,
                       let attributed = juiceAttributedSubtitle(subtitle, link: link)
                    {
                        Text(attributed)
                            .font(.system(size: 11))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text(JuiceL10n.t(subtitle))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 12)

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(JuiceCardToggleStyle(color: effectiveColors.first ?? JuiceTheme.jade))
        }
        .padding(.vertical, 2)
    }
}

struct JuiceControlRow<Trailing: View>: View {
    @Default(.appLanguage) private var appLanguage

    let title: String
    let subtitle: String?
    let icon: String
    let colors: [Color]
    /// Row badge size. Defaults to 26 (option-row band); the schedule-task
    /// sheet overrides this to 22 for its legacy status-text style badges.
    let badgeSize: CGFloat
    /// Draw the row badge in the legacy status-text style (16% fill / 34%
    /// border / tail glyph) instead of the gradient solid. Used by the
    /// "任务设置" sheet card so its rows read as a subgroup of the header.
    let legacyStyle: Bool
    @ViewBuilder let trailing: Trailing

    init(
        _ title: String,
        subtitle: String? = nil,
        icon: String,
        colors: [Color],
        badgeSize: CGFloat = 26,
        legacyStyle: Bool = false,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.colors = colors
        self.badgeSize = badgeSize
        self.legacyStyle = legacyStyle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 10) {
            // Right-edge align the 26/22px row badge inside a fixed 26px slot
            // so it shares the card-header badge's right edge (grouped look).
            JuiceIconBadge(
                icon: icon,
                colors: colors,
                size: badgeSize,
                legacyStyle: legacyStyle
            )
            .frame(width: 26, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
                Text(JuiceL10n.t(title))
                    .font(.system(size: 13, weight: .medium))
                if let subtitle {
                    Text(JuiceL10n.t(subtitle))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 12)
            trailing
        }
        .padding(.vertical, 2)
    }
}

/// Card-aware switch: on-state track = solid card first color (constant),
/// off-state track = same color at 16% translucency (follows theme). Never
/// falls back to the system gray/blue switch look. Thumb is a white circle.
struct JuiceCardToggleStyle: ToggleStyle {
    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(color.opacity(configuration.isOn ? 1.0 : 0.16))
            .frame(width: 40, height: 24)
            .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                Circle()
                    .fill(Color.white)
                    .frame(width: 20, height: 20)
                    .padding(2)
                    .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
            }
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(color.opacity(configuration.isOn ? 0.0 : 0.30), lineWidth: 1)
            )
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isOn)
            .onTapGesture { configuration.isOn.toggle() }
    }
}

struct JuiceRowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.09))
            .frame(height: 1)
    }
}

struct JuiceNotice: View {
    @Default(.appLanguage) private var appLanguage
    @Environment(\.juiceCardColors) private var cardColors

    let text: String
    var icon = "exclamationmark.triangle.fill"
    var colors = [JuiceTheme.amber, JuiceTheme.gold]

    private var effectiveColors: [Color] { cardColors ?? colors }

    var body: some View {
        // Badge and text are vertically centered; a wrapped text block grows
        // the container equally up and down while the badge stays centered.
        HStack(alignment: .center, spacing: 9) {
            JuiceIconBadge(icon: icon, colors: colors, size: 22, legacyStyle: true)
            Text(JuiceL10n.t(text))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill((effectiveColors.first ?? JuiceTheme.amber).opacity(0.075))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder((effectiveColors.first ?? JuiceTheme.amber).opacity(0.20))
        )
    }
}

struct JuiceActionButtonStyle: ButtonStyle {
    let colors: [Color]

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background {
                JuiceActionButtonSurface(
                    pressed: configuration.isPressed,
                    fallback: colors
                )
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

/// Reads the card color pair from the environment so action buttons follow
/// the card rather than the color passed at the call site. The translucent
/// fill (20% / 34% stroke) is composited on the card surface, so it still
/// follows light/dark appearance.
private struct JuiceActionButtonSurface: View {
    @Environment(\.juiceCardColors) private var cardColors

    let pressed: Bool
    let fallback: [Color]

    private var tint: Color {
        (cardColors ?? fallback).first ?? JuiceTheme.ocean
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return shape
            .fill(tint.opacity(pressed ? 0.13 : 0.20))
            .overlay {
                shape.strokeBorder(tint.opacity(0.34), lineWidth: 1)
            }
    }
}

struct JuiceInsetPanel<Content: View>: View {
    @ViewBuilder let content: Content
    /// Prototype `.inset` uses `margin: 6px 0 10px`. Keep it opt-in so the
    /// update sheet (which is not an inset row) can stay flush.
    var marginTop: CGFloat = 0
    var marginBottom: CGFloat = 0

    init(
        marginTop: CGFloat = 0,
        marginBottom: CGFloat = 0,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.marginTop = marginTop
        self.marginBottom = marginBottom
    }

    var body: some View {
        content
            .padding(11)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
            .overlay {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(.primary.opacity(0.09), lineWidth: 1)
            }
            // Transparent spacing outside the panel, matching the prototype's
            // inset margin rather than shrinking the card's 6pt top padding.
            .padding(.top, marginTop)
            .padding(.bottom, marginBottom)
    }
}

/// Shared "helper install/repair failed" alert used by both the Charging and
/// Permissions settings pages, so the wording and dismiss behavior stay in
/// one place.
private struct JuiceInstallErrorAlert: ViewModifier {
    @Binding var error: String?

    func body(content: Content) -> some View {
        content.alert(
            JuiceL10n.t("无法启用充电控制服务", "Cannot Enable Charging Control Service"),
            isPresented: Binding(
                get: { error != nil },
                set: { if !$0 { error = nil } }
            )
        ) {
            Button(JuiceL10n.t("好", "OK")) { error = nil }
        } message: {
            if let error {
                Text(error)
            }
        }
    }
}

extension View {
    func juiceInstallErrorAlert(_ error: Binding<String?>) -> some View {
        modifier(JuiceInstallErrorAlert(error: error))
    }
}

extension ScheduleActionKind {
    /// Icon badge and color pair for UI rows, kept with the other shared
    /// theme components (the model file stays SwiftUI-free).
    var icon: String {
        switch self {
        case .setChargeLimit: "battery.75percent"
        case .startCalibration: "arrow.triangle.2.circlepath.circle.fill"
        case .topUp: "bolt.circle.fill"
        case .pauseCharging: "pause.circle.fill"
        case .dischargeTo: "arrow.down.circle.fill"
        case .resumeCharging: "play.circle.fill"
        }
    }

    var colors: [Color] {
        switch self {
        case .setChargeLimit: JuiceTheme.chargingColors
        case .startCalibration: JuiceTheme.dashboardColors
        case .topUp: JuiceTheme.automationColors
        case .pauseCharging: [JuiceTheme.coral, JuiceTheme.amber]
        case .dischargeTo: JuiceTheme.generalColors
        case .resumeCharging: JuiceTheme.generalColors
        }
    }
}
