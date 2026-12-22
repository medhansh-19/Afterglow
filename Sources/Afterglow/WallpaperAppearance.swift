import AfterglowCore
import CryptoKit
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class WallpaperAppearance: ObservableObject {
  @Published private(set) var image: NSImage?
  @Published private(set) var loading = false
  @Published private(set) var error: String?
  private var task: Task<Void, Never>?
  private var generation = 0
  @Published private(set) var sceneTrack: Track?
  @Published private var sceneTint: String?
  @Published private(set) var hasScene = false
  @Published private(set) var sceneMessage: String?
  private var baseline: SongAppearance?
  private var sceneStartingAppearance: SongAppearance?
  private var imageData: Data?
  private let store: SongKeepsakeStore
  private let defaults: UserDefaults
  private let imageURL: URL
  private func sceneKey(_ track: Track) -> String {
    SHA256.hash(data: Data(RecordingIdentity.key(track).utf8)).map { String(format: "%02x", $0) }.joined()
  }

  func colorSelection(for track: Track?, collectionColor: String?, fallback: Binding<String>) -> Binding<String> {
    Binding(get: {
      if let track, track == self.sceneTrack, let sceneTint = self.sceneTint { return sceneTint }
      return collectionColor ?? fallback.wrappedValue
    }, set: { value in
      if let track {
        guard track == self.sceneTrack else { return }
        self.sceneTint = value
        self.sceneMessage = nil
      } else {
        fallback.wrappedValue = value
      }
    })
  }

  func hasSceneChanges(collectionColor: String?, clockAppearance: ClockAppearance? = nil) -> Bool {
    guard var starting = sceneStartingAppearance else { return false }
    var current = snapshot(clockAppearance: clockAppearance)
    starting.tint = collectionColor ?? starting.tint
    current.tint = sceneTint ?? collectionColor ?? current.tint
    return current != starting
  }

  private func snapshot(clockAppearance: ClockAppearance? = nil) -> SongAppearance {
    let d = defaults
    return SongAppearance(tint: d.string(forKey: "afterglow.tint") ?? Tint.album.rawValue,
      opacity: d.object(forKey: "afterglow.backgroundOpacity") as? Double ?? 0.15,
      marker: d.string(forKey: "afterglow.marker") ?? LyricMarker.diamond.rawValue,
      emoji: d.string(forKey: "afterglow.markerEmoji") ?? "✨",
      clock: d.object(forKey: "afterglow.clock") as? Bool ?? true,
      motion: d.object(forKey: "afterglow.motion") as? Bool ?? true,
      estimatedWords: d.object(forKey: WordTimingPreferences.key) as? Bool ?? WordTimingPreferences.defaultEstimate,
      wallpaper: imageData, clockAppearance: clockAppearance ?? ClockPreferences.read(from: d),
      lyricLayout: d.string(forKey: LyricLayoutMode.key) ?? LyricLayoutMode.classic.rawValue)
  }
  private func apply(_ value: SongAppearance) {
    let d = defaults
    d.set(value.tint, forKey: "afterglow.tint")
    d.set(value.opacity, forKey: "afterglow.backgroundOpacity")
    d.set(value.lyricLayout ?? LyricLayoutMode.classic.rawValue, forKey: LyricLayoutMode.key)
    d.set(value.marker, forKey: "afterglow.marker")
    d.set(value.emoji, forKey: "afterglow.markerEmoji")
    d.set(value.clock, forKey: "afterglow.clock")
    ClockPreferences.write(value.clockAppearance ?? ClockAppearance(), to: d)
    d.set(value.motion, forKey: "afterglow.motion")
    d.set(value.estimatedWords, forKey: WordTimingPreferences.key)
    imageData = value.wallpaper
    image = value.wallpaper.flatMap(NSImage.init(data:))
  }
  func activateScene(for track: Track?) {
    guard track != sceneTrack else { return }
    generation += 1
    task?.cancel(); loading = false
    sceneMessage = nil
    sceneTint = nil
    if let baseline { apply(baseline) }
    baseline = nil
    sceneStartingAppearance = track == nil ? nil : snapshot()
    sceneTrack = track
    hasScene = false
    if let track, let saved = store.read(SongAppearance.self, name: sceneKey(track)) {
      let original = snapshot()
      do {
        // Recover global preferences after a crash or quit while a scene is active.
        try store.write(original, name: "default")
        baseline = original
        apply(saved)
        if saved.overridesCollectionColor == true { sceneTint = saved.tint }
        hasScene = true
      } catch { sceneMessage = "Couldn’t restore this scene. Your default appearance is still active." }
    } else {
      try? store.remove(name: "default")
    }
  }
  func saveScene() {
    guard let track = sceneTrack, !loading else { return }
    do {
      let original = snapshot()
      var value = original
      if let sceneTint {
        value.tint = sceneTint
        value.overridesCollectionColor = true
      }
      if baseline == nil { try store.write(original, name: "default") }
      try store.write(value, name: sceneKey(track))
      if baseline == nil { baseline = original }
      hasScene = true
      sceneMessage = "Scene saved for \(track.title). It returns when this recording plays again."
    } catch {
      if baseline == nil { try? store.remove(name: "default") }
      sceneMessage = "Couldn’t save this scene. Please try again."
    }
  }
  func removeScene() {
    guard let track = sceneTrack else { return }
    generation += 1; task?.cancel(); loading = false
    do {
      try store.remove(name: sceneKey(track))
      if let baseline { apply(baseline) }
      baseline = nil; hasScene = false
      sceneTint = nil
      sceneStartingAppearance = snapshot()
      try? store.remove(name: "default")
      sceneMessage = "Scene removed. This recording uses your default appearance."
    } catch { sceneMessage = "Couldn’t remove this scene. Please try again." }
  }

  init(defaults: UserDefaults = .standard,
       folder: URL = URL.applicationSupportDirectory.appending(path: "Afterglow")) {
    self.defaults = defaults
    store = SongKeepsakeStore(folder: folder.appending(path: "Scenes"))
    imageURL = folder.appending(path: "Wallpaper/background.png")
    let url = imageURL
    if let data = try? Data(contentsOf: url) { imageData = data; image = NSImage(data: data) }
    if let original = store.read(SongAppearance.self, name: "default") {
      apply(original)
      try? store.remove(name: "default")
    }
  }

  func chooseImage(attachedTo window: NSWindow) {
    guard window.attachedSheet == nil else { return }
    let panel = NSOpenPanel()
    panel.title = "Choose a wallpaper image"
    panel.allowedContentTypes = [.jpeg, .png, .heic, .tiff, .webP]
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    let ticket = generation
    panel.beginSheetModal(for: window) { [weak self] response in
      guard let self, self.generation == ticket, response == .OK, let url = panel.url else { return }
      self.load(url, importing: true)
    }
  }

  private func load(_ url: URL, importing: Bool) {
    guard !loading else { return }
    loading = true
    error = nil
    let destination = imageURL
    let ticket = generation
    task = Task {
      do {
        let data = try await Task.detached(priority: .utility) {
          let scoped = url.startAccessingSecurityScopedResource()
          defer { if scoped { url.stopAccessingSecurityScopedResource() } }
          guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 2560,
                  kCGImageSourceShouldCacheImmediately: true,
                ] as CFDictionary)
          else { throw CocoaError(.fileReadCorruptFile) }
          let bitmap = NSBitmapImageRep(cgImage: thumbnail)
          guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileReadCorruptFile)
          }
          return data
        }.value
        guard !Task.isCancelled, generation == ticket else { return }
        if importing && baseline == nil {
          try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
          try data.write(to: destination, options: .atomic)
        }
        imageData = data
        image = NSImage(data: data)
      } catch {
        guard !Task.isCancelled, generation == ticket else { return }
        self.error = "This image couldn’t be loaded. Choose another JPEG, PNG, HEIC, TIFF or WebP image."
      }
      loading = false
    }
  }

  func removeImage() {
    guard !loading else { return }
    do {
      if baseline == nil && FileManager.default.fileExists(atPath: imageURL.path) {
        try FileManager.default.removeItem(at: imageURL)
      }
      image = nil
      imageData = nil
      error = nil
    } catch {
      self.error = "The saved image couldn’t be removed. Please try again."
    }
  }
}

struct WallpaperBackground: View {
  let image: NSImage?
  let opacity: Double
  var body: some View {
    GeometryReader { geometry in
      ZStack {
        Color.black
        if let image {
          Image(nsImage: image).resizable().scaledToFill()
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped().opacity(min(1, max(0, opacity)))
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

// Purely visual: selection never affects lyric timestamps or node positions.
enum LyricMarker: String, CaseIterable, Identifiable {
  case diamond = "Diamond", dot = "Dot", triangle = "Triangle", rectangle = "Rectangle"
  case star = "Star", octagon = "Octagon", emoji = "Emoji"
  var id: String { rawValue }
}

struct MarkerSymbol: View {
  let marker: LyricMarker
  let emoji: String
  let tint: Color
  var body: some View {
    Group {
      if marker == .emoji {
        Text(emoji.isEmpty ? "✨" : String(emoji.prefix(1)))
          .font(.system(size: 16)).frame(width: 20, height: 20)
      } else {
        MarkerShape(marker: marker).fill(tint).frame(width: 7, height: 7)
      }
    }
    .accessibilityHidden(true)
  }
}

struct MarkerShape: Shape {
  let marker: LyricMarker
  func path(in rect: CGRect) -> Path {
    switch marker {
    case .dot: return Path(ellipseIn: rect)
    case .rectangle: return Path(CGRect(x: rect.minX, y: rect.midY - rect.height * 0.35,
                                       width: rect.width, height: rect.height * 0.7))
    case .diamond: return Diamond().path(in: rect)
    default:
      let vertices = marker == .triangle ? 3 : marker == .star ? 10 : 8
      return Path { path in
        for i in 0..<vertices {
          let angle = Double(i) * 2 * .pi / Double(vertices) - .pi / 2
          let radius = min(rect.width, rect.height) / 2 * (marker == .star && i % 2 == 1 ? 0.44 : 1)
          let point = CGPoint(x: rect.midX + cos(angle) * radius, y: rect.midY + sin(angle) * radius)
          if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
      }
    }
  }
}

/// Static, seeded pinpoints keep the appearance sheet quiet and inexpensive.
struct AppearanceNightSky: View {
  let tint: Color
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("afterglow.motion") private var motion = true
  var body: some View {
    LinearGradient(colors: Theme.appearanceSkyColors(for: tint),
                   startPoint: .top, endPoint: .bottom)
      .overlay {
        Canvas { context, size in
          for i in 0..<65 {
            let x = (Double(i) * 137.47 + 23).truncatingRemainder(dividingBy: max(1, size.width))
            let y = (Double(i) * 83.29 + 19).truncatingRemainder(dividingBy: max(1, size.height))
            let diameter = i % 11 == 0 ? 1.4 : 0.75
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: diameter, height: diameter)),
                         with: .color(.white.opacity(i % 11 == 0 ? 0.30 : 0.12)))
          }
        }
      }.animation(reduceMotion || !motion ? nil : .easeInOut(duration: 0.65), value: tint)
      .allowsHitTesting(false).accessibilityHidden(true)
  }
}

struct WallpaperSettings: View {
  @Environment(\.renderBudget) private var budget
  @Environment(\.renderActive) private var active
  @AppStorage("afterglow.chorusMemory") private var chorusMemory = true
  @ObservedObject var collections: SongCollections = .shared
  @ObservedObject var appearance: WallpaperAppearance
  @ObservedObject var model: DisplayModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage(WordTimingPreferences.key) private var estimatedWords = WordTimingPreferences.defaultEstimate
  @ObservedObject var beats: BeatCapture
  let source: PlayerSource?
  let albumImage: NSImage?
  let artworkStatus: String
  let tint: Color
  @Binding var presented: DisplayPanels.Panel?
  @State private var showClockSettings = false
  @State private var clockAppearance = ClockPreferences.read()
  @AppStorage("afterglow.tint") private var tintName = Tint.album.rawValue
  @AppStorage("afterglow.clock") private var showClock = true
  @AppStorage("afterglow.motion") private var motion = true
  @AppStorage("afterglow.backgroundOpacity") private var opacity = 0.15
  @AppStorage(BeatWavePreferences.sizeKey)
  private var waveSize = BeatWavePreferences.defaultSize
  @AppStorage(LyricLayoutMode.key) private var lyricLayout = LyricLayoutMode.classic
  @AppStorage("afterglow.marker") private var markerName = LyricMarker.diamond.rawValue
  @AppStorage("afterglow.markerEmoji") private var emoji = "✨"
  private var collectionColor: String? { collections.library.color(for: model.track) }
  private var colorSelection: Binding<String> {
    appearance.colorSelection(for: model.track, collectionColor: collectionColor, fallback: $tintName)
  }
  private var showSongScene: Bool {
    appearance.hasScene || appearance.hasSceneChanges(collectionColor: collectionColor, clockAppearance: clockAppearance)
  }
  private var albumColor: Color {
    model.albumColor.map { Color(red: $0.red, green: $0.green, blue: $0.blue) } ?? Tint.rose.color
  }
  private var marker: LyricMarker { LyricMarker(rawValue: markerName) ?? .diamond }
  private var beatEnabled: Binding<Bool> {
    Binding(get: { beats.running || beats.starting }, set: { enabled in
      if enabled, let source { Task { await beats.start(source: source) } }
      else { beats.stop() }
    })
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack {
        VStack(alignment: .leading, spacing: 4) {
          Text("Make it yours").font(.system(size: 24, weight: .semibold))
          Text("A little color. A little atmosphere.").font(.system(size: 12)).foregroundStyle(.secondary)
        }
        Spacer()
        Text("afterglow").font(.system(size: 20, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
      }
      ScrollView {
        HStack(alignment: .top, spacing: 24) {
          wallpaperColumn.frame(width: 256)
          controlsColumn.frame(maxWidth: .infinity)
        }.padding(.bottom, 4)
      }
      Divider().overlay(.white.opacity(0.08))
      HStack(spacing: 12) {
        Spacer()
        Button("Reset") {
          colorSelection.wrappedValue = Tint.album.rawValue; showClock = true; motion = true
          opacity = 0.15; markerName = LyricMarker.diamond.rawValue; emoji = "✨"
          lyricLayout = .classic
          waveSize = BeatWavePreferences.defaultSize
          ClockPreferences.write(ClockAppearance())
        }.help("Reset color, clock, animation, opacity, wave size, lyric layout and markers. Keeps your wallpaper and saved colors.")
        Button("Done") { presented = nil }.keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent).tint(Color.accentColor)
      }
    }
    .font(.system(size: 13)).padding(24).frame(width: settingsPanelSize.width, height: settingsPanelSize.height)
    .background(AppearanceNightSky(tint: tint)).preferredColorScheme(.dark)
    .buttonStyle(.bordered).tint(.white)
    .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
      clockAppearance = ClockPreferences.read()
    }
    .onExitCommand { presented = nil }
  }
  private var wallpaperColumn: some View {
    VStack(alignment: .leading, spacing: 16) {
      preview
      HStack {
        Text("Wallpaper").fontWeight(.semibold)
        Spacer()
        Text(appearance.image == nil ? "Black sky" : "Your image").font(.system(size: 11)).foregroundStyle(.secondary)
      }
      HStack(spacing: 8) {
        Button(appearance.image == nil ? "Choose image…" : "Replace…") {
          guard let window = NSApp.keyWindow else { return }
          appearance.chooseImage(attachedTo: window)
        }
        Button("Remove") { appearance.removeImage() }.disabled(appearance.image == nil)
      }.disabled(appearance.loading)
      if appearance.loading { ProgressView("Preparing image…").controlSize(.small) }
      VStack(spacing: 8) {
        HStack {
          Text("Opacity")
          Spacer()
          Text("\(Int(opacity * 100))%").monospacedDigit()
        }.font(.system(size: 12)).foregroundStyle(.secondary)
        Slider(value: $opacity, in: 0...1, step: 0.01) { Text("Image opacity") }
          .labelsHidden().disabled(appearance.image == nil)
      }
      VStack(spacing: 8) {
        HStack {
          Text("Wave Size")
          Spacer()
          Text(waveSize, format: .percent.precision(.fractionLength(0))).monospacedDigit()
        }.font(.system(size: 12)).foregroundStyle(.secondary)
        Slider(value: $waveSize, in: BeatWavePreferences.sizeRange, step: 0.05) {
          Text("Wave Size")
        }
        .labelsHidden()
        .help("Adjust how tall the instrumental waves appear.")
      }
      Divider()
      VStack(alignment: .leading, spacing: 6) {
        Text("Lyric layout").fontWeight(.medium)
        Picker("Lyric layout", selection: $lyricLayout) {
          ForEach(LyricLayoutMode.allCases, id: \.self) { mode in
            Text(mode.rawValue).tag(mode)
          }
        }.labelsHidden().pickerStyle(.segmented)
      }
      if showSongScene, let track = appearance.sceneTrack {
        Divider()
        VStack(alignment: .leading, spacing: 6) {
          Text("Keep this song’s mood").fontWeight(.medium)
          Text("Save these visuals for \(track.title).")
            .font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          HStack {
            Button(appearance.hasScene ? "Update song scene" : "Save song scene") { appearance.saveScene() }
              .disabled(appearance.loading)
            if appearance.hasScene { Button("Remove scene") { appearance.removeScene() } }
          }
        }
      }
      if let message = appearance.sceneMessage {
        Text(message).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      if let error = appearance.error { Text(error).foregroundStyle(Theme.amber).font(.caption) }
    }
  }
  private var controlsColumn: some View {
    VStack(alignment: .leading, spacing: 16) {
      VStack(alignment: .leading, spacing: 6) {
        if model.track == nil {
          Text("Choose your default lyric color.").font(.caption).foregroundStyle(.secondary)
        }
        if let track = model.track {
          if collections.library.colorCollection(for: track)?.lyricColor != nil {
            Button("Edit collection color…") { presented = .collections }
          } else if !collections.library.collections.contains(where: { $0.contains(track) }) {
            Button("Save this song to a collection…") { presented = .collections }
          }
        }
      }
      GlowColorSelector(selection: colorSelection, albumColor: albumColor, albumImage: albumImage, artworkStatus: artworkStatus)
      if let error = collections.error {
        Text(error).font(.caption).foregroundStyle(Theme.amber)
      }
      Divider()
      Text("On your screen").fontWeight(.semibold)
      VStack(spacing: 12) {
        HStack {
          Text("Clock")
          Button("Customize…") { showClockSettings = true }
            .popover(isPresented: $showClockSettings) { ClockSettings(lyricColor: tint) }
          Spacer()
          Toggle("Show clock", isOn: $showClock).labelsHidden().tint(Color.accentColor)
        }
        appearanceToggle("Animate word changes", isOn: $motion)
        appearanceToggle("Beat sync", isOn: beatEnabled)
          .disabled(source == nil && !beats.running && !beats.starting)
          .help(source == nil && !beats.running ? "Connect a player to enable beat sync." : beats.state)
        if beats.starting { ProgressView("Connecting audio…").controlSize(.small) }
        if beats.permissionRequired {
          Button("Allow audio in System Settings…") { beats.openPermissionSettings() }
        }
        if !beats.running && !beats.starting && beats.state != "Ambient motion" {
          Text(beats.state).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
        HStack {
          Text("Lyric marker")
          Spacer()
          if lyricLayout == .constellation {
            Label("Star", systemImage: "star.fill").foregroundStyle(.secondary)
          } else {
            Picker("Lyric marker", selection: $markerName) {
              ForEach(LyricMarker.allCases) { Text($0.rawValue).tag($0.rawValue) }
            }.labelsHidden().fixedSize()
          }
        }
        if lyricLayout != .constellation && marker == .emoji {
          TextField("Custom emoji", text: $emoji).textFieldStyle(.roundedBorder)
            .onChange(of: emoji) { _, value in
              let first = String(value.prefix(1)); if emoji != first { emoji = first }
            }
        }
      }.toggleStyle(.switch).controlSize(.small)
    }
  }
  private func appearanceToggle(_ title: String, isOn: Binding<Bool>) -> some View {
    HStack {
      Text(title)
      Spacer()
      Toggle(title, isOn: isOn).labelsHidden().toggleStyle(.switch).tint(Color.accentColor)
    }
  }
  private var preview: some View {
    ZStack {
      WallpaperBackground(image: appearance.image, opacity: opacity)
      TimelineView(.animation(minimumInterval: budget.previewInterval, paused: !model.playing || !active)) { timeline in
        let position = model.position() - model.timingDelay
        VStack(alignment: .leading, spacing: 8) {
          HStack {
            Text(model.playing ? "LIVE PREVIEW" : model.track == nil ? "PREVIEW" : "PAUSED PREVIEW")
              .font(.system(size: 8, weight: .medium)).tracking(1.5)
            Spacer()
            Text("afterglow").font(.system(size: 8)).tracking(1)
          }.foregroundStyle(.white.opacity(0.65))
          GeometryReader { geometry in
            let scale = geometry.size.width / 640
            let height = geometry.size.height / scale
            let waveHeight = BeatWavePreferences.waveHeight(base: height, available: height * 2, size: waveSize)
            Group {
              if !model.lines.isEmpty {
                Constellation(lines: model.lines, position: position,
                  duration: model.track?.duration ?? 0, tint: tint,
                  reduceMotion: reduceMotion || !motion, estimatedWords: estimatedWords,
                  beatFrame: beats.frame, liveBeats: beats.running, playing: model.playing,
                  waveHeight: waveHeight,
                  marker: marker, markerEmoji: emoji, patternOccurrences: model.patternOccurrences,
                  chorusMemory: chorusMemory ? model.chorusMemory : nil)
              } else {
                Color.clear.overlay {
                  InstrumentalView(frame: beats.frame, live: beats.running, playing: model.playing,
                    tint: tint, reduceMotion: reduceMotion || !motion)
                  .frame(height: waveHeight)
                }
              }
            }
            .frame(width: 640, height: height)
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .clipped()
          }
          HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
              Text(model.track?.title ?? "Connect a player to preview")
                .font(.system(size: 10, weight: .medium)).lineLimit(1)
              Text(model.loading ? "Finding lyrics…" : model.track?.artist ?? "Your music, live.")
                .font(.system(size: 9)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            }
            Spacer(minLength: 4)
            if showClock {
              LiveClockDisplay(lyricColor: tint, previewScale: 0.32)
            }
          }
        }.padding(16)
        .environment(\.parentRenderTick, timeline.date)
      }
    }.frame(height: 232).clipShape(RoundedRectangle(cornerRadius: 16))
      .accessibilityElement(children: .contain)
      .accessibilityLabel("Live preview of current song")
  }
}
