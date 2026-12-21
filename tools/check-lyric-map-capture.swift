// Compile with the app's capture/graph views and the corresponding AfterglowCore objects.
import AfterglowCore
import AppKit
import SwiftUI

@main struct MapCaptureChecks {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    precondition(ScreenshotCompanion.screenshotKey(20, flags: [.maskCommand, .maskShift], repeating: false))
    precondition(ScreenshotCompanion.screenshotKey(21, flags: [.maskCommand, .maskShift, .maskControl], repeating: false))
    precondition(!ScreenshotCompanion.screenshotKey(21, flags: [.maskCommand], repeating: false))
    precondition(!ScreenshotCompanion.screenshotKey(21, flags: [.maskCommand, .maskShift, .maskAlternate], repeating: false))
    precondition(!ScreenshotCompanion.screenshotKey(20, flags: [.maskCommand, .maskShift], repeating: true))
    let panels = DisplayPanels()
    let track = Track(title: "An exact moment · 夜空", artist: "Afterglow demo", album: "Night", duration: 90)
    let lines = [LyricLine(time: 0, text: "When the night turns quiet stars return")]
    let graph = Constellation(lines: lines, position: 3, duration: 90, tint: Theme.rose,
      reduceMotion: true, estimatedWords: true, beatFrame: .silent, liveBeats: false, playing: false)
      .frame(width: 700, height: 300)
      .background(LyricMapCaptureAnchor(panels: panels, track: track))
    let host = NSHostingView(rootView: graph.padding(30).background(Theme.background))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 360),
      styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = host
    window.orderBack(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    host.layoutSubtreeIfNeeded()
    guard let capture = panels.captureLyricMap?(), let bitmap = NSBitmapImageRep(data: capture.png) else {
      fatalError("FAIL capture rendered lyric graph")
    }
    precondition(capture.title == track.title)
    precondition(bitmap.pixelsWide >= 700 && bitmap.pixelsHigh > 300)
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    try capture.png.write(to: output)
    window.close()
    print("PASS exact graph capture with immutable song metadata and branded PNG: \(bitmap.pixelsWide)×\(bitmap.pixelsHigh)")
  }
}
