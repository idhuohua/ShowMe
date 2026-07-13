import Cocoa
import Foundation

enum ShowMeError: Error, CustomStringConvertible {
    case missingValue(String)
    case invalidValue(String)
    case invalidArguments(String)

    var description: String {
        switch self {
        case .missingValue(let option):
            return "Missing value for \(option)."
        case .invalidValue(let message):
            return message
        case .invalidArguments(let message):
            return message
        }
    }
}

enum CoordinateOrigin: String {
    case topLeft = "top-left"
    case bottomLeft = "bottom-left"
}

enum BeaconStyle: String {
    case spotlight
    case ring
    case outline
}

struct Options {
    var x: String?
    var y: String?
    var rect: String?
    var message: String?
    var duration: TimeInterval = 2.6
    var radius: CGFloat = 46
    var origin: CoordinateOrigin = .topLeft
    var style: BeaconStyle = .spotlight
    var screen: String = "main"
    var cursor = false
    var demo = false
    var dryRun = false
    var help = false
    var version = false
}

struct Target {
    let point: CGPoint
    let rect: CGRect?
    let radius: CGFloat
}

struct DisplayInfo {
    let frame: CGRect
    let index: Int
    let source: String
}

struct OverlayConfig {
    let display: DisplayInfo
    let target: Target
    let message: String
    let duration: TimeInterval
    let style: BeaconStyle
    let isCursor: Bool
}

func usage() -> String {
    """
    ShowMe draws a short-lived visual beacon on your screen.

    Usage:
      showme --x 820 --y 440 --message "Click Share"
      showme --rect 760,420,128,44 --message "This button"
      showme --cursor --message "Your pointer is here"
      showme --demo

    Options:
      --x <value>          Target x from the selected screen's left edge. Supports 820 or 62%.
      --y <value>          Target y. Defaults to top-left screenshot coordinates.
      --rect <x,y,w,h>     Highlight a rectangle. Values support percentages.
      --message <text>     Label shown next to the beacon. Aliases: --text, --label.
      --duration <sec>     Seconds before the overlay exits. Default: 2.6.
      --radius <points>    Circle radius around point targets. Default: 46.
      --style <name>       spotlight, ring, or outline. Default: spotlight.
      --origin <name>      top-left or bottom-left. Default: top-left.
      --screen <value>     main or a zero-based screen index. Default: main.
      --cursor             Highlight the current cursor location.
      --json <json>        Read x/y/rect/message/duration/style/origin from JSON.
      --dry-run            Resolve arguments and print the target without drawing.
      --help               Show this help.

    Agent contract:
      Use top-left coordinates from a screenshot unless you intentionally pass
      --origin bottom-left. Prefer --rect for buttons, fields, and menu items.
    """
}

func popValue(_ args: inout [String], for option: String) throws -> String {
    guard !args.isEmpty else {
        throw ShowMeError.missingValue(option)
    }
    return args.removeFirst()
}

func applyJSON(_ json: String, to options: inout Options) throws {
    guard let data = json.data(using: .utf8) else {
        throw ShowMeError.invalidValue("JSON must be valid UTF-8.")
    }

    let raw = try JSONSerialization.jsonObject(with: data)
    guard let object = raw as? [String: Any] else {
        throw ShowMeError.invalidValue("--json expects an object.")
    }

    func stringValue(_ value: Any?) -> String? {
        if let value = value as? String {
            return value
        }
        if let value = value as? NSNumber {
            return value.stringValue
        }
        return nil
    }

    if let value = stringValue(object["x"]) {
        options.x = value
    }
    if let value = stringValue(object["y"]) {
        options.y = value
    }
    if let value = stringValue(object["message"] ?? object["text"] ?? object["label"]) {
        options.message = value
    }
    if let value = stringValue(object["duration"]), let duration = TimeInterval(value) {
        options.duration = duration
    }
    if let value = stringValue(object["radius"]), let radius = Double(value) {
        options.radius = CGFloat(radius)
    }
    if let value = stringValue(object["origin"]) {
        guard let origin = CoordinateOrigin(rawValue: value) else {
            throw ShowMeError.invalidValue("Unsupported origin '\(value)'. Use top-left or bottom-left.")
        }
        options.origin = origin
    }
    if let value = stringValue(object["style"]) {
        guard let style = BeaconStyle(rawValue: value) else {
            throw ShowMeError.invalidValue("Unsupported style '\(value)'. Use spotlight, ring, or outline.")
        }
        options.style = style
    }
    if let value = stringValue(object["screen"]) {
        options.screen = value
    }

    if let value = object["rect"] as? [Any], value.count == 4 {
        let parts = value.compactMap { stringValue($0) }
        guard parts.count == 4 else {
            throw ShowMeError.invalidValue("JSON rect array must contain four string or number values.")
        }
        options.rect = parts.joined(separator: ",")
    } else if let value = stringValue(object["rect"]) {
        options.rect = value
    }
}

func parseArguments() throws -> Options {
    var options = Options()
    var args = Array(CommandLine.arguments.dropFirst())
    var positional: [String] = []

    while !args.isEmpty {
        let arg = args.removeFirst()

        switch arg {
        case "--help", "-h":
            options.help = true
        case "--version":
            options.version = true
        case "--x":
            options.x = try popValue(&args, for: arg)
        case "--y":
            options.y = try popValue(&args, for: arg)
        case "--rect":
            options.rect = try popValue(&args, for: arg)
        case "--message", "--text", "--label":
            options.message = try popValue(&args, for: arg)
        case "--duration":
            let value = try popValue(&args, for: arg)
            guard let duration = TimeInterval(value), duration > 0 else {
                throw ShowMeError.invalidValue("--duration must be a positive number.")
            }
            options.duration = duration
        case "--radius":
            let value = try popValue(&args, for: arg)
            guard let radius = Double(value), radius > 0 else {
                throw ShowMeError.invalidValue("--radius must be a positive number.")
            }
            options.radius = CGFloat(radius)
        case "--origin":
            let value = try popValue(&args, for: arg)
            guard let origin = CoordinateOrigin(rawValue: value) else {
                throw ShowMeError.invalidValue("Unsupported origin '\(value)'. Use top-left or bottom-left.")
            }
            options.origin = origin
        case "--style":
            let value = try popValue(&args, for: arg)
            guard let style = BeaconStyle(rawValue: value) else {
                throw ShowMeError.invalidValue("Unsupported style '\(value)'. Use spotlight, ring, or outline.")
            }
            options.style = style
        case "--screen":
            options.screen = try popValue(&args, for: arg)
        case "--json":
            try applyJSON(try popValue(&args, for: arg), to: &options)
        case "--cursor":
            options.cursor = true
        case "--demo":
            options.demo = true
        case "--dry-run":
            options.dryRun = true
        default:
            if arg.hasPrefix("-") {
                throw ShowMeError.invalidArguments("Unknown option \(arg).")
            }
            positional.append(arg)
        }
    }

    if options.message == nil, !positional.isEmpty {
        options.message = positional.joined(separator: " ")
    }

    return options
}

func availableDisplays() -> [DisplayInfo] {
    let appKitScreens = NSScreen.screens.enumerated().map { index, screen in
        DisplayInfo(frame: screen.frame, index: index, source: "appkit")
    }
    if !appKitScreens.isEmpty {
        return appKitScreens
    }

    var count: UInt32 = 0
    CGGetActiveDisplayList(0, nil, &count)
    if count > 0 {
        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &displayIDs, &count)
        let displays = displayIDs.prefix(Int(count)).enumerated().map { index, displayID in
            DisplayInfo(frame: CGDisplayBounds(displayID), index: index, source: "coregraphics")
        }
        if !displays.isEmpty {
            return displays
        }
    }

    let mainBounds = CGDisplayBounds(CGMainDisplayID())
    if !mainBounds.isEmpty {
        return [DisplayInfo(frame: mainBounds, index: 0, source: "coregraphics-main")]
    }

    return [DisplayInfo(frame: CGRect(x: 0, y: 0, width: 1440, height: 900), index: 0, source: "fallback")]
}

func selectedDisplay(from value: String) throws -> DisplayInfo {
    let displays = availableDisplays()

    if value == "main" {
        if let main = NSScreen.main {
            return DisplayInfo(frame: main.frame, index: 0, source: "appkit-main")
        }
        return displays[0]
    }

    if let index = Int(value), displays.indices.contains(index) {
        return displays[index]
    }

    throw ShowMeError.invalidValue("Could not find screen '\(value)'. Use main or an index from 0 to \(max(displays.count - 1, 0)).")
}

func parseScalar(_ raw: String, span: CGFloat, name: String) throws -> CGFloat {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.hasSuffix("%") {
        let numberText = String(trimmed.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(numberText) else {
            throw ShowMeError.invalidValue("\(name) percentage '\(raw)' is not valid.")
        }
        return CGFloat(value / 100) * span
    }

    guard let value = Double(trimmed) else {
        throw ShowMeError.invalidValue("\(name) value '\(raw)' is not valid.")
    }
    return CGFloat(value)
}

func parseRect(_ raw: String, screenSize: CGSize, origin: CoordinateOrigin) throws -> CGRect {
    let parts = raw.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
    guard parts.count == 4 else {
        throw ShowMeError.invalidValue("--rect must use x,y,width,height.")
    }

    let x = try parseScalar(parts[0], span: screenSize.width, name: "rect x")
    var y = try parseScalar(parts[1], span: screenSize.height, name: "rect y")
    let width = try parseScalar(parts[2], span: screenSize.width, name: "rect width")
    let height = try parseScalar(parts[3], span: screenSize.height, name: "rect height")

    if origin == .bottomLeft {
        y = screenSize.height - y - height
    }

    return CGRect(x: x, y: y, width: width, height: height)
}

func resolveTarget(options: Options, display: DisplayInfo) throws -> Target {
    let screenSize = display.frame.size

    if options.cursor {
        let mouse = NSEvent.mouseLocation
        let localX = mouse.x - display.frame.minX
        let localY = display.frame.maxY - mouse.y
        return Target(
            point: CGPoint(x: localX, y: localY),
            rect: nil,
            radius: options.radius
        )
    }

    if let rectRaw = options.rect {
        let rect = try parseRect(rectRaw, screenSize: screenSize, origin: options.origin)
        let radius = max(options.radius, max(rect.width, rect.height) / 2 + 16)
        return Target(
            point: CGPoint(x: rect.midX, y: rect.midY),
            rect: rect,
            radius: radius
        )
    }

    if options.demo {
        let rect = CGRect(
            x: screenSize.width * 0.58,
            y: screenSize.height * 0.36,
            width: 148,
            height: 48
        )
        return Target(
            point: CGPoint(x: rect.midX, y: rect.midY),
            rect: rect,
            radius: max(options.radius, 86)
        )
    }

    guard let rawX = options.x, let rawY = options.y else {
        throw ShowMeError.invalidArguments("Pass --x/--y, --rect, --cursor, or --demo.\n\n\(usage())")
    }

    let x = try parseScalar(rawX, span: screenSize.width, name: "x")
    var y = try parseScalar(rawY, span: screenSize.height, name: "y")
    if options.origin == .bottomLeft {
        y = screenSize.height - y
    }

    return Target(
        point: CGPoint(x: x, y: y),
        rect: nil,
        radius: options.radius
    )
}

func clamp(_ value: CGFloat, _ minValue: CGFloat, _ maxValue: CGFloat) -> CGFloat {
    min(max(value, minValue), maxValue)
}

func color(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

final class BeaconView: NSView {
    private let config: OverlayConfig
    private let startTime = Date()
    private let displayFont = NSFont(name: "Avenir Next Condensed Demi Bold", size: 17) ?? NSFont.systemFont(ofSize: 16, weight: .semibold)
    private let smallFont = NSFont(name: "DIN Alternate Bold", size: 12) ?? NSFont.systemFont(ofSize: 12, weight: .bold)

    override var isFlipped: Bool {
        true
    }

    init(frame: CGRect, config: OverlayConfig) {
        self.config = config
        super.init(frame: frame)
        wantsLayer = true
        layer?.isOpaque = false
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else {
            return
        }

        let elapsed = Date().timeIntervalSince(startTime)
        let fadeIn = clamp(CGFloat(elapsed / 0.18), 0, 1)
        let fadeOut = clamp(CGFloat((config.duration - elapsed) / 0.35), 0, 1)
        let opacity = min(fadeIn, fadeOut)
        let pulse = CGFloat((sin(elapsed * 7.2) + 1) / 2)

        drawScrim(opacity: opacity)
        drawLocator(context: context, opacity: opacity, pulse: pulse)
        drawLabel(context: context, opacity: opacity)
    }

    private func drawScrim(opacity: CGFloat) {
        guard config.style == .spotlight else {
            return
        }

        color(red: 5, green: 5, blue: 6, alpha: 0.18 * opacity).setFill()
        bounds.fill()

        let target = config.target
        let radius = target.radius + 46
        let rect = CGRect(
            x: target.point.x - radius,
            y: target.point.y - radius,
            width: radius * 2,
            height: radius * 2
        )
        let glow = NSGradient(colors: [
            color(red: 66, green: 223, blue: 255, alpha: 0.18 * opacity),
            color(red: 255, green: 95, blue: 210, alpha: 0.12 * opacity),
            color(red: 251, green: 255, blue: 114, alpha: 0.10 * opacity),
            color(red: 118, green: 255, blue: 193, alpha: 0)
        ])
        glow?.draw(in: NSBezierPath(ovalIn: rect), angle: 28)
    }

    private func drawLocator(context: CGContext, opacity: CGFloat, pulse: CGFloat) {
        let target = config.target
        let point = target.point
        let white = color(red: 255, green: 255, blue: 251, alpha: opacity)
        let ink = color(red: 5, green: 5, blue: 6, alpha: 0.52 * opacity)

        if let rect = target.rect {
            let padded = rect.insetBy(dx: -10, dy: -10)
            let path = NSBezierPath(roundedRect: padded, xRadius: 14, yRadius: 14)

            ink.setFill()
            path.fill()

            context.saveGState()
            context.setShadow(offset: .zero, blur: 20, color: color(red: 66, green: 223, blue: 255, alpha: 0.20 * opacity).cgColor)
            white.setStroke()
            path.lineWidth = 4
            path.stroke()
            context.restoreGState()
        }

        let baseRadius = target.radius
        let pulseRadius = baseRadius + 12 + pulse * 18

        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: 0), blur: 28, color: color(red: 255, green: 95, blue: 210, alpha: 0.24 * opacity).cgColor)
        drawPrismRing(
            context: context,
            center: point,
            radius: pulseRadius,
            lineWidth: 3,
            opacity: opacity * max(0.08, 0.26 * (1 - pulse)),
            rotation: CGFloat(elapsedAngle())
        )

        context.setShadow(offset: CGSize(width: 0, height: 0), blur: 24, color: color(red: 66, green: 223, blue: 255, alpha: 0.34 * opacity).cgColor)
        drawPrismRing(
            context: context,
            center: point,
            radius: baseRadius,
            lineWidth: 5,
            opacity: opacity,
            rotation: CGFloat(elapsedAngle() * 0.72)
        )

        if config.isCursor {
            drawCursorWake(at: point, context: context, opacity: opacity)
        } else {
            color(red: 255, green: 255, blue: 251, alpha: 0.95 * opacity).setFill()
            NSBezierPath(ovalIn: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)).fill()
        }
        context.restoreGState()
    }

    private func elapsedAngle() -> CGFloat {
        CGFloat(Date().timeIntervalSince(startTime) * 1.7)
    }

    private func prismPalette(opacity: CGFloat) -> [NSColor] {
        [
            color(red: 66, green: 223, blue: 255, alpha: opacity),
            color(red: 107, green: 124, blue: 255, alpha: opacity),
            color(red: 162, green: 101, blue: 255, alpha: opacity),
            color(red: 255, green: 95, blue: 210, alpha: opacity),
            color(red: 255, green: 117, blue: 107, alpha: opacity),
            color(red: 251, green: 255, blue: 114, alpha: opacity),
            color(red: 118, green: 255, blue: 193, alpha: opacity)
        ]
    }

    private func drawPrismRing(context: CGContext, center: CGPoint, radius: CGFloat, lineWidth: CGFloat, opacity: CGFloat, rotation: CGFloat) {
        let colors = prismPalette(opacity: opacity)
        let step = (CGFloat.pi * 2) / CGFloat(colors.count)

        context.saveGState()
        context.setLineCap(.round)
        context.setLineWidth(lineWidth)

        for (index, color) in colors.enumerated() {
            let start = rotation + CGFloat(index) * step
            let end = start + step * 0.82
            context.setStrokeColor(color.cgColor)
            context.addArc(center: center, radius: radius, startAngle: start, endAngle: end, clockwise: false)
            context.strokePath()
        }

        context.restoreGState()
    }

    private func drawCursorWake(at point: CGPoint, context: CGContext, opacity: CGFloat) {
        let glow = NSGradient(colors: prismPalette(opacity: 0.24 * opacity) + [color(red: 255, green: 255, blue: 251, alpha: 0)])
        let glowRect = CGRect(x: point.x - 44, y: point.y - 44, width: 88, height: 88)
        glow?.draw(in: NSBezierPath(ovalIn: glowRect), angle: -24)

        let cursor = NSBezierPath()
        cursor.move(to: CGPoint(x: point.x - 9, y: point.y - 12))
        cursor.line(to: CGPoint(x: point.x - 9, y: point.y + 34))
        cursor.line(to: CGPoint(x: point.x + 5, y: point.y + 20))
        cursor.line(to: CGPoint(x: point.x + 15, y: point.y + 39))
        cursor.line(to: CGPoint(x: point.x + 26, y: point.y + 33))
        cursor.line(to: CGPoint(x: point.x + 15, y: point.y + 15))
        cursor.line(to: CGPoint(x: point.x + 36, y: point.y + 15))
        cursor.close()

        context.saveGState()
        context.setShadow(offset: .zero, blur: 18, color: color(red: 66, green: 223, blue: 255, alpha: 0.34 * opacity).cgColor)
        color(red: 255, green: 255, blue: 251, alpha: 0.98 * opacity).setFill()
        cursor.fill()
        color(red: 5, green: 5, blue: 6, alpha: 0.88 * opacity).setStroke()
        cursor.lineWidth = 2
        cursor.stroke()
        context.restoreGState()
    }

    private func drawLabel(context: CGContext, opacity: CGFloat) {
        let point = config.target.point
        let maxLabelWidth = min(bounds.width - 48, 360)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 2

        let attributes: [NSAttributedString.Key: Any] = [
            .font: displayFont,
            .foregroundColor: color(red: 255, green: 252, blue: 240, alpha: opacity),
            .paragraphStyle: paragraph
        ]
        let text = NSAttributedString(string: config.message, attributes: attributes)
        let measured = text.boundingRect(
            with: CGSize(width: maxLabelWidth - 36, height: 200),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )

        let captionAttributes: [NSAttributedString.Key: Any] = [
            .font: smallFont,
            .foregroundColor: color(red: 66, green: 223, blue: 255, alpha: 0.86 * opacity)
        ]
        let caption = NSAttributedString(string: config.isCursor ? "CURSOR AWAKE" : "SHOW ME", attributes: captionAttributes)

        let bubbleWidth = min(maxLabelWidth, max(178, ceil(measured.width) + 36))
        let bubbleHeight = ceil(measured.height) + 56
        let bubbleX: CGFloat
        if point.x + config.target.radius + 28 + bubbleWidth < bounds.width - 24 {
            bubbleX = point.x + config.target.radius + 28
        } else {
            bubbleX = point.x - config.target.radius - 28 - bubbleWidth
        }

        let above = point.y > bounds.height * 0.54
        let preferredY = above
            ? point.y - config.target.radius - 30 - bubbleHeight
            : point.y + config.target.radius + 30
        let bubbleRect = CGRect(
            x: clamp(bubbleX, 24, bounds.width - bubbleWidth - 24),
            y: clamp(preferredY, 24, bounds.height - bubbleHeight - 24),
            width: bubbleWidth,
            height: bubbleHeight
        )

        let targetEdge = CGPoint(
            x: clamp(point.x, bubbleRect.minX, bubbleRect.maxX),
            y: clamp(point.y, bubbleRect.minY, bubbleRect.maxY)
        )
        let bubbleAnchor = CGPoint(
            x: clamp(point.x, bubbleRect.minX + 18, bubbleRect.maxX - 18),
            y: point.y < bubbleRect.midY ? bubbleRect.minY : bubbleRect.maxY
        )

        context.saveGState()
        context.setLineCap(.round)
        context.setLineWidth(2)
        context.setStrokeColor(color(red: 255, green: 255, blue: 251, alpha: 0.74 * opacity).cgColor)
        context.move(to: bubbleAnchor)
        context.addLine(to: targetEdge)
        context.strokePath()
        context.restoreGState()

        let bubblePath = NSBezierPath(roundedRect: bubbleRect, xRadius: 18, yRadius: 18)
        color(red: 5, green: 5, blue: 6, alpha: 0.88 * opacity).setFill()
        bubblePath.fill()
        color(red: 255, green: 255, blue: 251, alpha: 0.34 * opacity).setStroke()
        bubblePath.lineWidth = 1
        bubblePath.stroke()

        context.saveGState()
        context.setLineCap(.round)
        context.setLineWidth(3)
        drawPrismLine(context: context, from: CGPoint(x: bubbleRect.minX + 18, y: bubbleRect.minY + 1.5), to: CGPoint(x: bubbleRect.maxX - 18, y: bubbleRect.minY + 1.5), opacity: opacity)
        context.restoreGState()

        caption.draw(in: CGRect(x: bubbleRect.minX + 18, y: bubbleRect.minY + 13, width: bubbleRect.width - 36, height: 16))
        text.draw(in: CGRect(x: bubbleRect.minX + 18, y: bubbleRect.minY + 31, width: bubbleRect.width - 36, height: bubbleRect.height - 42))
    }

    private func drawPrismLine(context: CGContext, from start: CGPoint, to end: CGPoint, opacity: CGFloat) {
        let colors = prismPalette(opacity: opacity)
        let segments = max(colors.count, 1)
        let span = end.x - start.x

        for (index, color) in colors.enumerated() {
            let x1 = start.x + span * CGFloat(index) / CGFloat(segments)
            let x2 = start.x + span * CGFloat(index + 1) / CGFloat(segments)
            context.setStrokeColor(color.cgColor)
            context.move(to: CGPoint(x: x1, y: start.y))
            context.addLine(to: CGPoint(x: x2, y: end.y))
            context.strokePath()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let config: OverlayConfig
    private let startedAt = Date()
    private var window: NSPanel?
    private var timer: Timer?
    private weak var beaconView: BeaconView?

    init(config: OverlayConfig) {
        self.config = config
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screenFrame = config.display.frame
        let panel = NSPanel(
            contentRect: screenFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.ignoresMouseEvents = true
        panel.hasShadow = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]

        let view = BeaconView(frame: CGRect(origin: .zero, size: screenFrame.size), config: config)
        panel.contentView = view
        panel.orderFrontRegardless()

        self.window = panel
        self.beaconView = view

        timer = Timer(timeInterval: 1.0 / 60.0, target: self, selector: #selector(tick(_:)), userInfo: nil, repeats: true)
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    @objc @MainActor private func tick(_ timer: Timer) {
        beaconView?.needsDisplay = true
        if Date().timeIntervalSince(startedAt) > config.duration {
            timer.invalidate()
            NSApp.terminate(nil)
        }
    }
}

func printDryRun(config: OverlayConfig) {
    let target = config.target
    var object: [String: Any] = [
        "screen": [
            "width": Int(config.display.frame.width),
            "height": Int(config.display.frame.height),
            "source": config.display.source
        ],
        "point": [
            "x": Int(target.point.x),
            "y": Int(target.point.y)
        ],
        "message": config.message,
        "duration": config.duration,
        "style": config.style.rawValue
    ]

    if let rect = target.rect {
        object["rect"] = [
            "x": Int(rect.minX),
            "y": Int(rect.minY),
            "width": Int(rect.width),
            "height": Int(rect.height)
        ]
    }

    if let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
       let json = String(data: data, encoding: .utf8) {
        print(json)
    }
}

do {
    let options = try parseArguments()

    if options.help {
        print(usage())
        exit(0)
    }

    if options.version {
        print("showme 0.1.0")
        exit(0)
    }

    let display = try selectedDisplay(from: options.screen)
    let target = try resolveTarget(options: options, display: display)
    let config = OverlayConfig(
        display: display,
        target: target,
        message: options.message ?? "Look here",
        duration: options.duration,
        style: options.style,
        isCursor: options.cursor
    )

    if options.dryRun {
        printDryRun(config: config)
        exit(0)
    }

    NSApplication.shared.setActivationPolicy(.accessory)
    let delegate = AppDelegate(config: config)
    NSApplication.shared.delegate = delegate
    NSApplication.shared.run()
} catch {
    fputs("showme: \(error)\n\n", stderr)
    fputs(usage() + "\n", stderr)
    exit(2)
}
