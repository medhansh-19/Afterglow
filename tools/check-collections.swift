import AppKit
import SwiftUI
import AfterglowCore

@main struct CollectionChecks {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let collections = SongCollections(folder: root)
    let track = Demo.track
    let first = collections.library.collections[0]
    collections.setMembership(true, track: track, collection: first)
    collections.setColor("#74CFDF", for: first.id)
    let reloaded = SongCollections(folder: root)
    precondition(reloaded.library == collections.library, "collections restore from disk")
    precondition(!collections.rename(first.id, to: "Favorites"), "duplicate names rejected")
    precondition(collections.rename(first.id, to: "Late nights"), "rename saves")
    let fresh = SongCollections(folder: root)
    precondition(fresh.library.collections[0].name == "Late nights")
    precondition(fresh.library.color(for: track) == "#74CFDF")
    print("PASS membership, collection color and rename persist across launches; invalid names preserve data")

    // Regression: Appearance must show Amber when the global color is Album cover.
    let colorLibrary = SongCollections(folder: root.appendingPathComponent("color-regression"))
    let secondTrack = Track(title: "Another song", artist: "Another artist", album: "Album", duration: 180)
    let collectionID = colorLibrary.library.collections[0].id
    _ = colorLibrary.update("Fixture") {
      $0.setMembership(true, track: track, collectionID: collectionID)
      $0.setMembership(true, track: secondTrack, collectionID: collectionID)
      $0.collections[0].lyricColor = Tint.amber.rawValue
    }
    let suite = "Afterglow.SceneColorChecks." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    defaults.set(Tint.album.rawValue, forKey: "afterglow.tint")
    let appearanceFolder = root.appendingPathComponent("scene-color")
    let songAppearance = WallpaperAppearance(defaults: defaults, folder: appearanceFolder)
    let fallback = Binding(get: { defaults.string(forKey: "afterglow.tint") ?? Tint.album.rawValue },
                           set: { defaults.set($0, forKey: "afterglow.tint") })
    func selection(_ appearance: WallpaperAppearance, for recording: Track?) -> Binding<String> {
      appearance.colorSelection(for: recording, collectionColor: colorLibrary.library.color(for: recording),
                                fallback: fallback)
    }
    songAppearance.activateScene(for: track)
    precondition(selection(songAppearance, for: track).wrappedValue == "Amber")
    selection(songAppearance, for: track).wrappedValue = "#74CFDF"
    precondition(selection(songAppearance, for: track).wrappedValue == "#74CFDF")
    precondition(colorLibrary.library.color(for: track) == "Amber")
    songAppearance.saveScene()
    precondition(songAppearance.hasScene)
    songAppearance.activateScene(for: secondTrack)
    precondition(selection(songAppearance, for: secondTrack).wrappedValue == "Amber")
    precondition(fallback.wrappedValue == Tint.album.rawValue)
    songAppearance.activateScene(for: track)
    precondition(selection(songAppearance, for: track).wrappedValue == "#74CFDF")
    selection(songAppearance, for: track).wrappedValue = "Violet"
    songAppearance.saveScene()
    let reopened = WallpaperAppearance(defaults: defaults, folder: appearanceFolder)
    reopened.activateScene(for: track)
    precondition(selection(reopened, for: track).wrappedValue == "Violet")
    colorLibrary.setColor("Blue", for: collectionID)
    precondition(selection(reopened, for: track).wrappedValue == "Violet")
    reopened.removeScene()
    precondition(selection(reopened, for: track).wrappedValue == "Blue")
    precondition(selection(reopened, for: nil).wrappedValue == Tint.album.rawValue)
    precondition(SongCollections(folder: root.appendingPathComponent("color-regression")).library.color(for: track) == "Blue")
    print("PASS song color previews, saves independently of collections, survives relaunch, and returns to inheritance after removal")

    // A file in place of the storage directory forces a real save failure.
    let blockedPath = root.appendingPathComponent("blocked")
    try Data("blocked".utf8).write(to: blockedPath)
    let blocked = SongCollections(folder: blockedPath)
    let previous = blocked.library
    precondition(blocked.create("Unsavable") == nil)
    precondition(blocked.library == previous && blocked.error != nil, "failed save never reports success")
    print("PASS disk write failure preserves the last committed library")

    let corruptedRoot = root.appendingPathComponent("corrupt")
    try FileManager.default.createDirectory(at: corruptedRoot, withIntermediateDirectories: true)
    let corruptURL = corruptedRoot.appendingPathComponent("library.json")
    let corruptData = Data("broken saved file".utf8)
    try corruptData.write(to: corruptURL)
    let corrupt = SongCollections(folder: corruptedRoot)
    precondition(corrupt.create("Do not overwrite") == nil)
    let preserved = try Data(contentsOf: corruptURL)
    precondition(preserved == corruptData, "unreadable saves remain recoverable")
    print("PASS unreadable library is preserved instead of overwritten")

    guard CommandLine.arguments.count > 1 else { return }
    let output = URL(fileURLWithPath: CommandLine.arguments[1])
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
    let model = DisplayModel()
    model.demo()
    try render(SongCollectionsView(model: model, collections: fresh, presented: .constant(.collections)),
      size: NSSize(width: 800, height: 700), to: output.appendingPathComponent("collections.png"))
    let empty = SongCollections(folder: root.appendingPathComponent("empty"))
    _ = empty.update("All collections removed.") { $0.collections = [] }
    try render(SongCollectionsView(model: DisplayModel(), collections: empty, presented: .constant(.collections)),
      size: NSSize(width: 800, height: 700), to: output.appendingPathComponent("collections-empty.png"))

    let appearanceDefaults = UserDefaults(suiteName: "Afterglow.CollectionColorChecks." + UUID().uuidString)!
    let appearance = WallpaperAppearance(defaults: appearanceDefaults, folder: root.appendingPathComponent("appearance"))
    try render(WallpaperSettings(collections: colorLibrary, appearance: appearance, model: model,
      beats: BeatCapture(), source: nil, albumImage: nil, artworkStatus: "No album cover in this test.",
      tint: Tint.amber.color, presented: .constant(.wallpaper)),
      size: NSSize(width: 800, height: 700), to: output.appendingPathComponent("appearance-collection-amber.png"))

    let lines = ["We carry the light back home", "Through every night we find our way",
      "A different verse in between", "We carry the light back home", "Through every night we find our way"]
      .enumerated().map { LyricLine(time: Double($0.offset) * 5, text: $0.element, end: Double($0.offset + 1) * 5) }
    let memory = ChorusMemory(lines: lines)
    for (name, time) in [("chorus-first", 2.0), ("chorus-return", 17.0), ("chorus-backward-seek", 2.0)] {
      let graph = Constellation(lines: lines, position: time, duration: 25, tint: Tint.rose.color,
        reduceMotion: true, estimatedWords: true, beatFrame: .silent, liveBeats: false,
        playing: false, chorusMemory: memory)
        .frame(width: 640, height: 300).background(Theme.background)
      try render(graph, size: NSSize(width: 640, height: 300), to: output.appendingPathComponent(name + ".png"))
    }
    let firstImage = try Data(contentsOf: output.appendingPathComponent("chorus-first.png"))
    let returningImage = try Data(contentsOf: output.appendingPathComponent("chorus-return.png"))
    let soughtImage = try Data(contentsOf: output.appendingPathComponent("chorus-backward-seek.png"))
    precondition(firstImage == returningImage,
      "returning chorus renders the same geometry and word emphasis at the same relative time")
    precondition(firstImage == soughtImage,
      "backward seek restores the same rendering")
    print("PASS first chorus, returning chorus and backward seek render identical images")
  }

  @MainActor static func render<V: View>(_ view: V, size: NSSize, to url: URL) throws {
    let host = NSHostingView(rootView: view.environment(\.colorScheme, .dark).transaction { $0.animation = nil; $0.disablesAnimations = true })
    host.frame = NSRect(origin: .zero, size: size)
    let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
    window.contentView = host; window.orderBack(nil)
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
    host.layoutSubtreeIfNeeded()
    let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: bitmap)
    try bitmap.representation(using: .png, properties: [:])!.write(to: url)
    window.close()
  }
}
