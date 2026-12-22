import AppKit
import SwiftUI

@main struct AppearancePanelChecks {
  @MainActor static func main() {
    _ = NSApplication.shared
    var presented = true
    let appearance = AppearancePanel(isPresented: Binding(
      get: { presented }, set: { presented = $0 })) { Text("Appearance regression check") }
    let presenter = appearance.makeCoordinator()
    let display = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 850, height: 650),
      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    display.isReleasedWhenClosed = false
    let mode = DesktopMode()
    mode.attach(display)
    mode.toggle()
    let frame = display.frame
    let level = display.level
    let behavior = display.collectionBehavior
    defer {
      presenter.panel.orderOut(nil)
      mode.restore(activate: false)
      display.close()
    }
    var count = 0
    func check(_ condition: Bool, _ name: String) {
      precondition(condition, name)
      count += 1
      print("PASS \(name)")
    }
    presenter.show(Text("Appearance regression check"))
    check(presenter.panel.isVisible, "appearance panel opens independently")
    check(mode.isEnabled, "opening appearance preserves desktop mode")
    check(display.frame == frame && display.level == level && display.collectionBehavior == behavior,
      "opening appearance preserves display geometry, layer and Spaces")
    check(display.ignoresMouseEvents, "desktop display stays click-through while editing appearance")
    check(presenter.panel.collectionBehavior.contains(.fullScreenAuxiliary),
      "appearance can appear alongside a full-screen display")
    check(presenter.panel.collectionBehavior.contains(.canJoinAllSpaces),
      "appearance can open in the active Space")
    presenter.show(Text("Updated appearance"))
    check(mode.isEnabled && display.frame == frame, "updating appearance keeps desktop mode intact")
    presenter.panel.close()
    check(!presented, "native close clears presentation state")
    check(mode.isEnabled && display.level == level, "closing appearance keeps desktop mode intact")
    print("ALL \(count) APPEARANCE PANEL CHECKS PASSED")
  }
}
