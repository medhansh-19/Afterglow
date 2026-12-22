import AppKit
import SwiftUI

let settingsPanelSize = CGSize(width: 800, height: 700)

/// An independent auxiliary panel leaves the display's desktop/full-screen Space intact.
struct AppearancePanel<Content: View>: NSViewRepresentable {
  var title = "Afterglow · Appearance"
  var size = settingsPanelSize
  @Binding var isPresented: Bool
  @ViewBuilder var content: () -> Content

  func makeCoordinator() -> Coordinator { Coordinator(title: title, size: size, isPresented: $isPresented) }
  func makeNSView(context: Context) -> NSView { NSView() }
  func updateNSView(_ view: NSView, context: Context) {
    context.coordinator.isPresented = $isPresented
    if isPresented {
      context.coordinator.show(content())
    } else {
      context.coordinator.hide()
    }
  }

  static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
    coordinator.panel.orderOut(nil)
  }

  @MainActor final class Coordinator: NSObject, NSWindowDelegate {
    var isPresented: Binding<Bool>
    let panel: NSPanel
    init(title: String, size: CGSize, isPresented: Binding<Bool>) {
      self.isPresented = isPresented
      panel = NSPanel(contentRect: CGRect(origin: .zero, size: size),
        styleMask: [.titled, .closable, .utilityWindow], backing: .buffered, defer: false)
      super.init()
      panel.title = title
      panel.isReleasedWhenClosed = false
      panel.level = .floating
      panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
      panel.hidesOnDeactivate = false
      panel.delegate = self
    }
    func show(_ content: Content) {
      if let host = panel.contentView as? NSHostingView<Content> {
        host.rootView = content
      } else {
        panel.contentView = NSHostingView(rootView: content)
      }
      if !panel.isVisible {
        panel.center()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
      }
    }
    func hide() {
      panel.orderOut(nil)
      panel.contentView = nil
    }
    func windowWillClose(_ notification: Notification) { isPresented.wrappedValue = false }
  }
}
