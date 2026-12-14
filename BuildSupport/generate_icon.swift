import AppKit

let size = NSSize(width: 1024, height: 1024)
let image = NSImage(size: size)

image.lockFocus()

let backgroundRect = NSRect(origin: .zero, size: size).insetBy(dx: 64, dy: 64)
let background = NSBezierPath(
    roundedRect: backgroundRect,
    xRadius: 180,
    yRadius: 180
)

NSGraphicsContext.current?.saveGraphicsState()
let outerShadow = NSShadow()
outerShadow.shadowColor = NSColor.black.withAlphaComponent(0.48)
outerShadow.shadowBlurRadius = 42
outerShadow.shadowOffset = NSSize(width: 0, height: -22)
outerShadow.set()
NSColor.black.setFill()
background.fill()
NSGraphicsContext.current?.restoreGraphicsState()

// Palette reverse-engineered from the shipped BuildSupport/Juice.icns (2026-11-28
// SVG-pipeline redesign). All colors below are sampled from that raster.
NSGradient(colors: [
    NSColor(calibratedRed: 0.082, green: 0.090, blue: 0.150, alpha: 1),
    NSColor(calibratedRed: 0.048, green: 0.051, blue: 0.088, alpha: 1),
    NSColor(calibratedRed: 0.034, green: 0.037, blue: 0.062, alpha: 1),
])?.draw(in: background, angle: -74)

// Juice icon: no teal glow layer; the straw carries the warm amber.

// No outer ring stroke: the tile edge is the raw gradient boundary.

// No inner hairline stroke either: the tile is a clean gradient boundary.

// Battery group (shell + terminal + face + straw) scaled about the tile center.
// Usage: generate_icon <output.png> [size] [batteryScale]
//   size defaults to 1024 (icns source); badge uses e.g. `generate_icon SettingsBadge.png 204 0.86`.
//   batteryScale is relative to the rebased 100% baseline (former 90% geometry is baked in).
// Juice design: 85% green cell, ^ ^ eyes + round mouth in the tile colour, amber drinking straw.
let batteryScale: CGFloat = CGFloat(Double(CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "") ?? 1.0)
let groupCenter = NSPoint(x: 512, y: 512)
NSGraphicsContext.current?.saveGraphicsState()
let gctx = NSGraphicsContext.current!.cgContext
gctx.translateBy(x: groupCenter.x, y: groupCenter.y)
gctx.scaleBy(x: batteryScale, y: batteryScale)
gctx.translateBy(x: -groupCenter.x, y: -groupCenter.y)

let batteryOuterRect = NSRect(x: 202.4, y: 314.0, width: 585.0, height: 387.0)
// Juice tweak: outer corner 120 -> 108 while cavity stays R80, so the frame
// reads thicker at the corners.
let batteryOuter = NSBezierPath(roundedRect: batteryOuterRect, xRadius: 108, yRadius: 108)
NSGraphicsContext.current?.saveGraphicsState()
let batteryShadow = NSShadow()
batteryShadow.shadowColor = NSColor.black.withAlphaComponent(0.58)
batteryShadow.shadowBlurRadius = 25.2
batteryShadow.shadowOffset = NSSize(width: 0, height: -13.5)
batteryShadow.set()
NSColor.black.setFill()
batteryOuter.fill()
NSGraphicsContext.current?.restoreGraphicsState()
NSGradient(colors: [
    NSColor(calibratedWhite: 0.99, alpha: 1),
    NSColor(calibratedRed: 0.775, green: 0.798, blue: 0.822, alpha: 1),
    NSColor(calibratedRed: 0.615, green: 0.652, blue: 0.684, alpha: 1),
    NSColor(calibratedRed: 0.575, green: 0.610, blue: 0.630, alpha: 1),
    NSColor(calibratedRed: 0.949, green: 0.957, blue: 0.969, alpha: 1),
])?.draw(in: batteryOuter, angle: -90)
// Juice tweak: frame thickness 5.8 -> 4.5 visible units = 37.8 -> 29.25pt.
// f = 29.25/37.8 = 0.7738; cavity + terminal scale by f, terminal keeps its
// attachment to the frame's right edge and its centre offset above frame centre.
let frameF: CGFloat = 29.25 / 37.8
let frameInset: CGFloat = 29.25
let cavity = batteryOuterRect.insetBy(dx: frameInset, dy: frameInset)
// Corner radii stay at their original values — thinning the frame must not
// shrink the R corners (that would make them look sharper).
let batteryCavity = NSBezierPath(roundedRect: cavity, xRadius: 80, yRadius: 80)
NSGradient(colors: [
    NSColor(calibratedRed: 0.075, green: 0.10, blue: 0.14, alpha: 1),
    NSColor(calibratedRed: 0.11, green: 0.14, blue: 0.20, alpha: 1),
])?.draw(in: batteryCavity, angle: 90)
// Terminal keeps its left edge attached to the frame; only its width thins by
// frameF (height unchanged). Corner radius stays at 28 so the R corner holds.
let terminalX: CGFloat = 786.5
let terminalW: CGFloat = 63.0 * frameF
let batteryTerminal = NSBezierPath(roundedRect: NSRect(x: terminalX, y: 439.1, width: terminalW, height: 156.6), xRadius: 28, yRadius: 28)
NSGradient(colors: [
    NSColor(calibratedWhite: 0.96, alpha: 1),
    NSColor(calibratedRed: 0.70, green: 0.73, blue: 0.75, alpha: 1),
    NSColor(calibratedRed: 0.545, green: 0.575, blue: 0.595, alpha: 1),
    NSColor(calibratedRed: 0.745, green: 0.775, blue: 0.795, alpha: 1),
    NSColor(calibratedRed: 0.79, green: 0.815, blue: 0.825, alpha: 1),
], atLocations: [0.0, 0.3, 0.48, 0.85, 1.0], colorSpace: NSColorSpace.genericRGB)?.draw(in: batteryTerminal, angle: -90)
func addInnerRim(_ path: NSBezierPath, limitTo: NSRect? = nil) {
    NSGraphicsContext.current?.saveGraphicsState()
    path.addClip()
    if let r = limitTo { NSGraphicsContext.current?.cgContext.clip(to: r) }
    path.lineWidth = 9
    NSColor.white.withAlphaComponent(0.55).setStroke()
    path.stroke()
    NSGraphicsContext.current?.restoreGraphicsState()
}
addInnerRim(batteryOuter, limitTo: NSRect(x: 141.2, y: 609.2, width: 720.0, height: 144.0))
addInnerRim(batteryOuter, limitTo: NSRect(x: 141.2, y: 267.2, width: 720.0, height: 139.5))
addInnerRim(batteryTerminal, limitTo: NSRect(x: terminalX + 9.9 * frameF, y: 393.2, width: 126.0 * frameF, height: 234.0))

// --- 85% charge: same 3-stop gradient as the reference bolt icon ---
let padX: CGFloat = 16.8, padY: CGFloat = 14.4
let innerLeft = cavity.minX + padX
let innerBottom = cavity.minY + padY
let innerW = cavity.width - padX * 2
let innerH = cavity.height - padY * 2
let fillRect = NSRect(x: innerLeft, y: innerBottom, width: innerW * 0.85, height: innerH)
// Juice tweak: cell R corner 58 -> 66 (a touch fuller).
let fill = NSBezierPath(roundedRect: fillRect, xRadius: 66, yRadius: 66)
NSGradient(colors: [
    NSColor(calibratedRed: 0.375, green: 0.888, blue: 0.618, alpha: 1),
    NSColor(calibratedRed: 0.248, green: 0.808, blue: 0.508, alpha: 1),
    NSColor(calibratedRed: 0.148, green: 0.698, blue: 0.402, alpha: 1),
])?.draw(in: fill, angle: -90)
// Top highlight, same insets as generate_icon.swift relative to its fillRect.
let fillHighlight = NSBezierPath(roundedRect: NSRect(
    x: fillRect.minX + 18, y: fillRect.maxY - 84.6,
    width: fillRect.width - 36, height: 63), xRadius: 34, yRadius: 34)
NSGradient(colors: [
    NSColor.white.withAlphaComponent(0.15),
    NSColor.white.withAlphaComponent(0),
])?.draw(in: fillHighlight, angle: -90)
let fillEdge = NSBezierPath(roundedRect: fillRect.insetBy(dx: 2, dy: 2), xRadius: 64, yRadius: 64)
fillEdge.lineWidth = 4
NSColor.white.withAlphaComponent(0.34).setStroke()
fillEdge.stroke()

// --- Geometry mapped from BatteryGlyph.swift, one uniform scale ---
let k: CGFloat = 17.0 / 18.0
let gBodyW: CGFloat = 26 * k          // 24.5556
let gBodyH: CGFloat = 13 * k          // 12.2778
let gCanvasH: CGFloat = 22            // drinking canvas height
let gcx: CGFloat = gBodyW / 2         // 12.2778
let gcy: CGFloat = gCanvasH / 2       // 11
let scale = cavity.height / gBodyH   // 25.3656
let cx = cavity.midX                 // 494.9  == X(gcx)
let cy = cavity.midY                 // 507.5  == Y(gcy)
func X(_ gx: CGFloat) -> CGFloat { cx + (gx - gcx) * scale }
func Y(_ gy: CGFloat) -> CGFloat { cy + (gy - gcy) * scale }

// Face (BatteryGlyph.swift:405-409, 494-505)
let gEye: CGFloat = gBodyH * 0.153
let gEyeW: CGFloat = gBodyH * 0.141
let gEyeY: CGFloat = gcy + gBodyH * 0.112 - gEye / 2
// Juice tweak: pull both eyes toward the mouth's symmetry line. 1.0 = original.
let eyeGapScale: CGFloat = 0.90   // 10% closer together
let gEyeOffset: CGFloat = gBodyW * 0.191 * eyeGapScale
let gMouthY: CGFloat = gcy - gBodyH * 0.12
let gMouthLW: CGFloat = max(0.9, gBodyH * 0.08)
let sip: CGFloat = 0.45               // mid-drink
let sipRise: CGFloat = 1.2 / 7.9, sipHold: CGFloat = 5.0 / 7.9
let gu = (sip - sipRise) / sipHold
let gulp: CGFloat = (sip >= sipRise && sip < sipRise + sipHold)
    ? 0.5 - 0.5 * cos(2 * .pi * gu * 4) : 0
let gMouthR: CGFloat = gBodyH * (0.085 + 0.035 * gulp)
// Juice tweak: mouth sits on the eye symmetry line (gcx = midpoint of the two
// ^ ^ eyes). Its vertical position is unchanged, and the straw keeps the same
// relative offset to the mouth, so both move together. 0 = on symmetry line.
let mouthShift: CGFloat = 0
// Vertical nudge about the eye/mouth midpoint (App-icon 1024 design px):
// eyes up, mouth down; midpoint stays put. Straw follows the mouth.
// "1px" redefined as a screen-visible 6.5 design px (thumbnail renders at
// ~0.15 screen px per design px). Cumulative user units = 3 -> 3*6.5 = 19.5.
let nudgeUnit: CGFloat = 6.5
let eyeNudge: CGFloat = 3 * nudgeUnit   // 19.5
let mouthNudge: CGFloat = -3 * nudgeUnit // -19.5
func YM(_ gy: CGFloat) -> CGFloat { Y(gy) + mouthNudge }

// Juice tweak: face in the icon's background colour (mid-stop of the tile
// gradient, #0c0d16) — strong contrast on the green cell, matches the backdrop.
let ink = NSColor(calibratedRed: 0.048, green: 0.051, blue: 0.088, alpha: 1)
ink.setStroke(); ink.setFill()
// ^ ^ eyes: apex at eye*1.0, ends at eye*0.2, line width mouthLW
let eyeHalf = gEye * 0.8 * scale
let eyeRise = gEye * 0.8 * scale
let lwEye = gMouthLW * scale
for gex in [gcx - gEyeOffset, gcx + gEyeOffset] {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: X(gex - gEye * 0.8), y: Y(gEyeY + gEye * 0.2) + eyeNudge))
    p.line(to: NSPoint(x: X(gex), y: Y(gEyeY + gEye * 1.0) + eyeNudge))
    p.line(to: NSPoint(x: X(gex + gEye * 0.8), y: Y(gEyeY + gEye * 0.2) + eyeNudge))
    p.lineWidth = lwEye; p.lineCapStyle = .round; p.lineJoinStyle = .round
    p.stroke()
}
// pursed mouth: centred on gcx + mouthShift
let mouthX = X(gcx + mouthShift), mouthY = YM(gMouthY), mouthR = gMouthR * scale
NSBezierPath(ovalIn: NSRect(x: mouthX - mouthR, y: mouthY - mouthR,
                            width: mouthR * 2, height: mouthR * 2)).fill()

// --- Straw, exact BatteryGlyph.drawStraw geometry (lines 797-836) ---
guard let ctx = NSGraphicsContext.current?.cgContext else { exit(1) }
let gw: CGFloat = 2.6, rim: CGFloat = 0.42, coreCut: CGFloat = 0.45
// Juice tweak: trim the part of the straw hanging below the frame. Lift the
// foot up by strawFootTrim (now 26px = 13 again; tip/bend/mouth unchanged).
let strawFootTrim: CGFloat = 26
let strawFootY = YM(0) + strawFootTrim
let tip = CGPoint(x: X(gcx + mouthShift + gBodyH * 0.06), y: YM(gMouthY + gBodyH * 0.01))
let foot = CGPoint(x: X(gcx + mouthShift + gBodyH * 0.06 + gBodyH * 0.27), y: strawFootY)
let bend = CGPoint(x: foot.x, y: YM(gMouthY + gBodyH * 0.09))
let straw = CGMutablePath()
straw.move(to: foot); straw.addLine(to: bend); straw.addLine(to: tip)
// Juice tweak: straw thinner by 16 canvas px (was 10, before that 8 / 6 / 5 / 4 / 3.25).
// Subtract the same delta from all three widths so wall thickness is unchanged.
let strawThinPx: CGFloat = 16
let outerW = gw * scale - strawThinPx
let innerWStraw = (gw - rim * 2) * scale - strawThinPx
let coreW = (gw - rim * 2 - coreCut) * scale - strawThinPx
let outer = straw.copy(strokingWithWidth: outerW, lineCap: .butt, lineJoin: .round, miterLimit: 4)
let inner = straw.copy(strokingWithWidth: innerWStraw, lineCap: .butt, lineJoin: .round, miterLimit: 4)
let core = straw.copy(strokingWithWidth: coreW, lineCap: .butt, lineJoin: .round, miterLimit: 4)
ctx.saveGState()
// Straw keeps its layered colours (dark amber rim / systemYellow body /
// cream core / amber liquid) so it reads as a straw and the liquid level shows.
ctx.addPath(outer); ctx.setFillColor(NSColor(srgbRed:0.65,green:0.42,blue:0,alpha:1).cgColor); ctx.fillPath()
ctx.addPath(inner); ctx.setFillColor(NSColor(srgbRed:1,green:0.8,blue:0,alpha:1).cgColor); ctx.fillPath()
ctx.addPath(core); ctx.setFillColor(NSColor(srgbRed:1,green:0.94,blue:0.7,alpha:1).cgColor); ctx.fillPath()
// strawFill(0.45) = 1 -> charge fills the whole straw, mid-drink
let up = bend.y - foot.y, over = hypot(tip.x - bend.x, tip.y - bend.y)
let column = CGMutablePath()
column.move(to: foot)
column.addLine(to: bend)
column.addLine(to: tip)
ctx.addPath(core); ctx.clip()
ctx.addPath(column.copy(strokingWithWidth: outerW, lineCap: .butt, lineJoin: .round, miterLimit: 4))
ctx.setFillColor(NSColor(calibratedRed: 1, green: 0.65, blue: 0.08, alpha: 1).cgColor)
ctx.fillPath()
ctx.restoreGState()
// three ridges on the stem just below the bend
ctx.saveGState(); ctx.addPath(outer); ctx.clip()
ctx.clip(to: CGRect(x: bend.x - outerW/2, y: strawFootY, width: outerW, height: bend.y - strawFootY))
// Ridges in the dark amber rim colour.
ctx.setStrokeColor(NSColor(srgbRed:0.65,green:0.42,blue:0,alpha:1).cgColor)
ctx.setLineWidth(0.35 * scale)
for i in 0..<3 {
    let gy = (gMouthY + gBodyH * 0.09) - gw / 2 - 0.4 - CGFloat(i) * 0.7
    let y = YM(gy)
    ctx.move(to: CGPoint(x: bend.x - outerW, y: y))
    ctx.addLine(to: CGPoint(x: bend.x + outerW, y: y))
}
ctx.strokePath(); ctx.restoreGState()

NSGraphicsContext.current?.restoreGraphicsState()

image.unlockFocus()

// Apple macOS app icon template: 1024×1024 canvas with the artwork centered in
// an 824×824 box (100pt safe margin on each side). The drawing above uses a
// 1024pt design space whose rounded background is inset by 64pt, so remap that
// 896pt artwork box onto the 824pt template box instead of stretching to fill.
// NOTE: lockFocus() renders at the display backing scale (2x on Retina), so this
// script emits a 2048px supersampled PNG. The iconset is downsampled from it to
// the exact 1024/512/256/128/64/32/16 pixel sizes.
let outputSize = CommandLine.arguments.count > 2 ? CGFloat(Double(CommandLine.arguments[2]) ?? 1024) : 1024
let templateCanvas: CGFloat = 1024
let templateInset: CGFloat = 100
let artworkInset: CGFloat = 64
let artworkScale = (templateCanvas - templateInset * 2) / (templateCanvas - artworkInset * 2)
let drawScale = outputSize / templateCanvas
let drawSize = templateCanvas * artworkScale * drawScale
let drawOrigin = (templateInset - artworkInset * artworkScale) * drawScale

let finalImage = NSImage(size: NSSize(width: outputSize, height: outputSize))
finalImage.lockFocus()
image.draw(
    in: NSRect(x: drawOrigin, y: drawOrigin, width: drawSize, height: drawSize),
    from: NSRect(origin: .zero, size: size),
    operation: .copy,
    fraction: 1
)
finalImage.unlockFocus()

// Downsample to an exact outputSize-pixel bitmap (lockFocus renders at the
// display backing scale, so the intermediate bitmap is 2x on Retina).
guard CommandLine.arguments.count > 1 else { exit(1) }
let outRep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(outputSize),
    pixelsHigh: Int(outputSize),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: outRep)
finalImage.draw(
    in: NSRect(origin: .zero, size: NSSize(width: outputSize, height: outputSize)),
    from: NSRect(origin: .zero, size: NSSize(width: outputSize, height: outputSize)),
    operation: .copy,
    fraction: 1
)
NSGraphicsContext.restoreGraphicsState()

guard let data = outRep.representation(using: .png, properties: [:]) else { exit(1) }
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))