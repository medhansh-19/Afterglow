import AppKit
import SwiftUI
import AfterglowCore

@main struct ClockChecks {
  @MainActor static func main() throws {
    let suite = "Afterglow.ClockChecks." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let value = ClockAppearance(style: "Classic", color: "#4AD9F7", followsLyrics: false,
      format: "24-hour", showsSeconds: true, showsDate: true, scale: 1.2)
    ClockPreferences.write(value, to: defaults)
    precondition(ClockPreferences.read(from: UserDefaults(suiteName: suite)!) == value)
    print("PASS clock preferences persist style, independent color, format, visibility details and size")
    guard CommandLine.arguments.count > 1 else { return }
    _ = NSApplication.shared
    let date = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 12, minute: 30, second: 45))!
    let view = VStack(spacing: 20) {
      Text("Afterglow · Your clock").font(.system(size: 22, weight: .medium))
      LazyVGrid(columns: Array(repeating: GridItem(.fixed(240)), count: 3), spacing: 20) {
        ForEach(ClockStyle.allCases) { style in
          VStack(spacing: 8) {
            ClockFace(date: date, style: style, color: Theme.amber, format: "12-hour", seconds: false, showDate: true)
            Text(style.rawValue).font(.caption).foregroundStyle(.secondary)
          }.frame(width: 240, height: 140).background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        }
      }
    }.padding(24).frame(width: 800, height: 540).background(Color(white: 0.07))
      .foregroundStyle(.white).environment(\.colorScheme, .dark)
    let host = NSHostingView(rootView: view)
    host.frame = NSRect(x: 0, y: 0, width: 800, height: 540)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = host; window.orderBack(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
    host.layoutSubtreeIfNeeded()
    let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
  }
}
