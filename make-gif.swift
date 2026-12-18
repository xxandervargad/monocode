// Renders a before/after GIF for a pull request from a scene file.
// Usage: swift make-gif.swift scenes/<name>.json <name>.gif
import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Pane: Decodable {
    let lines: [String]
    /// [row, column] of the caret, or null when the pane draws no caret.
    let caret: [Int]?
    /// The row whose caret is held at the right edge of the text area, after spaces that hang past it.
    let caretHeldAtEdgeOfRow: Int?
    /// [row, column, length] of each stretch the app draws in its monospace font.
    let monospace: [[Int]]?
    /// [row, startColumn, endColumn] of the selected text, or null when nothing is selected.
    let selected: [Int]?
    let menu: Menu?
    /// [row, column, length] of each stretch the app draws in its dimmed label colour.
    let dim: [[Int]]?
    let chips: [Chip]?
}
/// A rounded tinted box the app draws behind a stretch, led by an SF Symbol in its leading spaces.
struct Chip: Decodable {
    /// [row, column, length]
    let at: [Int]
    let symbol: String
}
struct Menu: Decodable {
    /// [row, column] of the menu's top left corner.
    let at: [Int]
    let items: [String]
}
struct Frame: Decodable {
    let seconds: Double
    let before: Pane
    let after: Pane
    let key: String?
    let caption: String?
}
struct Scene: Decodable {
    /// The text area is exactly as wide as this string. Omit for the full-width pane.
    let textAreaFits: String?
    let rows: Int
    let frames: [Frame]
}

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}
let BACKGROUND = color(0x0f0f12), PANE = color(0x1c1c20), LABEL = color(0x9a9aa3), TEXT = color(0xebebeb)
let DIM = color(0x85858b), CHIP = color(0x2b2b30)
let KEY_FILL = color(0x2c2c34), KEY_BORDER = color(0x55555d), SELECTION = color(0x2f4a7a)
let MENU_PADDING: CGFloat = 6, MENU_ITEM_INSET: CGFloat = 18
let WIDTH: CGFloat = 1392, MARGIN: CGFloat = 24, PANE_TOP: CGFloat = 56, PANE_SLOT: CGFloat = 684
let FULL_TEXT_AREA: CGFloat = 604, PADDING: CGFloat = 28, LINE_HEIGHT: CGFloat = 44, CARET_WIDTH: CGFloat = 3
let BELOW_PANE: CGFloat = 92, CAPTION_CENTER_BELOW_PANE: CGFloat = 48
let textFont = NSFont.systemFont(ofSize: 28), labelFont = NSFont.systemFont(ofSize: 24)
let captionFont = NSFont.systemFont(ofSize: 26), keyFont = NSFont.systemFont(ofSize: 34)
let monospaceFont = NSFont(name: "Menlo", size: 26)!

func width(_ text: String, _ font: NSFont) -> CGFloat {
    CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font])), nil, nil, nil)
}
func draw(_ text: String, _ font: NSFont, _ fill: NSColor, x: CGFloat, centerY: CGFloat) {
    let size = (text as NSString).size(withAttributes: [.font: font])
    (text as NSString).draw(at: NSPoint(x: x, y: centerY - size.height / 2), withAttributes: [.font: font, .foregroundColor: fill])
}

let arguments = CommandLine.arguments
let scene = try JSONDecoder().decode(Scene.self, from: Data(contentsOf: URL(fileURLWithPath: arguments[1])))
let textArea = scene.textAreaFits.map { width($0, textFont) } ?? FULL_TEXT_AREA
let paneHeight = PADDING + CGFloat(scene.rows) * LINE_HEIGHT + PADDING + 16
let height = PANE_TOP + paneHeight + BELOW_PANE

func render(_ frame: Frame) -> CGImage {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(WIDTH), pixelsHigh: Int(height), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context.cgContext, flipped: true)
    context.cgContext.translateBy(x: 0, y: height)
    context.cgContext.scaleBy(x: 1, y: -1)
    BACKGROUND.setFill()
    NSRect(x: 0, y: 0, width: WIDTH, height: height).fill()
    for (slot, (label, pane)) in [("before", frame.before), ("after", frame.after)].enumerated() {
        let left = MARGIN + CGFloat(slot) * PANE_SLOT
        draw(label, labelFont, LABEL, x: left, centerY: 29)
        PANE.setFill()
        NSRect(x: left, y: PANE_TOP, width: PADDING + textArea + PADDING, height: paneHeight).fill()
        let textLeft = left + PADDING, firstLineTop = PANE_TOP + PADDING
        if let selected = pane.selected {
            let line = pane.lines[selected[0]]
            let start = width(String(line.prefix(selected[1])), textFont), end = width(String(line.prefix(selected[2])), textFont)
            SELECTION.setFill()
            NSRect(x: textLeft + start, y: firstLineTop + CGFloat(selected[0]) * LINE_HEIGHT, width: end - start, height: LINE_HEIGHT).fill()
        }
        for chip in pane.chips ?? [] {
            let line = pane.lines[chip.at[0]]
            let start = width(String(line.prefix(chip.at[1])), textFont)
            let end = width(String(line.prefix(chip.at[1] + chip.at[2])), monospaceFont) - width(String(line.prefix(chip.at[1])), monospaceFont) + start
            let top = firstLineTop + CGFloat(chip.at[0]) * LINE_HEIGHT
            CHIP.setFill()
            NSBezierPath(roundedRect: NSRect(x: textLeft + start, y: top + 4, width: end - start + 8, height: LINE_HEIGHT - 8), xRadius: 8, yRadius: 8).fill()
            let symbol = NSImage(systemSymbolName: chip.symbol, accessibilityDescription: nil)!
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 22, weight: .regular).applying(.init(paletteColors: [DIM])))!
            let side: CGFloat = 24
            symbol.draw(in: NSRect(x: textLeft + start + 4, y: top + (LINE_HEIGHT - side) / 2, width: side, height: side))
        }
        for (row, line) in pane.lines.enumerated() {
            let styled = NSMutableAttributedString(string: line, attributes: [.font: textFont, .foregroundColor: TEXT])
            for stretch in pane.monospace ?? [] where stretch[0] == row {
                styled.addAttribute(.font, value: monospaceFont, range: NSRange(location: stretch[1], length: stretch[2]))
            }
            for stretch in pane.dim ?? [] where stretch[0] == row {
                styled.addAttribute(.foregroundColor, value: DIM, range: NSRange(location: stretch[1], length: stretch[2]))
            }
            styled.draw(at: NSPoint(x: textLeft, y: firstLineTop + (CGFloat(row) + 0.5) * LINE_HEIGHT - styled.size().height / 2))
        }
        if let caret = pane.caret {
            let x = width(String(pane.lines[caret[0]].prefix(caret[1])), textFont)
            // The app clips the caret to the text area, so a caret at its right edge is not drawn.
            let visible = NSRect(x: textLeft + x, y: firstLineTop + CGFloat(caret[0]) * LINE_HEIGHT, width: CARET_WIDTH, height: LINE_HEIGHT)
                .intersection(NSRect(x: textLeft, y: firstLineTop, width: textArea, height: paneHeight))
            TEXT.setFill()
            visible.fill()
        }
        if let row = pane.caretHeldAtEdgeOfRow {
            TEXT.setFill()
            NSRect(x: textLeft + textArea - CARET_WIDTH, y: firstLineTop + CGFloat(row) * LINE_HEIGHT, width: CARET_WIDTH, height: LINE_HEIGHT).fill()
        }
        if let menu = pane.menu {
            let menuLeft = textLeft + width(String(pane.lines[menu.at[0]].prefix(menu.at[1])), textFont)
            let menuTop = firstLineTop + CGFloat(menu.at[0]) * LINE_HEIGHT
            let menuWidth = MENU_PADDING * 2 + MENU_ITEM_INSET * 2 + (menu.items.map { width($0, labelFont) }.max() ?? 0)
            let panel = NSBezierPath(roundedRect: NSRect(x: menuLeft, y: menuTop, width: menuWidth, height: MENU_PADDING * 2 + CGFloat(menu.items.count) * LINE_HEIGHT), xRadius: 12, yRadius: 12)
            KEY_FILL.setFill()
            panel.fill()
            KEY_BORDER.setStroke()
            panel.lineWidth = 2
            panel.stroke()
            for (index, item) in menu.items.enumerated() {
                draw(item, labelFont, TEXT, x: menuLeft + MENU_PADDING + MENU_ITEM_INSET, centerY: menuTop + MENU_PADDING + (CGFloat(index) + 0.5) * LINE_HEIGHT)
            }
        }
    }
    let centerY = PANE_TOP + paneHeight + CAPTION_CENTER_BELOW_PANE
    if let key = frame.key {
        let keyWidth = max(70, width(key, keyFont) + 44)
        let cap = NSBezierPath(roundedRect: NSRect(x: (WIDTH - keyWidth) / 2, y: centerY - 31, width: keyWidth, height: 62), xRadius: 10, yRadius: 10)
        KEY_FILL.setFill()
        cap.fill()
        KEY_BORDER.setStroke()
        cap.lineWidth = 2
        cap.stroke()
        draw(key, keyFont, .white, x: (WIDTH - width(key, keyFont)) / 2, centerY: centerY)
    }
    if let caption = frame.caption {
        draw(caption, captionFont, .white, x: (WIDTH - width(caption, captionFont)) / 2, centerY: centerY)
    }
    return bitmap.cgImage!
}

let gif = CGImageDestinationCreateWithURL(URL(fileURLWithPath: arguments[2]) as CFURL, UTType.gif.identifier as CFString, scene.frames.count, nil)!
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for frame in scene.frames {
    CGImageDestinationAddImage(gif, render(frame), [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: frame.seconds, kCGImagePropertyGIFDelayTime: frame.seconds]] as CFDictionary)
}
guard CGImageDestinationFinalize(gif) else { fatalError("could not write \(arguments[2])") }
