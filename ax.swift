// Finds text in the windows of a program, and turns the mouse wheel.
//   ax find PROGRAM TEXT   prints the middle of the first button with this text
//   ax tree PROGRAM        prints all texts and buttons
//   ax wheel LINES         turns the wheel at the place of the mouse
import AppKit
import ApplicationServices

let words = CommandLine.arguments
func value(_ item: AXUIElement, _ name: String) -> AnyObject? {
    var found: AnyObject?
    return AXUIElementCopyAttributeValue(item, name as CFString, &found) == .success ? found : nil
}
func middle(_ item: AXUIElement) -> CGPoint? {
    guard let place = value(item, "AXPosition"), let size = value(item, "AXSize") else { return nil }
    var point = CGPoint.zero, area = CGSize.zero
    AXValueGetValue(place as! AXValue, .cgPoint, &point)
    AXValueGetValue(size as! AXValue, .cgSize, &area)
    return CGPoint(x: point.x + area.width / 2, y: point.y + area.height / 2)
}
func visit(_ item: AXUIElement, _ depth: Int, _ action: (String, String, AXUIElement) -> Void) {
    if depth > 40 { return }
    let role = value(item, "AXRole") as? String ?? ""
    let text = ["AXTitle", "AXDescription", "AXValue", "AXIdentifier"].compactMap { value(item, $0) as? String }.filter { !$0.isEmpty }.joined(separator: " | ")
    action(role, text, item)
    for child in value(item, "AXChildren") as? [AXUIElement] ?? [] { visit(child, depth + 1, action) }
}
if words[1] == "wheel" {
    let lines = Int32(words[2])!
    for _ in 0..<abs(lines) {
        CGEvent(scrollWheelEvent2Source: nil, units: .line, wheelCount: 1, wheel1: lines.signum() * 5, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
        usleep(30000)
    }
    exit(0)
}
let programs = NSWorkspace.shared.runningApplications.filter { $0.localizedName == words[2] || $0.executableURL?.lastPathComponent == words[2] }
if programs.isEmpty { print("\(words[2]) does not run"); exit(1) }
var answer: CGPoint?
for program in programs {
    visit(AXUIElementCreateApplication(program.processIdentifier), 0) { role, text, item in
        if words[1] == "tree" {
            if !text.isEmpty && role != "AXMenuItem" && role != "AXMenuBarItem" && role != "AXMenu" { print(role, text.prefix(160), middle(item).map { "\(Int($0.x)),\(Int($0.y))" } ?? "") }
        } else if role == "AXButton" && text.contains(words[3]) && answer == nil { answer = middle(item) }
    }
}
if words[1] == "find" {
    guard let point = answer else { print("no button with \(words[3])"); exit(1) }
    print("\(Int(point.x)),\(Int(point.y))")
}
