// Claude Mascot for macOS: a small floating window that plays the mascot sprite sheets
// and reacts to Claude Code hook events written by claude-event.sh.
import AppKit
import ImageIO

let cellWidth = 192
let cellHeight = 208
// Sprite rows: 0 idle, 1/2 carry right/left, 5 failed, 6 waiting, 7 working, 8 celebrate.
let frameCounts: [Int: Int] = [0: 6, 1: 8, 2: 8, 5: 8, 6: 6, 7: 6, 8: 6]

struct Pet {
    let name: String
    let url: URL
}

let fileManager = FileManager.default
let environment = ProcessInfo.processInfo.environment
let eventRoot: URL = {
    if let custom = environment["CLAUDE_MASCOT_HOME"], !custom.isEmpty {
        return URL(fileURLWithPath: custom)
    }
    return fileManager.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/ClaudeMascot")
}()
let petsRoot = eventRoot.appendingPathComponent("pets")
let defaults = UserDefaults.standard

// Sounds: put celebrate, waiting or failed (.wav, .aiff, .mp3 or .m4a) in the sounds folder to use your own.
let systemSounds = ["celebrate": "Glass", "waiting": "Submarine", "failed": "Basso"]
var lastSound = Date.distantPast
var currentSound: NSSound?
@MainActor func playSound(_ state: String) {
    guard defaults.bool(forKey: "sound"), Date().timeIntervalSince(lastSound) > 1 else { return }
    lastSound = Date()
    let folder = eventRoot.appendingPathComponent("sounds")
    let custom = ["wav", "aiff", "mp3", "m4a"].map { folder.appendingPathComponent("\(state).\($0)") }
        .first { fileManager.fileExists(atPath: $0.path) }
    let sound = custom.flatMap { NSSound(contentsOf: $0, byReference: true) } ?? systemSounds[state].flatMap { NSSound(named: $0) }
    currentSound = sound
    sound?.play()
}

// Brings the window back if it ended up off screen, for example after a display was disconnected.
@MainActor func keepOnScreen(_ window: NSWindow) {
    let frame = window.frame
    if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(frame.insetBy(dx: 40, dy: 40)) }) { return }
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
    window.setFrameOrigin(NSPoint(x: screen.maxX - 210, y: screen.minY + 22))
}

func loadPets() -> [Pet] {
    let folders = (try? fileManager.contentsOfDirectory(at: petsRoot, includingPropertiesForKeys: nil)) ?? []
    var pets: [Pet] = []
    for folder in folders {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("pet.json")),
              let info = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let sheet = info["spritesheetPath"] as? String else { continue }
        let url = folder.appendingPathComponent(sheet)
        guard fileManager.fileExists(atPath: url.path) else { continue }
        pets.append(Pet(name: info["displayName"] as? String ?? folder.lastPathComponent, url: url))
    }
    return pets.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
}

final class PetWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class PetView: NSView {
    var atlas: CGImage?
    var row = 0
    var frameIndex = 0
    var dragging = false
    var mode = "idle"
    var modeUntil = Date.distantPast
    var burstRow = 8
    var burstUntil = Date.distantPast
    private var dragStart = NSPoint.zero
    private var windowStart = NSPoint.zero
    private var lastX: CGFloat = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.contentsGravity = .resize
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStart = NSEvent.mouseLocation
        windowStart = window?.frame.origin ?? .zero
        lastX = dragStart.x
        dragging = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragging else { return }
        let point = NSEvent.mouseLocation
        window?.setFrameOrigin(NSPoint(x: windowStart.x + point.x - dragStart.x,
                                       y: windowStart.y + point.y - dragStart.y))
        if point.x > lastX { row = 1 } else if point.x < lastX { row = 2 }
        lastX = point.x
    }

    override func mouseUp(with event: NSEvent) {
        dragging = false
        row = 0
        if let window = window {
            keepOnScreen(window)
            defaults.set(NSStringFromPoint(window.frame.origin), forKey: "origin")
        }
    }

    func setPet(_ pet: Pet) {
        guard let source = CGImageSourceCreateWithURL(pet.url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return }
        atlas = image
        frameIndex = 0
        defaults.set(pet.name, forKey: "pet")
    }

    func handle(state: String) {
        let now = Date()
        switch state {
        case "working": mode = "working"; modeUntil = now.addingTimeInterval(600)
        case "waiting": mode = "waiting"; modeUntil = now.addingTimeInterval(600); playSound("waiting")
        case "idle": mode = "idle"
        case "celebrate": mode = "idle"; burstRow = 8; burstUntil = now.addingTimeInterval(3); frameIndex = 0; playSound("celebrate")
        case "failed": mode = "idle"; burstRow = 5; burstUntil = now.addingTimeInterval(3); frameIndex = 0; playSound("failed")
        default: break
        }
    }

    func readEvents() {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        let files = ((try? fileManager.contentsOfDirectory(at: eventRoot, includingPropertiesForKeys: keys)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("event-") && $0.pathExtension == "json" }
            .map { ($0, (try? $0.resourceValues(forKeys: Set(keys)).contentModificationDate) ?? .distantPast) }
            .sorted { $0.1 < $1.1 }
        for (file, modified) in files {
            if Date().timeIntervalSince(modified) < 10,
               let data = try? Data(contentsOf: file),
               let event = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
               let state = event["state"] as? String {
                handle(state: state)
            }
            try? fileManager.removeItem(at: file)
        }
    }

    func tick() {
        readEvents()
        let now = Date()
        // A turn interrupted with Esc sends no Stop event, so working and waiting expire on their own.
        if mode != "idle" && now >= modeUntil { mode = "idle" }
        if !dragging {
            if now < burstUntil { row = burstRow }
            else if mode == "working" { row = 7 }
            else if mode == "waiting" { row = 6 }
            else { row = 0 }
        }
        frameIndex = (frameIndex + 1) % (frameCounts[row] ?? 6)
        let rect = CGRect(x: frameIndex * cellWidth, y: row * cellHeight, width: cellWidth, height: cellHeight)
        layer?.contents = atlas?.cropping(to: rect)
    }
}

// Usage bar under the mascot, fed by the Claude Code status line (claude-status.py writes usage.json).
let usageHeight: CGFloat = 70
final class UsageView: NSView {
    var rows: [(String, Double?)] = [] { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard !rows.isEmpty else { return }
        let rowHeight: CGFloat = 19
        let box = NSRect(x: 8, y: 0, width: bounds.width - 16, height: CGFloat(rows.count) * rowHeight + 8)
        NSColor(calibratedRed: 0.15, green: 0.14, blue: 0.13, alpha: 0.86).setFill()
        NSBezierPath(roundedRect: box, xRadius: 8, yRadius: 8).fill()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5),
            .foregroundColor: NSColor(calibratedWhite: 0.96, alpha: 1),
        ]
        for (index, row) in rows.enumerated() {
            let y = 3 + CGFloat(index) * rowHeight
            (row.0 as NSString).draw(at: NSPoint(x: 16, y: y), withAttributes: attributes)
            guard let percent = row.1 else { continue }
            let track = NSRect(x: 16, y: y + 14, width: bounds.width - 32, height: 4)
            NSColor(calibratedWhite: 1, alpha: 0.24).setFill()
            NSBezierPath(roundedRect: track, xRadius: 2, yRadius: 2).fill()
            let value = min(max(percent, 0), 100)
            let color = value >= 90 ? NSColor(calibratedRed: 0.90, green: 0.28, blue: 0.30, alpha: 1)
                : value >= 70 ? NSColor(calibratedRed: 0.94, green: 0.71, blue: 0.16, alpha: 1)
                : NSColor(calibratedRed: 0.85, green: 0.47, blue: 0.34, alpha: 1)
            color.setFill()
            var filled = track
            filled.size.width = track.width * CGFloat(value) / 100
            NSBezierPath(roundedRect: filled, xRadius: 2, yRadius: 2).fill()
        }
    }
}

func formatTokens(_ count: Double) -> String {
    if count >= 1_000_000 { return String(format: "%.1fM", count / 1_000_000) }
    if count >= 1000 { return String(format: "%.0fk", count / 1000) }
    return String(format: "%.0f", count)
}

func formatReset(_ epoch: Any?, _ format: String) -> String {
    guard let seconds = (epoch as? NSNumber)?.doubleValue else { return "" }
    let formatter = DateFormatter()
    formatter.dateFormat = format
    return " · sıfırlanma " + formatter.string(from: Date(timeIntervalSince1970: seconds))
}

func readUsage() -> [(String, Double?)] {
    let url = eventRoot.appendingPathComponent("usage.json")
    guard defaults.bool(forKey: "usage"),
          let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
          Date().timeIntervalSince(modified) < 12 * 3600, // usage from a session that ended long ago is not shown
          let data = try? Data(contentsOf: url),
          let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return [] }
    var rows: [(String, Double?)] = []
    let context = json["context_window"] as? [String: Any] ?? [:]
    if let used = (context["used_percentage"] as? NSNumber)?.doubleValue {
        var label = "Bağlam %\(Int(used.rounded()))"
        if let tokens = (context["total_input_tokens"] as? NSNumber)?.doubleValue,
           let size = (context["context_window_size"] as? NSNumber)?.doubleValue, tokens > 0, size > 0 {
            label += " · \(formatTokens(tokens)) / \(formatTokens(size))"
        }
        rows.append((label, used))
    }
    let limits = json["rate_limits"] as? [String: Any] ?? [:]
    let five = limits["five_hour"] as? [String: Any] ?? [:]
    let week = limits["seven_day"] as? [String: Any] ?? [:]
    if let used = (five["used_percentage"] as? NSNumber)?.doubleValue {
        rows.append(("5 saat %\(Int(used.rounded()))" + formatReset(five["resets_at"], "HH:mm"), used))
    }
    if let used = (week["used_percentage"] as? NSNumber)?.doubleValue {
        rows.append(("Hafta %\(Int(used.rounded()))" + formatReset(week["resets_at"], "EEE HH:mm"), used))
    }
    // API key and other plans have no plan limits; the session cost is shown instead.
    if five.isEmpty && week.isEmpty,
       let cost = ((json["cost"] as? [String: Any])?["total_cost_usd"] as? NSNumber)?.doubleValue {
        rows.append((String(format: "Oturum maliyeti $%.2f", cost), nil))
    }
    return rows
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: PetWindow!
    var view: PetView!
    var usageView: UsageView!
    var ticks = 0
    var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        try? fileManager.createDirectory(at: eventRoot, withIntermediateDirectories: true)
        let pets = loadPets()
        if pets.isEmpty {
            let alert = NSAlert()
            alert.messageText = "Run Install-Mac.command in the claude-mascot folder first."
            alert.informativeText = "Önce claude-mascot klasöründeki Install-Mac.command dosyasını çalıştır."
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 800, height: 600)
        let frame = NSRect(x: screen.maxX - 210, y: screen.minY + 22, width: CGFloat(cellWidth), height: CGFloat(cellHeight) + usageHeight)
        window = PetWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = defaults.bool(forKey: "topmost") ? .floating : .normal
        if let saved = defaults.string(forKey: "origin") { window.setFrameOrigin(NSPointFromString(saved)) }
        keepOnScreen(window)
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        let container = NSView(frame: NSRect(origin: .zero, size: frame.size))
        view = PetView(frame: NSRect(x: 0, y: usageHeight, width: CGFloat(cellWidth), height: CGFloat(cellHeight)))
        usageView = UsageView(frame: NSRect(x: 0, y: 0, width: CGFloat(cellWidth), height: usageHeight))
        container.addSubview(view)
        container.addSubview(usageView)
        window.contentView = container

        let menu = NSMenu()
        for pet in pets {
            let item = NSMenuItem(title: pet.name, action: #selector(choosePet(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = pet.url
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let sound = NSMenuItem(title: "Sound / Ses", action: #selector(toggleSound(_:)), keyEquivalent: "")
        sound.target = self
        sound.state = defaults.bool(forKey: "sound") ? .on : .off
        menu.addItem(sound)
        let top = NSMenuItem(title: "Always on top / Hep üstte", action: #selector(toggleTopmost(_:)), keyEquivalent: "")
        top.target = self
        top.state = defaults.bool(forKey: "topmost") ? .on : .off
        menu.addItem(top)
        let usage = NSMenuItem(title: "Usage bar / Kullanım çubuğu", action: #selector(toggleUsage(_:)), keyEquivalent: "")
        usage.target = self
        usage.state = defaults.bool(forKey: "usage") ? .on : .off
        menu.addItem(usage)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit / Kapat", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
        view.menu = menu

        let saved = defaults.string(forKey: "pet")
        view.setPet(pets.first { $0.name == saved } ?? pets[0])
        view.tick()
        window.orderFrontRegardless()

        let timer = Timer(timeInterval: 0.12, target: self, selector: #selector(onTick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc func onTick() {
        view.tick()
        ticks += 1
        if ticks % 8 == 1 { usageView.rows = readUsage() }
    }

    @objc func toggleUsage(_ sender: NSMenuItem) {
        defaults.set(sender.state != .on, forKey: "usage")
        sender.state = defaults.bool(forKey: "usage") ? .on : .off
        usageView.rows = readUsage()
    }

    @objc func screensChanged() { keepOnScreen(window) }

    @objc func toggleSound(_ sender: NSMenuItem) {
        defaults.set(sender.state != .on, forKey: "sound")
        sender.state = defaults.bool(forKey: "sound") ? .on : .off
        playSound("celebrate")
    }

    @objc func toggleTopmost(_ sender: NSMenuItem) {
        defaults.set(sender.state != .on, forKey: "topmost")
        sender.state = defaults.bool(forKey: "topmost") ? .on : .off
        window.level = defaults.bool(forKey: "topmost") ? .floating : .normal
    }

    @objc func choosePet(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        view.setPet(Pet(name: sender.title, url: url))
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

defaults.register(defaults: ["sound": true, "topmost": true, "usage": true])
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
