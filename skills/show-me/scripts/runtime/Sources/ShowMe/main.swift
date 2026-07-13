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

enum GuideAction: String {
    case point
    case click
    case doubleClick = "double-click"
    case scroll
    case drag
    case type
    case shortcut
    case hover

    var requiresDirection: Bool {
        self == .scroll || self == .drag
    }
}

enum GuideDirection: String {
    case up
    case down
    case left
    case right

    var vector: CGVector {
        switch self {
        case .up: CGVector(dx: 0, dy: -1)
        case .down: CGVector(dx: 0, dy: 1)
        case .left: CGVector(dx: -1, dy: 0)
        case .right: CGVector(dx: 1, dy: 0)
        }
    }
}

struct Options {
    var x: String?
    var y: String?
    var rect: String?
    var message: String?
    var timeout: TimeInterval?
    var radius: CGFloat = 46
    var origin: CoordinateOrigin = .topLeft
    var style: BeaconStyle = .spotlight
    var screen: String = "main"
    var cursor = false
    var demo = false
    var action: GuideAction = .point
    var direction: GuideDirection = .down
    var shortcut: String?
    var steps: [StepSpec] = []
    var dryRun = false
    var help = false
    var version = false
}

struct StepSpec {
    let x: String?
    let y: String?
    let rect: String?
    let message: String?
    let cursor: Bool
    let radius: CGFloat?
    let origin: CoordinateOrigin?
    let action: GuideAction?
    let direction: GuideDirection?
    let shortcut: String?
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
    let steps: [GuideStep]
    let timeout: TimeInterval?
}

struct GuideStep {
    let target: Target
    let message: String
    let action: GuideAction
    let direction: GuideDirection
    let shortcut: String?
}

func usage() -> String {
    """
    ShowMe places an interactive visual guide on your screen.

    Usage:
      showme --x 820 --y 440 --message "Click Share"
      showme --rect 760,420,128,44 --action double-click --message "Open this folder"
      showme --x 92% --y 78% --action scroll --direction down --message "Scroll for more"
      showme --rect 760,420,128,44 --action shortcut --shortcut "cmd+shift+p" --message "Open the command palette"
      showme --cursor --message "Your pointer is here"
      showme --steps '[{"rect":"760,420,128,44","action":"click","message":"Click Share"},{"x":"92%","y":"78%","action":"scroll","direction":"down","message":"Scroll for more"}]'
      showme --demo

    Options:
      --x <value>          Target x from the selected screen's left edge. Supports 820 or 62%.
      --y <value>          Target y. Defaults to top-left screenshot coordinates.
      --rect <x,y,w,h>     Target a control by its bounds. Values support percentages.
      --message <text>     Instruction shown next to the pointer. Aliases: --text, --label.
      --action <name>      point, click, double-click, scroll, drag, type, shortcut, or hover.
      --direction <name>   up, down, left, or right for scroll and drag. Default: down.
      --shortcut <keys>    Keys for a shortcut action, such as "cmd+shift+p" or "⌘⇧P".
      --steps <json>       Ordered JSON array of target/message objects for a walkthrough.
      --duration <sec>     Optional legacy safety timeout. By default, the user closes the guide.
      --radius <points>    Spacing around a target when positioning its prompt. Default: 46.
      --style <name>       Legacy compatibility option; accepted but no longer changes the pointer UI.
      --origin <name>      top-left or bottom-left. Default: top-left.
      --screen <value>     main or a zero-based screen index. Default: main.
      --cursor             Place the guide at the current cursor location.
      --demo               Show the three-step interactive product tour.
      --json <json>        Read a target or a steps array from a JSON object.
      --dry-run            Resolve arguments and print the target without drawing.
      --help               Show this help.

    Agent contract:
      Use top-left coordinates from a screenshot unless you intentionally pass
      --origin bottom-left. The guide remains until the user confirms it.
    """
}

func popValue(_ args: inout [String], for option: String) throws -> String {
    guard !args.isEmpty else {
        throw ShowMeError.missingValue(option)
    }
    return args.removeFirst()
}

func jsonStringValue(_ value: Any?) -> String? {
    if let value = value as? String {
        return value
    }
    if let value = value as? NSNumber {
        return value.stringValue
    }
    return nil
}

func parseGuideAction(_ raw: String, context: String) throws -> GuideAction {
    let normalized = raw.lowercased().replacingOccurrences(of: "_", with: "-")
    let aliases: [String: GuideAction] = [
        "doubleclick": .doubleClick,
        "dblclick": .doubleClick,
        "tap": .click,
        "wheel": .scroll,
        "input": .type,
        "hotkey": .shortcut,
        "keyboard-shortcut": .shortcut,
        "key-combination": .shortcut
    ]
    if let value = GuideAction(rawValue: normalized) ?? aliases[normalized] {
        return value
    }
    throw ShowMeError.invalidValue("\(context) action '\(raw)' is unsupported. Use point, click, double-click, scroll, drag, type, shortcut, or hover.")
}

func parseShortcut(_ raw: String, context: String) throws -> String {
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else {
        throw ShowMeError.invalidValue("\(context) shortcut must not be empty.")
    }
    return value
}

func parseGuideDirection(_ raw: String, context: String) throws -> GuideDirection {
    guard let value = GuideDirection(rawValue: raw.lowercased()) else {
        throw ShowMeError.invalidValue("\(context) direction '\(raw)' is unsupported. Use up, down, left, or right.")
    }
    return value
}

func stepSpec(from object: [String: Any], index: Int) throws -> StepSpec {
    var rect: String?
    if let values = object["rect"] as? [Any] {
        guard values.count == 4 else {
            throw ShowMeError.invalidValue("Step \(index + 1) rect must contain x, y, width, and height.")
        }
        let parts = values.compactMap(jsonStringValue)
        guard parts.count == 4 else {
            throw ShowMeError.invalidValue("Step \(index + 1) rect values must be strings or numbers.")
        }
        rect = parts.joined(separator: ",")
    } else {
        rect = jsonStringValue(object["rect"])
    }

    let cursor = (object["cursor"] as? Bool) ?? false
    let x = jsonStringValue(object["x"])
    let y = jsonStringValue(object["y"])
    guard cursor || rect != nil || (x != nil && y != nil) else {
        throw ShowMeError.invalidValue("Step \(index + 1) needs x/y, rect, or cursor: true.")
    }

    var radius: CGFloat?
    if let rawRadius = jsonStringValue(object["radius"]) {
        guard let value = Double(rawRadius), value > 0 else {
            throw ShowMeError.invalidValue("Step \(index + 1) radius must be a positive number.")
        }
        radius = CGFloat(value)
    }

    var origin: CoordinateOrigin?
    if let rawOrigin = jsonStringValue(object["origin"]) {
        guard let value = CoordinateOrigin(rawValue: rawOrigin) else {
            throw ShowMeError.invalidValue("Step \(index + 1) origin must be top-left or bottom-left.")
        }
        origin = value
    }

    var action: GuideAction?
    if let rawAction = jsonStringValue(object["action"] ?? object["interaction"]) {
        action = try parseGuideAction(rawAction, context: "Step \(index + 1)")
    }

    var shortcut: String?
    if let rawShortcut = jsonStringValue(object["shortcut"] ?? object["keys"] ?? object["hotkey"]) {
        shortcut = try parseShortcut(rawShortcut, context: "Step \(index + 1)")
        if action == nil {
            action = .shortcut
        }
    }

    var direction: GuideDirection?
    if let rawDirection = jsonStringValue(object["direction"]) {
        direction = try parseGuideDirection(rawDirection, context: "Step \(index + 1)")
    }

    return StepSpec(
        x: x,
        y: y,
        rect: rect,
        message: jsonStringValue(object["message"] ?? object["text"] ?? object["label"]),
        cursor: cursor,
        radius: radius,
        origin: origin,
        action: action,
        direction: direction,
        shortcut: shortcut
    )
}

func parseSteps(_ value: Any) throws -> [StepSpec] {
    guard let objects = value as? [[String: Any]], !objects.isEmpty else {
        throw ShowMeError.invalidValue("steps must be a non-empty array of objects.")
    }
    return try objects.enumerated().map { index, object in
        try stepSpec(from: object, index: index)
    }
}

func applyStepsJSON(_ json: String, to options: inout Options) throws {
    guard let data = json.data(using: .utf8) else {
        throw ShowMeError.invalidValue("--steps must be valid UTF-8.")
    }
    let raw = try JSONSerialization.jsonObject(with: data)
    options.steps = try parseSteps(raw)
}

func applyJSON(_ json: String, to options: inout Options) throws {
    guard let data = json.data(using: .utf8) else {
        throw ShowMeError.invalidValue("JSON must be valid UTF-8.")
    }

    let raw = try JSONSerialization.jsonObject(with: data)
    guard let object = raw as? [String: Any] else {
        throw ShowMeError.invalidValue("--json expects an object.")
    }

    if let value = jsonStringValue(object["x"]) {
        options.x = value
    }
    if let value = jsonStringValue(object["y"]) {
        options.y = value
    }
    if let value = jsonStringValue(object["message"] ?? object["text"] ?? object["label"]) {
        options.message = value
    }
    if let value = jsonStringValue(object["duration"] ?? object["timeout"]), let timeout = TimeInterval(value), timeout > 0 {
        options.timeout = timeout
    }
    if let value = jsonStringValue(object["radius"]), let radius = Double(value) {
        options.radius = CGFloat(radius)
    }
    if let value = jsonStringValue(object["origin"]) {
        guard let origin = CoordinateOrigin(rawValue: value) else {
            throw ShowMeError.invalidValue("Unsupported origin '\(value)'. Use top-left or bottom-left.")
        }
        options.origin = origin
    }
    if let value = jsonStringValue(object["style"]) {
        guard let style = BeaconStyle(rawValue: value) else {
            throw ShowMeError.invalidValue("Unsupported style '\(value)'. Use spotlight, ring, or outline.")
        }
        options.style = style
    }
    if let value = jsonStringValue(object["screen"]) {
        options.screen = value
    }
    if let value = jsonStringValue(object["shortcut"] ?? object["keys"] ?? object["hotkey"]) {
        options.shortcut = try parseShortcut(value, context: "Top-level")
        if object["action"] == nil, object["interaction"] == nil {
            options.action = .shortcut
        }
    }
    if let value = jsonStringValue(object["action"] ?? object["interaction"]) {
        options.action = try parseGuideAction(value, context: "Top-level")
    }
    if let value = jsonStringValue(object["direction"]) {
        options.direction = try parseGuideDirection(value, context: "Top-level")
    }

    if let value = object["rect"] as? [Any], value.count == 4 {
        let parts = value.compactMap { jsonStringValue($0) }
        guard parts.count == 4 else {
            throw ShowMeError.invalidValue("JSON rect array must contain four string or number values.")
        }
        options.rect = parts.joined(separator: ",")
    } else if let value = jsonStringValue(object["rect"]) {
        options.rect = value
    }

    if let value = object["steps"] {
        options.steps = try parseSteps(value)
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
        case "--action", "--interaction":
            options.action = try parseGuideAction(try popValue(&args, for: arg), context: arg)
        case "--direction":
            options.direction = try parseGuideDirection(try popValue(&args, for: arg), context: arg)
        case "--shortcut", "--keys", "--hotkey":
            options.shortcut = try parseShortcut(try popValue(&args, for: arg), context: arg)
            options.action = .shortcut
        case "--duration":
            let value = try popValue(&args, for: arg)
            guard let duration = TimeInterval(value), duration > 0 else {
                throw ShowMeError.invalidValue("--duration must be a positive number.")
            }
            options.timeout = duration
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
        case "--steps":
            try applyStepsJSON(try popValue(&args, for: arg), to: &options)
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

func resolveGuideSteps(options: Options, display: DisplayInfo) throws -> [GuideStep] {
    if options.steps.isEmpty, options.demo {
        let screenSize = display.frame.size
        let controlRect = CGRect(
            x: screenSize.width * 0.58,
            y: screenSize.height * 0.36,
            width: 148,
            height: 48
        )
        let finalRect = CGRect(
            x: screenSize.width * 0.32,
            y: screenSize.height * 0.62,
            width: 164,
            height: 48
        )

        return [
            GuideStep(
                target: Target(
                    point: CGPoint(x: controlRect.midX, y: controlRect.midY),
                    rect: controlRect,
                    radius: max(options.radius, 86)
                ),
                message: options.message ?? "AI 找到目标后，会把操作直接指给你看。",
                action: .click,
                direction: .down,
                shortcut: nil
            ),
            GuideStep(
                target: Target(
                    point: CGPoint(x: screenSize.width * 0.78, y: screenSize.height * 0.66),
                    rect: nil,
                    radius: options.radius
                ),
                message: "需要滚动时，手势和方向也会一起演示。",
                action: .scroll,
                direction: .down,
                shortcut: nil
            ),
            GuideStep(
                target: Target(
                    point: CGPoint(x: finalRect.midX, y: finalRect.midY),
                    rect: finalRect,
                    radius: max(options.radius, 94)
                ),
                message: "每一步都由你确认，ShowMe 不会替你操作。",
                action: .point,
                direction: .down,
                shortcut: nil
            )
        ]
    }

    if options.steps.isEmpty {
        let shortcut = try resolveShortcut(
            for: options.action,
            value: options.shortcut,
            context: "Shortcut action"
        )
        return [GuideStep(
            target: try resolveTarget(options: options, display: display),
            message: options.message ?? "Look here",
            action: options.action,
            direction: options.direction,
            shortcut: shortcut
        )]
    }

    return try options.steps.enumerated().map { index, spec in
        var stepOptions = Options()
        stepOptions.x = spec.x
        stepOptions.y = spec.y
        stepOptions.rect = spec.rect
        stepOptions.cursor = spec.cursor
        stepOptions.radius = spec.radius ?? options.radius
        stepOptions.origin = spec.origin ?? options.origin
        let action = spec.action ?? options.action
        let shortcut = try resolveShortcut(
            for: action,
            value: spec.shortcut ?? options.shortcut,
            context: "Step \(index + 1)"
        )

        return GuideStep(
            target: try resolveTarget(options: stepOptions, display: display),
            message: spec.message ?? "Step \(index + 1)",
            action: action,
            direction: spec.direction ?? options.direction,
            shortcut: shortcut
        )
    }
}

func resolveShortcut(for action: GuideAction, value: String?, context: String) throws -> String? {
    guard action == .shortcut else { return nil }
    guard let value else {
        throw ShowMeError.invalidArguments("\(context) needs --shortcut <keys>, for example --shortcut \"cmd+shift+p\".")
    }
    return try parseShortcut(value, context: context)
}

func clamp(_ value: CGFloat, _ minValue: CGFloat, _ maxValue: CGFloat) -> CGFloat {
    min(max(value, minValue), maxValue)
}

func color(red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

private enum GuidePalette {
    static let paper = color(red: 250, green: 250, blue: 247)
    static let paperDeep = color(red: 239, green: 239, blue: 233)
    static let white = color(red: 255, green: 255, blue: 255)
    static let ink = color(red: 17, green: 17, blue: 15)
    static let graphite = color(red: 96, green: 96, blue: 90)
}

func shortcutKeyLabels(_ raw: String) -> [String] {
    let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "+"))
    var tokens = raw.components(separatedBy: separators).filter { !$0.isEmpty }
    let modifierSymbols: Set<Character> = ["⌘", "⌃", "⌥", "⇧", "⇪"]

    if tokens.count == 1 {
        let token = tokens[0]
        var symbols: [String] = []
        var remainder = ""
        for character in token {
            if modifierSymbols.contains(character), remainder.isEmpty {
                symbols.append(String(character))
            } else {
                remainder.append(character)
            }
        }
        if !symbols.isEmpty {
            if !remainder.isEmpty {
                symbols.append(remainder)
            }
            tokens = symbols
        }
    }

    let aliases: [String: String] = [
        "command": "⌘", "cmd": "⌘", "super": "⌘",
        "control": "⌃", "ctrl": "⌃", "ctl": "⌃",
        "option": "⌥", "opt": "⌥", "alt": "⌥",
        "shift": "⇧", "capslock": "⇪",
        "return": "↩", "enter": "↩",
        "escape": "Esc", "esc": "Esc",
        "delete": "⌫", "backspace": "⌫", "forward-delete": "⌦",
        "tab": "⇥", "space": "Space",
        "up": "↑", "down": "↓", "left": "←", "right": "→"
    ]

    return tokens.map { token in
        aliases[token.lowercased()] ?? (token.count == 1 ? token.uppercased() : token)
    }
}

func guideActionLabel(for action: GuideAction, direction: GuideDirection, shortcut: String? = nil) -> String {
    let directionName: String = switch direction {
    case .up: "向上"
    case .down: "向下"
    case .left: "向左"
    case .right: "向右"
    }

    return switch action {
    case .point: "查看"
    case .click: "单击"
    case .doubleClick: "双击"
    case .scroll: "\(directionName)滚动"
    case .drag: "\(directionName)拖动"
    case .type: "输入"
    case .shortcut:
        shortcut.map { "快捷键 \(shortcutKeyLabels($0).joined())" } ?? "快捷键"
    case .hover: "悬停"
    }
}

private let guideMessageFont = NSFont(name: "Avenir Next Demi Bold", size: 17) ?? NSFont.systemFont(ofSize: 17, weight: .semibold)
private let guideCaptionFont = NSFont.monospacedSystemFont(ofSize: 11, weight: .semibold)

@MainActor
func guidePromptRect(for step: GuideStep, in bounds: CGRect) -> CGRect {
    let maxWidth = min(360, bounds.width - 48)
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineBreakMode = .byWordWrapping
    paragraph.lineSpacing = 3
    let text = NSAttributedString(string: step.message, attributes: [
        .font: guideMessageFont,
        .paragraphStyle: paragraph
    ])
    let measured = text.boundingRect(
        with: CGSize(width: maxWidth - 40, height: 240),
        options: [.usesLineFragmentOrigin, .usesFontLeading]
    )
    let width = min(maxWidth, max(300, ceil(measured.width) + 40))
    let height = max(132, ceil(measured.height) + 102)
    let point = step.target.point
    let spacing = min(max(step.target.radius, 28), 84) + 28
    let preferredX = point.x < bounds.midX
        ? point.x + spacing
        : point.x - spacing - width
    let preferredY = point.y - height / 2

    return CGRect(
        x: clamp(preferredX, 24, bounds.width - width - 24),
        y: clamp(preferredY, 24, bounds.height - height - 24),
        width: width,
        height: height
    )
}

final class GuideOverlayView: NSView {
    private var step: GuideStep
    private var promptRect: CGRect
    private var appearedAt = Date()

    override var isFlipped: Bool { true }

    init(frame: CGRect, step: GuideStep, promptRect: CGRect) {
        self.step = step
        self.promptRect = promptRect
        super.init(frame: frame)
        wantsLayer = true
        layer?.isOpaque = false
        setAccessibilityRole(.group)
        setAccessibilityLabel("ShowMe 指引卡片")
        setAccessibilityHelp("选择正文可以复制；拖动卡片空白区域可以移动位置")
    }

    required init?(coder: NSCoder) { nil }

    func show(step: GuideStep, promptRect: CGRect) {
        self.step = step
        self.promptRect = promptRect
        appearedAt = Date()
        needsDisplay = true
    }

    func movePrompt(to promptRect: CGRect) {
        self.promptRect = promptRect
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let elapsed = Date().timeIntervalSince(appearedAt)
        let opacity = clamp(CGFloat(elapsed / 0.18), 0, 1)
        let point = step.target.point
        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        drawConnector(from: promptRect, to: point, context: context, opacity: opacity)

        switch step.action {
        case .scroll:
            drawScrollMouse(
                at: point,
                direction: step.direction,
                elapsed: elapsed,
                reduceMotion: reduceMotion,
                context: context,
                opacity: opacity
            )
        case .drag:
            let travel = reduceMotion ? 0 : CGFloat((sin(elapsed * 3) + 1) / 2) * 22
            let vector = step.direction.vector
            drawDirectionArrow(from: point, direction: step.direction, length: 54, context: context, opacity: 0.72 * opacity)
            drawPointer(
                at: CGPoint(x: point.x + vector.dx * travel, y: point.y + vector.dy * travel),
                context: context,
                opacity: opacity
            )
        default:
            drawPointer(at: point, context: context, opacity: opacity)
            if step.action == .click || step.action == .doubleClick {
                drawClickFeedback(
                    at: point,
                    doubleClick: step.action == .doubleClick,
                    elapsed: elapsed,
                    reduceMotion: reduceMotion,
                    context: context,
                    opacity: opacity
                )
            } else if step.action == .type {
                drawActionBadge("⌨  TYPE", near: point, context: context, opacity: opacity)
            } else if step.action == .shortcut, let shortcut = step.shortcut {
                drawShortcutKeys(
                    shortcut,
                    near: point,
                    elapsed: elapsed,
                    reduceMotion: reduceMotion,
                    context: context,
                    opacity: opacity
                )
            } else if step.action == .hover {
                drawActionBadge("HOVER", near: point, context: context, opacity: opacity)
            }
        }
    }

    private func drawConnector(from rect: CGRect, to point: CGPoint, context: CGContext, opacity: CGFloat) {
        let start = CGPoint(
            x: point.x < rect.midX ? rect.minX : rect.maxX,
            y: clamp(point.y, rect.minY + 24, rect.maxY - 24)
        )
        let direction: CGFloat = point.x < rect.midX ? -1 : 1

        context.saveGState()
        context.setStrokeColor(GuidePalette.graphite.withAlphaComponent(0.68 * opacity).cgColor)
        context.setLineWidth(1.5)
        context.setLineCap(.round)
        context.setLineDash(phase: 0, lengths: [4, 5])
        context.move(to: start)
        context.addCurve(
            to: point,
            control1: CGPoint(x: start.x + 34 * direction, y: start.y),
            control2: CGPoint(x: point.x - 42 * direction, y: point.y + 18)
        )
        context.strokePath()
        context.restoreGState()
    }

    private func drawPointer(at point: CGPoint, context: CGContext, opacity: CGFloat) {
        let cursor = NSBezierPath()
        cursor.move(to: point)
        cursor.line(to: CGPoint(x: point.x + 1, y: point.y + 43))
        cursor.line(to: CGPoint(x: point.x + 12, y: point.y + 32))
        cursor.line(to: CGPoint(x: point.x + 22, y: point.y + 50))
        cursor.line(to: CGPoint(x: point.x + 33, y: point.y + 44))
        cursor.line(to: CGPoint(x: point.x + 23, y: point.y + 27))
        cursor.line(to: CGPoint(x: point.x + 39, y: point.y + 26))
        cursor.close()

        context.saveGState()
        context.setShadow(
            offset: CGSize(width: 3, height: 3),
            blur: 0,
            color: GuidePalette.graphite.withAlphaComponent(0.24 * opacity).cgColor
        )
        GuidePalette.white.withAlphaComponent(opacity).setFill()
        cursor.fill()
        context.restoreGState()

        GuidePalette.ink.withAlphaComponent(opacity).setStroke()
        cursor.lineWidth = 2
        cursor.lineJoinStyle = .round
        cursor.stroke()
    }

    private func drawClickFeedback(at point: CGPoint, doubleClick: Bool, elapsed: TimeInterval, reduceMotion: Bool, context: CGContext, opacity: CGFloat) {
        let phase = elapsed.truncatingRemainder(dividingBy: 1.35)
        let isActive: Bool
        if reduceMotion {
            isActive = true
        } else if doubleClick {
            isActive = phase < 0.16 || (phase > 0.25 && phase < 0.41)
        } else {
            isActive = phase < 0.2
        }
        let feedbackOpacity: CGFloat = isActive ? opacity : opacity * 0.22

        context.saveGState()
        context.setStrokeColor(GuidePalette.ink.withAlphaComponent(feedbackOpacity).cgColor)
        context.setLineWidth(2)
        context.setLineCap(.round)
        for angle in [-2.9, -2.25, -1.55] as [CGFloat] {
            context.move(to: CGPoint(x: point.x + cos(angle) * 9, y: point.y + sin(angle) * 9))
            context.addLine(to: CGPoint(x: point.x + cos(angle) * 17, y: point.y + sin(angle) * 17))
        }
        context.strokePath()
        context.restoreGState()

        if doubleClick {
            drawActionBadge("×2", near: CGPoint(x: point.x, y: point.y - 3), context: context, opacity: opacity)
        }
    }

    private func drawScrollMouse(at point: CGPoint, direction: GuideDirection, elapsed: TimeInterval, reduceMotion: Bool, context: CGContext, opacity: CGFloat) {
        let mouseRect = CGRect(x: point.x - 20, y: point.y - 28, width: 40, height: 56)
        let mouse = NSBezierPath(roundedRect: mouseRect, xRadius: 20, yRadius: 20)

        context.saveGState()
        context.setShadow(offset: CGSize(width: 3, height: 3), blur: 0, color: GuidePalette.graphite.withAlphaComponent(0.24 * opacity).cgColor)
        GuidePalette.white.withAlphaComponent(opacity).setFill()
        mouse.fill()
        context.restoreGState()
        GuidePalette.ink.withAlphaComponent(opacity).setStroke()
        mouse.lineWidth = 2
        mouse.stroke()

        let wheelTravel = reduceMotion ? 0 : CGFloat(sin(elapsed * 4.2)) * 4
        let wheel = NSBezierPath()
        if direction == .left || direction == .right {
            wheel.move(to: CGPoint(x: point.x - 6 + wheelTravel, y: point.y - 11))
            wheel.line(to: CGPoint(x: point.x + 6 + wheelTravel, y: point.y - 11))
        } else {
            wheel.move(to: CGPoint(x: point.x, y: point.y - 17 + wheelTravel))
            wheel.line(to: CGPoint(x: point.x, y: point.y - 6 + wheelTravel))
        }
        wheel.lineWidth = 3
        wheel.lineCapStyle = .round
        GuidePalette.ink.withAlphaComponent(opacity).setStroke()
        wheel.stroke()

        drawDirectionArrow(from: point, direction: direction, length: 34, sideOffset: 34, context: context, opacity: opacity)
    }

    private func drawDirectionArrow(from point: CGPoint, direction: GuideDirection, length: CGFloat, sideOffset: CGFloat = 0, context: CGContext, opacity: CGFloat) {
        let vector = direction.vector
        let side = CGVector(dx: vector.dy, dy: -vector.dx)
        let center = CGPoint(x: point.x + side.dx * sideOffset, y: point.y + side.dy * sideOffset)
        let start = CGPoint(x: center.x - vector.dx * length / 2, y: center.y - vector.dy * length / 2)
        let end = CGPoint(x: center.x + vector.dx * length / 2, y: center.y + vector.dy * length / 2)
        let headLength: CGFloat = 8

        context.saveGState()
        context.setStrokeColor(GuidePalette.ink.withAlphaComponent(opacity).cgColor)
        context.setLineWidth(2)
        context.setLineCap(.round)
        context.move(to: start)
        context.addLine(to: end)
        context.move(to: end)
        context.addLine(to: CGPoint(
            x: end.x - vector.dx * headLength + side.dx * headLength * 0.65,
            y: end.y - vector.dy * headLength + side.dy * headLength * 0.65
        ))
        context.move(to: end)
        context.addLine(to: CGPoint(
            x: end.x - vector.dx * headLength - side.dx * headLength * 0.65,
            y: end.y - vector.dy * headLength - side.dy * headLength * 0.65
        ))
        context.strokePath()
        context.restoreGState()
    }

    private func drawActionBadge(_ label: String, near point: CGPoint, context: CGContext, opacity: CGFloat) {
        let font = NSFont.monospacedSystemFont(ofSize: 11, weight: .bold)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: GuidePalette.ink.withAlphaComponent(opacity)
        ]
        let size = (label as NSString).size(withAttributes: attributes)
        let rect = CGRect(x: point.x + 37, y: point.y - 18, width: size.width + 16, height: 24)
        let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
        GuidePalette.paper.withAlphaComponent(opacity).setFill()
        path.fill()
        GuidePalette.ink.withAlphaComponent(opacity).setStroke()
        path.lineWidth = 1.5
        path.stroke()
        (label as NSString).draw(at: CGPoint(x: rect.minX + 8, y: rect.minY + 5), withAttributes: attributes)
    }

    private func drawShortcutKeys(
        _ shortcut: String,
        near point: CGPoint,
        elapsed: TimeInterval,
        reduceMotion: Bool,
        context: CGContext,
        opacity: CGFloat
    ) {
        let labels = shortcutKeyLabels(shortcut)
        guard !labels.isEmpty else { return }

        let font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        let textAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: GuidePalette.ink.withAlphaComponent(opacity)
        ]
        let keyWidths = labels.map { label in
            max(32, ceil((label as NSString).size(withAttributes: textAttributes).width) + 18)
        }
        let joinWidth: CGFloat = 16
        let totalWidth = keyWidths.reduce(0, +) + CGFloat(max(0, labels.count - 1)) * joinWidth
        let rightOrigin = point.x + 46
        let originX = rightOrigin + totalWidth < bounds.maxX - 16
            ? rightOrigin
            : max(bounds.minX + 16, point.x - totalWidth - 12)
        let originY = clamp(point.y - 20, bounds.minY + 12, bounds.maxY - 48)
        let phase = elapsed.truncatingRemainder(dividingBy: 1.45)
        let isPressed = reduceMotion || (phase >= 0.3 && phase <= 0.72)
        let pressOffset: CGFloat = isPressed ? 3 : 0

        var x = originX
        for (index, label) in labels.enumerated() {
            if index > 0 {
                ("+" as NSString).draw(
                    at: CGPoint(x: x + 4, y: originY + 7),
                    withAttributes: [
                        .font: NSFont.systemFont(ofSize: 13, weight: .medium),
                        .foregroundColor: GuidePalette.graphite.withAlphaComponent(opacity)
                    ]
                )
                x += joinWidth
            }

            let keyRect = CGRect(x: x, y: originY + pressOffset, width: keyWidths[index], height: 32)
            let keycap = NSBezierPath(roundedRect: keyRect, xRadius: 5, yRadius: 5)
            context.saveGState()
            context.setShadow(
                offset: CGSize(width: 0, height: isPressed ? 1 : 4),
                blur: 0,
                color: GuidePalette.graphite.withAlphaComponent(0.35 * opacity).cgColor
            )
            (isPressed ? GuidePalette.paperDeep : GuidePalette.white).withAlphaComponent(opacity).setFill()
            keycap.fill()
            context.restoreGState()
            GuidePalette.ink.withAlphaComponent(opacity).setStroke()
            keycap.lineWidth = 1.5
            keycap.stroke()

            let textSize = (label as NSString).size(withAttributes: textAttributes)
            (label as NSString).draw(
                at: CGPoint(
                    x: keyRect.midX - textSize.width / 2,
                    y: keyRect.midY - textSize.height / 2
                ),
                withAttributes: textAttributes
            )
            x += keyWidths[index]
        }
    }
}

final class GuideButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class GuidePromptPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if let textView = firstResponder as? GuideMessageTextView,
           textView.handleCopyShortcut(with: event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

final class GuideMessageTextView: NSTextView {
    private var previouslyActiveApplication: NSRunningApplication?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var needsPanelToBecomeKey: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        let currentApplication = NSRunningApplication.current
        if let frontmostApplication = NSWorkspace.shared.frontmostApplication,
           frontmostApplication.processIdentifier != currentApplication.processIdentifier {
            previouslyActiveApplication = frontmostApplication
        }
        currentApplication.activate(options: [.activateIgnoringOtherApps])
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if handleCopyShortcut(with: event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    func handleCopyShortcut(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let isCopyShortcut = event.charactersIgnoringModifiers?.lowercased() == "c"
            && modifiers.contains(.command)
            && !modifiers.contains(.control)
            && !modifiers.contains(.option)

        guard isCopyShortcut else {
            return false
        }

        let range = selectedRange()
        let value = range.length > 0
            ? (string as NSString).substring(with: range)
            : string
        guard !value.isEmpty else { return true }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(value, forType: .string)
        restorePreviousApplication()
        return true
    }

    private func restorePreviousApplication() {
        guard let application = previouslyActiveApplication else { return }
        previouslyActiveApplication = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            guard !application.isTerminated else { return }
            application.activate(options: [.activateIgnoringOtherApps])
        }
    }
}

final class GuidePromptView: NSView {
    private let step: GuideStep
    private let stepIndex: Int
    private let stepCount: Int
    private let onAdvance: () -> Void
    private let onClose: () -> Void
    private let primaryButton = GuideButton()
    private let copyButton = GuideButton()
    private let closeButton = GuideButton()
    private let messageTextView = GuideMessageTextView()

    private var isFinalStep: Bool { stepIndex + 1 == stepCount }
    private var primaryButtonWidth: CGFloat { stepCount > 1 ? 106 : 74 }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    init(frame: CGRect, step: GuideStep, stepIndex: Int, stepCount: Int, onAdvance: @escaping () -> Void, onClose: @escaping () -> Void) {
        self.step = step
        self.stepIndex = stepIndex
        self.stepCount = stepCount
        self.onAdvance = onAdvance
        self.onClose = onClose
        super.init(frame: frame)
        wantsLayer = true
        layer?.isOpaque = false

        let messageParagraph = NSMutableParagraphStyle()
        messageParagraph.lineBreakMode = .byWordWrapping
        messageParagraph.lineSpacing = 3
        messageTextView.string = step.message
        messageTextView.font = guideMessageFont
        messageTextView.textColor = GuidePalette.ink
        messageTextView.defaultParagraphStyle = messageParagraph
        messageTextView.drawsBackground = false
        messageTextView.isEditable = false
        messageTextView.isSelectable = true
        messageTextView.isRichText = false
        messageTextView.textContainerInset = .zero
        messageTextView.textContainer?.lineFragmentPadding = 0
        messageTextView.textContainer?.lineBreakMode = .byWordWrapping
        messageTextView.textContainer?.widthTracksTextView = true
        messageTextView.isHorizontallyResizable = false
        messageTextView.isVerticallyResizable = false
        messageTextView.setAccessibilityLabel("指引文本，可选择并复制")
        addSubview(messageTextView)

        primaryButton.title = isFinalStep ? "完成" : "下一步  →"
        primaryButton.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        primaryButton.contentTintColor = GuidePalette.ink
        primaryButton.isBordered = false
        primaryButton.wantsLayer = true
        primaryButton.layer?.backgroundColor = GuidePalette.paperDeep.cgColor
        primaryButton.layer?.borderColor = GuidePalette.ink.cgColor
        primaryButton.layer?.borderWidth = 1.5
        primaryButton.layer?.cornerRadius = 4
        primaryButton.target = self
        primaryButton.action = #selector(advance)
        primaryButton.setAccessibilityLabel(
            isFinalStep ? "完成并关闭指引" : "前往第 \(stepIndex + 2) 步，共 \(stepCount) 步"
        )
        addSubview(primaryButton)

        copyButton.title = "复制"
        copyButton.font = NSFont.systemFont(ofSize: 12, weight: .medium)
        copyButton.contentTintColor = GuidePalette.graphite
        copyButton.isBordered = false
        copyButton.target = self
        copyButton.action = #selector(copyMessage)
        copyButton.setAccessibilityLabel("复制指引文本")
        addSubview(copyButton)

        closeButton.title = "×"
        closeButton.font = NSFont.systemFont(ofSize: 20, weight: .regular)
        closeButton.contentTintColor = GuidePalette.graphite
        closeButton.isBordered = false
        closeButton.target = self
        closeButton.action = #selector(closeGuide)
        closeButton.setAccessibilityLabel("关闭指引")
        addSubview(closeButton)
    }

    required init?(coder: NSCoder) { nil }

    override func layout() {
        super.layout()
        primaryButton.frame = CGRect(
            x: bounds.width - primaryButtonWidth - 20,
            y: bounds.height - 49,
            width: primaryButtonWidth,
            height: 31
        )
        messageTextView.frame = CGRect(
            x: 20,
            y: 43,
            width: bounds.width - 40,
            height: bounds.height - 96
        )
        copyButton.frame = CGRect(x: bounds.width - 94, y: 10, width: 48, height: 26)
        closeButton.frame = CGRect(x: bounds.width - 40, y: 9, width: 28, height: 28)
    }

    @objc private func advance() { onAdvance() }
    @objc private func closeGuide() { onClose() }
    @objc private func copyMessage() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let copied = pasteboard.setString(step.message, forType: .string)
        copyButton.title = copied ? "已复制" : "失败"
        copyButton.setAccessibilityLabel(copied ? "指引文本已复制" : "复制指引文本失败")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.copyButton.title = "复制"
            self?.copyButton.setAccessibilityLabel("复制指引文本")
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let background = NSBezierPath(roundedRect: bounds.insetBy(dx: 3, dy: 3), xRadius: 8, yRadius: 8)

        context.saveGState()
        context.setShadow(offset: CGSize(width: 5, height: 5), blur: 0, color: GuidePalette.paperDeep.cgColor)
        GuidePalette.white.setFill()
        background.fill()
        context.restoreGState()

        GuidePalette.ink.setStroke()
        background.lineWidth = 1.5
        background.stroke()

        let actionLabel = guideActionLabel(for: step.action, direction: step.direction, shortcut: step.shortcut)
        let caption = stepCount > 1
            ? "SHOW ME  ·  \(actionLabel)  ·  \(stepIndex + 1) / \(stepCount)"
            : "SHOW ME  ·  \(actionLabel)"
        (caption as NSString).draw(in: CGRect(x: 20, y: 18, width: bounds.width - 118, height: 16), withAttributes: [
            .font: guideCaptionFont,
            .foregroundColor: GuidePalette.graphite
        ])

        if stepCount > 1 {
            let progress = String(format: "STEP %02d / %02d", stepIndex + 1, stepCount)
            (progress as NSString).draw(in: CGRect(
                x: 20,
                y: bounds.height - 41,
                width: bounds.width - primaryButtonWidth - 54,
                height: 20
            ), withAttributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium),
                .foregroundColor: GuidePalette.graphite
            ])
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let config: OverlayConfig
    private let startedAt = Date()
    private var currentStepIndex = 0
    private var overlayWindow: NSPanel?
    private var promptWindow: NSPanel?
    private var timer: Timer?
    private weak var overlayView: GuideOverlayView?

    init(config: OverlayConfig) {
        self.config = config
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let screenFrame = config.display.frame
        let localBounds = CGRect(origin: .zero, size: screenFrame.size)
        let firstStep = config.steps[0]
        let firstPromptRect = guidePromptRect(for: firstStep, in: localBounds)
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

        let view = GuideOverlayView(frame: localBounds, step: firstStep, promptRect: firstPromptRect)
        panel.contentView = view
        panel.orderFrontRegardless()

        overlayWindow = panel
        overlayView = view
        showStep(at: 0)

        timer = Timer(timeInterval: 1.0 / 30.0, target: self, selector: #selector(tick(_:)), userInfo: nil, repeats: true)
        if let timer {
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    private func showStep(at index: Int) {
        currentStepIndex = index
        let step = config.steps[index]
        let screenFrame = config.display.frame
        let localBounds = CGRect(origin: .zero, size: screenFrame.size)
        let promptRect = guidePromptRect(for: step, in: localBounds)
        overlayView?.show(step: step, promptRect: promptRect)

        promptWindow?.orderOut(nil)
        let globalPromptRect = CGRect(
            x: screenFrame.minX + promptRect.minX,
            y: screenFrame.maxY - promptRect.maxY,
            width: promptRect.width,
            height: promptRect.height
        )
        let panel = GuidePromptPanel(
            contentRect: globalPromptRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.ignoresMouseEvents = false
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.screenSaver.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .transient]
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isMovable = true
        panel.isMovableByWindowBackground = false
        panel.delegate = self

        let promptView = GuidePromptView(
            frame: CGRect(origin: .zero, size: promptRect.size),
            step: step,
            stepIndex: index,
            stepCount: config.steps.count,
            onAdvance: { [weak self] in self?.advance() },
            onClose: { [weak self] in self?.finish() }
        )
        panel.contentView = promptView
        promptWindow = panel
        panel.orderFrontRegardless()
    }

    func windowDidMove(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === promptWindow else { return }
        let screenFrame = config.display.frame
        let frame = window.frame
        let localPromptRect = CGRect(
            x: frame.minX - screenFrame.minX,
            y: screenFrame.maxY - frame.maxY,
            width: frame.width,
            height: frame.height
        )
        overlayView?.movePrompt(to: localPromptRect)
    }

    private func advance() {
        let nextIndex = currentStepIndex + 1
        if nextIndex < config.steps.count {
            showStep(at: nextIndex)
        } else {
            finish()
        }
    }

    private func finish() {
        timer?.invalidate()
        promptWindow?.orderOut(nil)
        overlayWindow?.orderOut(nil)
        NSApp.terminate(nil)
    }

    @objc @MainActor private func tick(_ timer: Timer) {
        overlayView?.needsDisplay = true
        if let timeout = config.timeout, Date().timeIntervalSince(startedAt) > timeout {
            finish()
        }
    }
}

func printDryRun(config: OverlayConfig) {
    var object: [String: Any] = [
        "screen": [
            "width": Int(config.display.frame.width),
            "height": Int(config.display.frame.height),
            "source": config.display.source
        ],
        "interactive": true,
        "steps": config.steps.map { step -> [String: Any] in
            var value: [String: Any] = [
                "point": [
                    "x": Int(step.target.point.x),
                    "y": Int(step.target.point.y)
                ],
                "message": step.message,
                "action": step.action.rawValue
            ]
            if step.action.requiresDirection {
                value["direction"] = step.direction.rawValue
            }
            if step.action == .shortcut, let shortcut = step.shortcut {
                value["shortcut"] = shortcut
            }
            if let rect = step.target.rect {
                value["rect"] = [
                    "x": Int(rect.minX),
                    "y": Int(rect.minY),
                    "width": Int(rect.width),
                    "height": Int(rect.height)
                ]
            }
            return value
        }
    ]

    if let timeout = config.timeout {
        object["timeout"] = timeout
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
        print("showme 0.5.0")
        exit(0)
    }

    let display = try selectedDisplay(from: options.screen)
    let steps = try resolveGuideSteps(options: options, display: display)
    let config = OverlayConfig(
        display: display,
        steps: steps,
        timeout: options.timeout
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
