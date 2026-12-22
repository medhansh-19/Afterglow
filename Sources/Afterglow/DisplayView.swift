import AfterglowCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct DisplayView: View {
  @ObservedObject var model: DisplayModel
  @ObservedObject private var energy = EnergyMonitor.shared
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @AppStorage("afterglow.tint") private var tintName = Tint.album.rawValue
  @AppStorage("afterglow.clock") private var showClock = true
  @AppStorage("afterglow.clockStyle") private var clockStyle = "Minimal"
  @AppStorage("afterglow.clockSize") private var clockSize = 1.0
  @AppStorage(LyricLayoutMode.key) private var layoutMode = LyricLayoutMode.classic
  @AppStorage("afterglow.motion") private var motion = true
  @AppStorage(WordTimingPreferences.key) private var estimatedWords = WordTimingPreferences.defaultEstimate
  @ObservedObject private var collections = SongCollections.shared
  @AppStorage("afterglow.chorusMemory") private var chorusMemory = true
  @State private var showDock = false
  @State private var showTiming = false
  @State private var showBeats = false
  @State private var showImporter = false
  @State private var sheetActive = false
  @State private var importTrack: Track?
  @AppStorage("afterglow.timedFallback") private var timedFallback = true
  @AppStorage("afterglow.plainFallback") private var plainFallback = true
  @ObservedObject var beats: BeatCapture
  @ObservedObject var desktop: DesktopMode
  @ObservedObject var panels: DisplayPanels
  @ObservedObject var appearance: WallpaperAppearance
  let controlShortcuts: [FocusShortcut]
  let screenshotCompanion: ScreenshotCompanion
  @AppStorage("afterglow.backgroundOpacity") private var backgroundOpacity = 0.15
  @AppStorage(BeatWavePreferences.sizeKey)
  private var waveSize = BeatWavePreferences.defaultSize
  @AppStorage("afterglow.marker") private var markerName = LyricMarker.diamond.rawValue
  @AppStorage("afterglow.markerEmoji") private var markerEmoji = "✨"
  private var colorSelection: Binding<String> {
    appearance.colorSelection(for: model.track, collectionColor: collections.library.color(for: model.track),
      fallback: $tintName)
  }
  private var tint: Color {
    let name = colorSelection.wrappedValue
    if name == Tint.album.rawValue, let color = model.albumColor {
      return Color(red: color.red, green: color.green, blue: color.blue)
    }
    return Tint.resolve(name)
  }
  private var rendering: Bool { desktop.isVisible && energy.isAwake }

  var body: some View {
    GeometryReader { geometry in
      TimelineView(.animation(minimumInterval: energy.budget.frameInterval,
        paused: !model.playing || !rendering || !model.connected)) {
        timeline in
        let position = model.position()
        ZStack {
          if !model.connected && !desktop.isQuiet {
            WelcomeView(error: model.error, connect: model.connect, demo: model.demo)
          } else {
          WallpaperBackground(image: appearance.image, opacity: backgroundOpacity).ignoresSafeArea()
          if !desktop.isQuiet {
          GlowFrame(
            tint: tint, active: model.playing && rendering,
            energy: beats.running ? beats.frame.level : 0,
            pulse: beats.running ? beats.frame.pulse : 0,
            reduceMotion: reduceMotion || !motion)
          }
          VStack(spacing: 0) {
            header()
            Spacer(minLength: 8)
            if model.connected {
              performance(position: position, size: geometry.size)
                .opacity(desktop.isQuiet && !model.playing ? 0.22 : 1)
                .overlay(alignment: .bottom) {
                  if model.lines.isEmpty, model.lyricDocument?.instrumental != true {
                    missingLyricStatus
                  }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: model.playing)
            } else if desktop.isQuiet {
              Text("Choose a music player from the Afterglow menu.")
                .font(.system(size: 14, weight: .light, design: .rounded))
                .foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 8)
            footer(position: position, width: geometry.size.width)
          }
          .padding(.horizontal, max(32, geometry.size.width * 0.028))
          .padding(.top, desktop.isQuiet ? 54 : 26)
          .padding(.bottom, 35)
          }
        }
        .environment(\.parentRenderTick, model.connected ? timeline.date : nil)
      }
    }
    .background(Color.black.ignoresSafeArea())
    .ignoresSafeArea(edges: desktop.isQuiet ? .all : [])
    .foregroundStyle(Theme.text)
    .tint(tint)
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.65), value: tint)
    .onAppear {
      updateActivity()
      if !UserDefaults.standard.bool(forKey: "afterglow.v2.albumDefaultApplied") {
        tintName = Tint.album.rawValue
        UserDefaults.standard.set(true, forKey: "afterglow.v2.albumDefaultApplied")
      }
    }
    .onChange(of: rendering) { _, _ in updateActivity() }
    .onChange(of: energy.budget) { _, _ in updateActivity() }
    .onChange(of: model.playing) { _, _ in updateActivity() }
    .onChange(of: beats.running) { _, _ in updateActivity() }
    .onChange(of: panels.presented) { _, panel in
      if panel == nil { sheetActive = false }
      updateActivity()
    }
    .onChange(of: desktop.isQuiet) { _, enabled in
      if enabled {
        showDock = false
        showTiming = false
        showBeats = false
        panels.presented = nil
      }
    }
    .onChange(of: model.track, initial: true) { _, track in appearance.activateScene(for: track) }
    .onChange(of: model.source) { _, source in
      beats.updateSource(source)
      showTiming = false
    }
    .onDisappear {
      model.setActivity(visible: false, awake: energy.isAwake, budget: energy.budget)
      beats.setActivity(active: false)
    }
    .background(AppearancePanel(title: "Afterglow · Controls", isPresented: Binding(
      get: { panels.showingControls },
      set: { if !$0, panels.showingControls { panels.presented = nil } }
    )) {
      controlPages
        .frame(width: settingsPanelSize.width, height: settingsPanelSize.height)
        .background(AppearanceNightSky(tint: tint))
        .preferredColorScheme(.dark)
        .modifier(RenderSurfaceActivity { active in
          guard panels.showingControls else { return }
          sheetActive = active
          updateActivity()
        })
    })
    .background(AppearancePanel(isPresented: Binding(
      get: { panels.presented == .wallpaper },
      set: { if !$0, panels.presented == .wallpaper { panels.presented = nil } }
    )) {
      WallpaperSettings(appearance: appearance, model: model, beats: beats, source: model.source,
        albumImage: model.albumImage, artworkStatus: model.artworkStatus, tint: tint, presented: $panels.presented)
        .modifier(RenderSurfaceActivity { active in
          guard panels.presented == .wallpaper else { return }
          sheetActive = active
          updateActivity()
        })
    })
    .onExitCommand {
      if desktop.isFocused { desktop.exitFocus() } else { DisplayWindow.exitFullScreen() }
    }
    .overlay(alignment: .topTrailing) {
      if desktop.isFocused {
        HStack(spacing: 8) {
          showControlsButton
          Button {
            desktop.exitFocus()
          } label: {
            Label("Exit Focus", systemImage: "arrow.down.right.and.arrow.up.left")
              .font(.system(size: 11, weight: .medium))
              .padding(.horizontal, 12).padding(.vertical, 8)
              .background(Theme.panel, in: Capsule())
          }
          .buttonStyle(.plain)
          .help("Return to your previous view (Escape)")
          .disabled(desktop.isTransitioning)
        }
        .padding(.top, 28).padding(.trailing, 32)
      }
    }
    .environment(\.renderBudget, energy.budget)
    .environment(\.renderActive, rendering)
  }

  @ViewBuilder private var controlPages: some View {
    switch panels.presented {
    case .controls:
      ControlsView(model: model, beats: beats, desktop: desktop, panels: panels,
        screenshotCompanion: screenshotCompanion, shortcuts: controlShortcuts)
    case .collections:
      SongCollectionsView(model: model, presented: $panels.presented, onBack: panels.back)
    case .cards:
      LyricCardsView(model: model, presented: $panels.presented, onBack: panels.back, displayTint: tint)
    case .library, .timing, .beats, .clock, .map:
      VStack(alignment: .leading, spacing: 12) {
        ControlsBackButton(action: panels.back)
        Divider()
        Group {
          switch panels.presented {
          case .library: libraryView
          case .timing: timingControls
          case .beats: beatControls
          case .clock: ClockSettings(lyricColor: tint, onBack: panels.back)
          case .map: LyricMapCaptureView(panels: panels, embedded: true, dismiss: panels.back)
          default: EmptyView()
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      .padding(24)
      .onExitCommand { panels.back() }
    default: EmptyView()
    }
  }

  private func updateActivity() {
    model.setActivity(visible: rendering || sheetActive, awake: energy.isAwake, budget: energy.budget)
    let audioPreview = sheetActive && (panels.presented == .wallpaper || panels.presented == .beats)
    beats.setActivity(active: (rendering || audioPreview) && model.playing)
  }

  private var missingLyricStatus: some View {
    let hasText = model.lyricDocument?.plainText?.isEmpty == false
    let title = model.track == nil ? "Waiting for music"
      : model.loading ? "Finding lyrics"
      : hasText ? "Synced lyrics unavailable" : "Lyrics unavailable"
    let detail = model.track == nil ? "Start a song in your player."
      : desktop.isQuiet ? "Lyric options are in the Afterglow menu."
      : model.loading ? "Checking your lyric sources…"
      : hasText ? "Untimed text is in your library."
      : model.message.localizedCaseInsensitiveContains("retrying automatically")
        ? "Trying again in the background."
        : "Retry or choose a lyric file."
    return LyricLookupStatus(title: title, detail: detail, diagnostic: model.message,
      interactive: model.track != nil && !desktop.isQuiet, loading: model.loading,
      retry: model.retryLyrics, openLibrary: { panels.presented = .library })
      .padding(.horizontal, 20)
  }

  private func header() -> some View {
    HStack(alignment: .top) {
      if !desktop.isQuiet {
        Text("afterglow").font(.system(size: 17, weight: .medium, design: .rounded)).tracking(1)
          .foregroundStyle(tint)
          .frame(maxWidth: .infinity, alignment: .leading)
      } else {
        Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
      }
      VStack(spacing: 4) {
        if showClock {
          LiveClockDisplay(lyricColor: tint)
        }
      }.frame(minHeight: 52)
      if !desktop.isQuiet {
        HStack(spacing: 10) {
          Button {
            desktop.toggleFocus()
          } label: {
            Image(systemName: "viewfinder").frame(width: 32, height: 32)
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Focus Mode — Hide Widgets and Stage Manager")
          .help("Focus Mode: hide desktop widgets and Stage Manager (⇧⌘F, global by default)")
          showControlsButton
          if model.isDemo {
            Text("DEMO").font(.system(size: 9, weight: .semibold)).tracking(2).foregroundStyle(tint)
          }
          Menu {
            Button("Wallpaper & lyric markers…") { panels.presented = .wallpaper }
            GlowColorMenuPicker(selection: colorSelection)
            Button("More colors…") { panels.presented = .wallpaper }
            if colorSelection.wrappedValue == Tint.album.rawValue { Text(model.artworkStatus) }
            Button("Beat sync…") {
              showBeats = true
              showDock = true
            }
            Button("Focus Mode — Hide Widgets & Stage Manager", systemImage: "viewfinder") {
              desktop.toggleFocus()
            }
            Button("Collections & saved songs…") { panels.presented = .collections }
            Toggle("Remember chorus arrangements", isOn: $chorusMemory)
            Button("Lyric library…") { panels.presented = .library }
            Toggle("Show clock", isOn: $showClock)
            Button("Customize clock…") { panels.presented = .clock }
            Toggle("Animate word changes", isOn: $motion)
            Toggle("Estimate words when timestamps are missing", isOn: $estimatedWords)
            Divider()
            Text("Real word timestamps are used when available.")
            Text("Word-by-word progression is enabled by default.")
            Text("Lyrics: LRCLIB; optional Karalyr and lyrics.ovh backups.")
          } label: {
            Image(systemName: "slider.horizontal.3").frame(width: 32, height: 32)
          }
          .menuStyle(.borderlessButton).fixedSize()
          .accessibilityLabel("Display settings").help("Display settings")
        }.frame(maxWidth: .infinity, alignment: .trailing)
      } else {
        Color.clear.frame(maxWidth: .infinity).accessibilityHidden(true)
      }
    }
    .frame(height: 52)
  }

  private var showControlsButton: some View {
    Button {
      panels.presented = .controls
    } label: {
      Label("Controls", systemImage: "switch.2")
        .font(.system(size: 11, weight: .medium))
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Theme.panel, in: Capsule())
    }
    .buttonStyle(.plain)
    .help("Show Controls (⇧⌘K)")
  }

  private func performance(position: Double, size: CGSize) -> some View {
    let clockHeight = showClock ? (clockStyle == "Minimal" ? 52.0 : 104.0) * min(1.4, max(0.7, clockSize)) : 52
    let graphHeight = layoutMode == .random
      ? max(180, min(660, size.height * 0.62 - max(0, clockHeight - 52),
          size.height - 350 - max(0, clockHeight - 52)))
      : max(180, min(440, size.height * 0.48 - max(0, clockHeight - 52)))
    let waveHeight = BeatWavePreferences.waveHeight(base: graphHeight,
      available: size.height * 0.78, size: waveSize)
    return VStack(spacing: 16) {
      if !model.lines.isEmpty {
        let lyricPosition = position - model.timingDelay
        Constellation(
          lines: model.lines, position: lyricPosition, duration: model.track?.duration ?? 0,
          tint: tint, reduceMotion: reduceMotion || !motion, estimatedWords: estimatedWords,
          beatFrame: beats.frame, liveBeats: beats.running,
          playing: model.playing && rendering,
          waveWidth: size.width, waveHeight: waveHeight,
          marker: LyricMarker(rawValue: markerName) ?? .diamond,
          markerEmoji: markerEmoji, patternOccurrences: model.patternOccurrences,
          chorusMemory: chorusMemory ? model.chorusMemory : nil
        )
        .frame(
          width: layoutMode == .random
            ? max(1, size.width - max(64, size.width * 0.08))
            : min(1000, size.width - max(64, size.width * 0.18)),
          height: graphHeight)
        .background(LyricMapCaptureAnchor(panels: panels, track: model.track))
        // Preserve the constellation's position without a repeated lyric caption.
        Color.clear.frame(height: 38).accessibilityHidden(true)
      } else if model.lyricDocument?.instrumental == true {
        Color.clear.frame(width: size.width, height: graphHeight + 54)
          .overlay {
            InstrumentalView(
              frame: beats.frame, live: beats.running, playing: model.playing && rendering,
              tint: tint, reduceMotion: reduceMotion || !motion
            )
            .frame(width: size.width, height: BeatWavePreferences.waveHeight(base: graphHeight + 54,
              available: size.height * 0.78, size: waveSize))
          }
      } else {
        Color.clear.frame(height: graphHeight + 54)
      }
    }
    .frame(maxWidth: .infinity)
  }

  private func footer(position: Double, width: Double) -> some View {
    VStack(spacing: 18) {
      if let track = model.track {
        VStack(spacing: 7) {
          Text(track.title).font(.system(size: 15, weight: .medium)).foregroundStyle(tint)
            .lineLimit(1)
          Text(track.artist)
            .font(.system(size: 12)).foregroundStyle(Theme.secondary).lineLimit(1)
          HStack(spacing: 10) {
            Text(time(position)).frame(width: 36, alignment: .trailing)
            GeometryReader { g in
              ZStack(alignment: .leading) {
                Capsule().fill(Theme.text.opacity(0.08))
                Capsule().fill(tint.opacity(0.7))
                  .frame(width: g.size.width * min(1, position / max(1, track.duration)))
              }
            }.frame(width: 180, height: 2).accessibilityHidden(true)
            Text(time(track.duration)).frame(width: 36, alignment: .leading)
          }.font(.system(size: 10, design: .monospaced)).foregroundStyle(Theme.secondary)
        }
        .frame(height: 68)
        .accessibilityElement(children: .combine)
      }
      if !desktop.isQuiet {
        HStack {
          Button {
            showDock.toggle()
          } label: {
            Image(systemName: "slider.horizontal.3")
              .font(.system(size: 15, weight: .medium))
              .foregroundStyle(tint)
              .frame(width: 38, height: 38)
              .background(Theme.panel.opacity(0.8), in: Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("Show playback controls")
          .help("Show playback controls (⌘K)")
          .keyboardShortcut("k", modifiers: .command)
          Button { panels.presented = .collections } label: {
            Image(systemName: "bookmark").frame(width: 38, height: 38)
          }.buttonStyle(.plain).foregroundStyle(tint)
            .accessibilityLabel("Collections and saved songs").help("Save this song or organize collections")
          .popover(isPresented: $showDock, arrowEdge: .bottom) {
            Group {
              if showBeats {
                beatControls
              } else if showTiming {
                timingControls
              } else {
                ScrollView(.horizontal) { playbackDock(width: width) }
                  .scrollIndicators(.visible)
                  .frame(
                    width: min(width - 64, width > 1000 ? 780 : 670),
                    height: Theme.controlHeight + 4
                  )
                  .padding(8)
              }
            }
            .tint(tint)
          }
          Spacer(minLength: 0)
        }
        .frame(height: Theme.controlHeight)
      }
      if !desktop.isQuiet {
        if let error = model.controlError {
          Text(error).font(.system(size: 11)).foregroundStyle(Theme.amber)
            .multilineTextAlignment(.center).frame(maxWidth: 600)
            .accessibilityLabel("Playback control issue. \(error)")
        }
        Group {
          if model.isDemo {
            Text("Original sample words · no audio plays in demo")
          } else if !model.connected {
            Text("Made for your Mac · no account · no downloaded helpers")
          } else {
            Color.clear.frame(height: 12).accessibilityHidden(true)
          }
        }
        .font(.system(size: 10)).foregroundStyle(Theme.secondary)
      }
    }
    .opacity(desktop.isQuiet && !model.playing ? 0.35 : 1)
    .animation(reduceMotion ? nil : .easeInOut(duration: 0.8), value: model.playing)
    .onChange(of: showDock) { _, visible in
      if !visible {
        showTiming = false
        showBeats = false
      }
    }
  }

  private func playbackDock(width: Double) -> some View {
    HStack(spacing: 12) {
      if model.connected {
        if model.isDemo {
          Button(
            model.playing ? "Pause demo" : "Resume demo",
            systemImage: model.playing ? "pause.fill" : "play.fill"
          ) { model.toggleDemo() }
        } else {
          Button {
            model.transport(.previous)
          } label: {
            Image(systemName: "backward.end.fill").frame(width: 24, height: 26)
          }.accessibilityLabel("Previous track").help("Previous track")
          Button {
            model.transport(.togglePlayPause)
          } label: {
            Image(systemName: model.playing ? "pause.fill" : "play.fill").frame(
              width: 24, height: 26)
          }.accessibilityLabel(model.playing ? "Pause" : "Play").help(
            model.playing ? "Pause" : "Play")
          Button {
            model.transport(.stop)
          } label: {
            Image(systemName: "stop.fill").frame(width: 24, height: 26)
          }.accessibilityLabel("Stop playback").help(
            "Stop playback (Spotify: pause and return to the beginning)")
          Button {
            model.transport(.next)
          } label: {
            Image(systemName: "forward.end.fill").frame(width: 24, height: 26)
          }.accessibilityLabel("Next track").help("Next track")
          Divider().frame(height: 14)
          if width > 1000 {
            Label(
              model.playing ? (model.source?.rawValue ?? "Playing") : "Paused",
              systemImage: model.playing ? "waveform" : "pause.fill"
            )
            .foregroundStyle(Theme.secondary)
          }
        }
        Button(model.isDemo ? "Leave demo" : "Disconnect", systemImage: "xmark") {
          model.disconnect()
        }
        if !model.isDemo, model.track != nil {
          Button("Timing", systemImage: "slider.horizontal.3") { showTiming.toggle() }
        }
        if !model.isDemo {
          Button {
            showDock = false
            panels.presented = .library
          } label: {
            Image(systemName: "text.book.closed").frame(width: 24, height: 26)
          }.accessibilityLabel("Lyric library").help("Lyric sources, reader and local imports")
          Button {
            showBeats = true
          } label: {
            Image(systemName: beats.running ? "waveform.circle.fill" : "waveform.circle").frame(
              width: 24, height: 26)
          }
          .accessibilityLabel("Beat sync").help(beats.state)
        }
        Divider().frame(height: 14)
      }
      Button {
        showDock = false
      } label: {
        Image(systemName: "chevron.down").frame(width: 24, height: 26)
      }.accessibilityLabel("Hide playback controls").help("Hide playback controls")
      Button("Focus Mode", systemImage: "viewfinder") {
        showDock = false
        desktop.toggleFocus()
      }
      .help("Hide widgets and Stage Manager in a clean full-screen view. Escape returns.")
      Button("Desktop Mode", systemImage: "desktopcomputer") {
        showDock = false
        desktop.toggle()
      }
      .help("Show Afterglow as your desktop wallpaper. Controls move to the menu bar.")
      Button("Full screen", systemImage: "arrow.up.left.and.arrow.down.right") {
        DisplayWindow.toggleFullScreen()
      }
      .keyboardShortcut("f", modifiers: .command)
      .help("Enter or exit full screen (⌘F). Escape exits full screen.")
    }
    .font(.system(size: 11))
    .buttonStyle(.borderless)
    .padding(.horizontal, 18).frame(height: Theme.controlHeight)
    .background(Theme.panel.opacity(0.8), in: Capsule())
  }

  private var beatControls: some View {
    VStack(alignment: .leading, spacing: 16) {
      Label("Beat sync", systemImage: "waveform.path").font(.headline)
      Text(beats.state).font(.system(size: 12)).foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
      Text(
        "React to the selected music player's audio. Audio is analyzed on this Mac, never saved or uploaded. The microphone is never used."
      )
      .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
      Text(
        "macOS may ask for Screen & System Audio Recording permission. Afterglow requests only audio samples from your player, not screen frames."
      )
      .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      Text(
        "Album-colored curves appear before the first timed lyric, in instrumental gaps, and on tracks marked instrumental. With audio sync off they move at an ambient pace. Pausing freezes the visualizer."
      )
      .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if model.source == nil {
        Text("Connect Spotify or Apple Music before enabling beat sync.")
          .font(.caption).foregroundStyle(.secondary)
      }
      if beats.permissionRequired {
        Button("Open System Settings…") { beats.openPermissionSettings() }
      }
      HStack {
        if beats.running || beats.starting {
          Button("Disable beat sync") { beats.stop() }
        } else {
          Button("Enable beat sync") {
            guard let source = model.source else { return }
            Task { await beats.start(source: source) }
          }.disabled(model.source == nil)
        }
        Spacer()
        Button("Done") {
          if panels.showingControls { panels.back() } else { showBeats = false }
        }.keyboardShortcut(.defaultAction)
      }
    }
    .padding(22).frame(width: panels.showingControls ? 540 : 380)
    .background {
      if panels.showingControls {
        RoundedRectangle(cornerRadius: 18).fill(.black.opacity(0.32))
      }
    }
  }

  private var libraryView: some View {
    VStack(alignment: .leading, spacing: 18) {
      HStack {
        VStack(alignment: .leading, spacing: 5) {
          Text("Lyric library").font(.title2)
          Text(
            model.track.map {
              "\($0.title) · \(Int($0.duration) / 60):\(String(format: "%02d", Int($0.duration) % 60))"
            } ?? "Connect a player first"
          ).foregroundStyle(.secondary)
        }
        Spacer()
        Button("Done") { panels.back() }.keyboardShortcut(.defaultAction)
      }
      if let document = model.lyricDocument {
        let delivery = document.source == .local ? "Imported lyric file"
          : document.retrievedFromCache == true ? "Saved copy · used while checking online sources" : "Fetched from online library"
        Text(delivery).font(.caption).foregroundStyle(.secondary)
        HStack {
          Text(
            "\(document.source.name) · \(document.timed ? model.timingDescription : "Untimed text")"
          )
          Spacer()
          if document.source == .lyricsOVH {
            Link("lyrics.ovh", destination: URL(string: "https://lyrics.ovh")!)
          }
          if document.source == .karalyr {
            Link("Karalyr", destination: URL(string: "https://karalyr.com")!)
          }
          if document.source == .netease {
            Link("NetEase", destination: URL(string: "https://music.163.com")!)
          }
          if document.source == .lrclib {
            Link("LRCLIB", destination: URL(string: "https://lrclib.net")!)
          }
        }.font(.caption)
      }
      if model.lyricDocument?.automaticMatch == true,
        let duration = model.lyricDocument?.matchedDuration, let target = model.track {
        Text("Automatically using the closest recording (\(String(format: "%+.1f", duration - target.duration)) s). Timing may differ slightly; adjust Timing or choose another version below.")
          .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      Toggle("Remember chorus arrangements", isOn: $chorusMemory)
      Text(model.chorusMemory.repeatedLineCount > 0
        ? "Recognized \(model.chorusMemory.repeatedLineCount) returning lyric lines. Their first arrangements return with them."
        : "Matching lyric passages reuse their first arrangements when they return.")
        .font(.caption).foregroundStyle(.secondary)
      Toggle("Try Karalyr and NetEase for synced lyrics", isOn: $timedFallback)
      Toggle("Try lyrics.ovh when no lyric text is found", isOn: $plainFallback)
      Text(
        "LRCLIB receives title, artist, album and duration. Karalyr receives title, artist and duration when synced lyrics are missing. NetEase receives title and artist, then a matched recording ID. lyrics.ovh receives only title and artist; its untimed text appears only in this reader."
      )
      .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      HStack {
        Button("Import LRC, Lyricsfile or text…") {
          importTrack = model.track
          showImporter = true
        }.disabled(model.track == nil || model.isDemo)
        if model.lyricDocument?.source == .local || model.lyricDocument?.manualMatch == true {
          Button("Use online lyrics") { model.useOnlineLyrics() }
        } else {
          Button("Retry online sources") { model.retryLyrics() }.disabled(
            model.track == nil || model.isDemo)
        }
      }
      Text(
        "Imports and chosen versions stay on this Mac. Successful lookups are cached across launches; retry refreshes them. Original files remain unchanged."
      )
      .font(.caption).foregroundStyle(.secondary)
      if let error = model.libraryError { Text(error).foregroundStyle(Theme.amber).font(.caption) }
      Button("Create a Lyric Card…") { panels.presented = .cards }.disabled(model.track == nil)
      Divider()
      ScrollView {
        VStack(alignment: .leading, spacing: 16) {
          if let alternatives = model.lyricDocument?.alternatives, !alternatives.isEmpty,
            let target = model.track
          {
            Text("Other timed versions").font(.headline)
            Text(
              "The closest compatible version is used automatically for small duration differences. You can override it below. Larger differences still need your choice. Timing may drift; timestamps are never stretched."
            )
            .font(.caption).foregroundStyle(.secondary)
            ForEach(alternatives) { alternative in
              DisclosureGroup {
                VStack(alignment: .leading, spacing: 10) {
                  Text(alternative.lines.prefix(3).map(\.text).joined(separator: "\n"))
                    .font(.caption).foregroundStyle(.secondary)
                  Button("Use this timing for this song") {
                    model.selectAlternative(alternative, for: target)
                  }
                }.padding(.vertical, 8)
              } label: {
                Text(
                  "\(alternative.album) · \(Int(alternative.duration) / 60):\(String(format: "%02d", Int(alternative.duration) % 60)) · \(String(format: "%+.0f", alternative.duration - target.duration))s"
                )
                .font(.callout)
              }
            }
            Divider()
          }
          Text(
            model.lyricDocument?.plainText
              ?? (model.lines.isEmpty
                ? "No lyric text available yet. Try the sources again or import your own file."
                : model.lines.map(\.text).joined(separator: "\n"))
          )
          .font(.system(size: 16)).lineSpacing(7).textSelection(.enabled)
          .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
        }
      }
    }
    .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data]) { result in
      guard case .success(let url) = result, let target = importTrack else { return }
      model.importLyrics(from: url, for: target)
    }
    .padding(26).frame(
      minWidth: 540, idealWidth: 620, maxWidth: 680, minHeight: 460, idealHeight: 570
    )
    .tint(tint)
  }

  private var timingControls: some View {
    VStack(alignment: .leading, spacing: 16) {
      Text("Lyric timing").font(.headline)
      Text(model.timingDescription).font(.subheadline).foregroundStyle(.secondary)
      Text("Lyrics late? Move them earlier. This adjustment is saved for this recording.")
        .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
      HStack {
        Button("Earlier", systemImage: "backward.end") {
          model.setTimingDelay(model.timingDelay - 0.1)
        }
        .disabled(model.timingDelay <= -5)
        Spacer()
        Text(String(format: "%+.2f s", model.timingDelay)).monospacedDigit()
        Spacer()
        Button("Later", systemImage: "forward.end") {
          model.setTimingDelay(model.timingDelay + 0.1)
        }
        .disabled(model.timingDelay >= 5)
      }
      Slider(
        value: Binding(get: { model.timingDelay }, set: { model.setTimingDelay($0) }), in: -5...5,
        step: 0.05
      ) {
        Text("Lyric timing adjustment")
      }
      HStack {
        Text("Earlier")
        Spacer()
        Text("Later")
      }.font(.caption).foregroundStyle(.secondary)
      Divider()
      Toggle("Estimate missing word timings", isOn: $estimatedWords)
      Text(
        "Off: highlight the synced line. On: guess word emphasis; this may differ from the vocals."
      )
      .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      HStack {
        Button("Reset timing") { model.setTimingDelay(0) }
        Spacer()
        Button("Done") {
          if panels.showingControls { panels.back() } else { showTiming = false }
        }.keyboardShortcut(.defaultAction)
      }
    }
    .padding(22).frame(width: panels.showingControls ? 540 : 380)
    .background {
      if panels.showingControls {
        RoundedRectangle(cornerRadius: 18).fill(.black.opacity(0.32))
      }
    }
  }

  private func time(_ value: Double) -> String {
    let total = max(0, Int(value))
    return String(format: "%d:%02d", total / 60, total % 60)
  }
}

private struct GlowButtonStyle: ButtonStyle {
  let tint: Color
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 12, weight: .medium))
      .padding(.horizontal, 18).frame(height: Theme.controlHeight)
      .background(
        tint.opacity(configuration.isPressed ? 0.25 : 0.10), in: RoundedRectangle(cornerRadius: 9)
      )
      .overlay(RoundedRectangle(cornerRadius: 9).stroke(tint.opacity(0.35), lineWidth: 0.7))
      .contentShape(RoundedRectangle(cornerRadius: 9))
  }
}
