// Drives one process's window through the macOS Accessibility API: the same
// AccessKit tree (element keys = AXIdentifier) that strobe's benches use.
// Never touches another process: every call is scoped to the pid given, and
// key events go to that pid with CGEvent.postToPid, never to the focused app.
//
//   ax tree  <pid> [depth]               window subtree: role, key, title, value
//   ax texts <pid>                       every visible text value, one per line
//   ax find  <pid> <match> [timeout s]   exit 0 once an element matches
//   ax gone  <pid> <match> [timeout s]   exit 0 once nothing matches
//   ax press <pid> <match> [timeout s]   wait for the element, then AXPress it
//   ax set   <pid> <match> <value>       set a text field's AXValue
//   ax keys  <pid> <combo>               e.g. cmd+shift+g, return, escape
//   ax appmenu <pid>                     the app menu's item titles (Quit …)
//
// <match> is `key=<AXIdentifier>`, `title=<AXTitle>`, `text=<substring of a
// title or value>`, or a bare string (key or exact title). `<a> >> <b>`
// matches <b> only inside the first element matching <a>, for example
// `key=all-view >> text=Verify import`.
// Exit codes: 0 ok, 1 not found / timed out, 2 usage, 3 not trusted.
import ApplicationServices
import Foundation

func attr(_ e: AXUIElement, _ a: String) -> AnyObject? {
    var v: AnyObject?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func str(_ e: AXUIElement, _ a: String) -> String { (attr(e, a) as? String) ?? "" }
func value(_ e: AXUIElement) -> String {
    guard let v = attr(e, kAXValueAttribute) else { return "" }
    if let s = v as? String { return s }
    return "\(v)"
}
func children(_ e: AXUIElement) -> [AXUIElement] {
    (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? []
}
func clean(_ s: String) -> String { s.replacingOccurrences(of: "\n", with: "⏎") }

// Windows only: the menu bar holds the system's Apple menu (recent files,
// account name), which must never land in evidence.
func windows(_ pid: pid_t) -> [AXUIElement] {
    children(AXUIElementCreateApplication(pid)).filter { str($0, kAXRoleAttribute) != "AXMenuBar" }
}

func walk(_ e: AXUIElement, _ depth: Int = 0, _ visit: (AXUIElement, Int) -> Void) {
    if depth > 60 { return }
    visit(e, depth)
    for c in children(e) { walk(c, depth + 1, visit) }
}

func matches(_ e: AXUIElement, _ m: String) -> Bool {
    let key = str(e, "AXIdentifier"), title = str(e, kAXTitleAttribute)
    if m.hasPrefix("key=") { return key == String(m.dropFirst(4)) }
    if m.hasPrefix("title=") { return title == String(m.dropFirst(6)) }
    if m.hasPrefix("text=") {
        let t = String(m.dropFirst(5))
        return title.contains(t) || value(e).contains(t) || str(e, kAXDescriptionAttribute).contains(t)
    }
    return key == m || title == m
}

func firstIn(_ roots: [AXUIElement], _ m: String) -> AXUIElement? {
    var found: AXUIElement?
    for r in roots {
        walk(r) { e, _ in if found == nil && matches(e, m) { found = e } }
        if found != nil { break }
    }
    return found
}

// `a >> b` matches b only inside the first element matching a.
func first(_ pid: pid_t, _ m: String) -> AXUIElement? {
    var roots = windows(pid)
    let parts = m.components(separatedBy: " >> ")
    for (i, part) in parts.enumerated() {
        guard let hit = firstIn(roots, part) else { return nil }
        if i == parts.count - 1 { return hit }
        roots = children(hit)
    }
    return nil
}

func poll(_ timeout: Double, _ check: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(timeout)
    repeat {
        if check() { return true }
        Thread.sleep(forTimeInterval: 0.2)
    } while Date() < end
    return check()
}

let keyCodes: [String: CGKeyCode] = [
    "return": 36, "tab": 48, "space": 49, "delete": 51, "escape": 53,
    "a": 0, "g": 5, "o": 31, "v": 9, "down": 125, "up": 126,
]
func postKeys(_ pid: pid_t, _ combo: String) -> Bool {
    var flags: CGEventFlags = []
    var code: CGKeyCode?
    for part in combo.lowercased().split(separator: "+") {
        switch part {
        case "cmd": flags.insert(.maskCommand)
        case "shift": flags.insert(.maskShift)
        case "alt", "option": flags.insert(.maskAlternate)
        case "ctrl": flags.insert(.maskControl)
        default: code = keyCodes[String(part)]
        }
    }
    guard let code, let src = CGEventSource(stateID: .privateState) else { return false }
    for down in [true, false] {
        guard let ev = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down) else { return false }
        ev.flags = flags
        ev.postToPid(pid)
        Thread.sleep(forTimeInterval: 0.05)
    }
    return true
}

let args = CommandLine.arguments
func usage() -> Never {
    FileHandle.standardError.write("usage: ax tree|texts|find|gone|press|set|keys <pid> …\n".data(using: .utf8)!)
    exit(2)
}
guard args.count >= 3, let pid = pid_t(args[2]) else { usage() }
guard AXIsProcessTrusted() else {
    FileHandle.standardError.write("ax: this terminal lacks Accessibility permission\n".data(using: .utf8)!)
    exit(3)
}
let timeout = { (i: Int) in args.count > i ? Double(args[i]) ?? 10 : 10 }

switch args[1] {
case "tree":
    let maxDepth = args.count > 3 ? Int(args[3]) ?? 60 : 60
    for w in windows(pid) {
        walk(w) { e, d in
            guard d <= maxDepth else { return }
            let role = str(e, kAXRoleAttribute), key = str(e, "AXIdentifier")
            let title = str(e, kAXTitleAttribute), v = value(e)
            if key.isEmpty && title.isEmpty && v.isEmpty && role == "AXGroup" { return }
            var line = String(repeating: "  ", count: d) + role
            if !key.isEmpty { line += " key=\(key)" }
            if !title.isEmpty { line += " title=\"\(clean(title))\"" }
            if !v.isEmpty { line += " value=\"\(clean(String(v.prefix(160))))\"" }
            print(line)
        }
    }
case "texts":
    for w in windows(pid) {
        walk(w) { e, _ in
            for t in [str(e, kAXTitleAttribute), value(e)] where !t.isEmpty { print(clean(t)) }
        }
    }
case "find":
    guard args.count >= 4 else { usage() }
    exit(poll(timeout(4)) { first(pid, args[3]) != nil } ? 0 : 1)
case "gone":
    guard args.count >= 4 else { usage() }
    exit(poll(timeout(4)) { first(pid, args[3]) == nil } ? 0 : 1)
case "press":
    guard args.count >= 4 else { usage() }
    var target: AXUIElement?
    guard poll(timeout(4), { target = first(pid, args[3]); return target != nil }), let target else {
        FileHandle.standardError.write("ax: no element matches \(args[3])\n".data(using: .utf8)!)
        exit(1)
    }
    let result = AXUIElementPerformAction(target, kAXPressAction as CFString)
    if result != .success {
        FileHandle.standardError.write("ax: AXPress failed (\(result.rawValue))\n".data(using: .utf8)!)
        exit(1)
    }
case "set":
    guard args.count >= 5, let target = first(pid, args[3]) else { usage() }
    exit(AXUIElementSetAttributeValue(target, kAXValueAttribute as CFString, args[4] as CFString) == .success ? 0 : 1)
case "appmenu":
    // Only the app's own menu (the menu bar's second item), never the Apple menu.
    let bar = children(AXUIElementCreateApplication(pid)).first { str($0, kAXRoleAttribute) == "AXMenuBar" }
    let items = bar.map(children) ?? []
    guard items.count > 1 else { exit(1) }
    for menu in children(items[1]) {
        for item in children(menu) where !str(item, kAXTitleAttribute).isEmpty {
            print(str(item, kAXTitleAttribute))
        }
    }
case "keys":
    guard args.count >= 4 else { usage() }
    exit(postKeys(pid, args[3]) ? 0 : 2)
default:
    usage()
}
