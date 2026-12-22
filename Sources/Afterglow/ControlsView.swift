import AppKit
import SwiftUI

struct ControlsView: View {
  @State private var showShortcuts = false

  @ObservedObject var model: DisplayModel
  @ObservedObject var beats: BeatCapture
  @ObservedObject var desktop: DesktopMode
  @ObservedObject var panels: DisplayPanels
  @ObservedObject var screenshotCompanion: ScreenshotCompanion
  let shortcuts: [FocusShortcut]
  @AppStorage("afterglow.chorusMemory") private var chorusMemory = true

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack {
        Text("Controls")
          .font(.system(size: 24, weight: .semibold))
          .accessibilityAddTraits(.isHeader)
        Spacer()
        Picker("Controls page", selection: $showShortcuts) {
          Text("Overview").tag(false)
          Text("Keyboard Shortcuts").tag(true)
        }
        .labelsHidden().pickerStyle(.segmented).frame(width: 300)
      }
      if showShortcuts {
        keyboardShortcuts
      } else {
        ScrollView {
          HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 20) {
              playback
              Divider()
              display
              Divider()
              beatSync
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 20) {
              lyrics
              Divider()
              screenshots
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .padding(20)
          .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 18))
        }
      }
      Divider()
      HStack(spacing: 12) {
        Button("Appearance & Wallpaper…", systemImage: "paintpalette") { panels.presented = .wallpaper }
        Spacer()
        Button("Done") { panels.presented = nil }
          .keyboardShortcut(.defaultAction)
          .buttonStyle(.borderedProminent)
          .tint(Color.accentColor)
      }
    }
    .font(.system(size: 13))
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .buttonStyle(.bordered)
    .tint(.white)
    .onExitCommand {
      if showShortcuts { showShortcuts = false } else { panels.presented = nil }
    }
  }

  private var playback: some View {
    VStack(alignment: .leading, spacing: 10) {
      heading("Playback")
      HStack(spacing: 12) {
        Group {
          if let image = model.albumImage {
            Image(nsImage: image).resizable().scaledToFill().accessibilityHidden(true)
          } else {
            Image(systemName: "music.note").font(.title3)
              .frame(maxWidth: .infinity, maxHeight: .infinity).accessibilityHidden(true)
          }
        }
        .frame(width: 44, height: 44)
        .background(.black.opacity(0.25))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        VStack(alignment: .leading, spacing: 3) {
          Text(model.track?.title ?? (model.connected ? "Waiting for music" : "No player connected"))
            .fontWeight(.semibold)
          if let artist = model.track?.artist {
            Text(artist).foregroundStyle(.secondary)
          }
          if model.connected {
            Text(model.isDemo ? "Demo" : model.playing ? "Playing" : "Paused")
              .font(.caption).foregroundStyle(.secondary)
          }
        }
        .lineLimit(2)
      }
      HStack(spacing: 8) {
        transportButton("Previous track", icon: "backward.end.fill", action: .previous)
        Button(model.playing ? "Pause" : "Play", systemImage: model.playing ? "pause.fill" : "play.fill") {
          if model.isDemo { model.toggleDemo() } else { model.transport(.togglePlayPause) }
        }
        .disabled(!model.connected)
        transportButton("Next track", icon: "forward.end.fill", action: .next)
        transportButton("Stop playback", icon: "stop.fill", action: .stop)
      }
      .controlSize(.large)
      Menu(model.source?.rawValue ?? "Music Player", systemImage: "music.note") {
        ForEach(PlayerSource.allCases) { source in
          Button("Connect \(source.rawValue)") { model.connect(source) }
        }
        Button("Try Demo") { model.demo() }
        if model.connected { Button("Disconnect") { model.disconnect() } }
      }
      if let error = model.error ?? model.controlError {
        Text(error).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private var display: some View {
    VStack(alignment: .leading, spacing: 8) {
      heading("Display")
      HStack {
        Button(desktop.isFocused ? "Exit Focus Mode" : "Focus Mode", systemImage: "viewfinder") {
          panels.presented = nil
          desktop.toggleFocus()
        }
        Button(desktop.isEnabled ? "Window Mode" : "Desktop Mode", systemImage: "desktopcomputer") {
          panels.presented = nil
          desktop.toggle()
        }
      }
      .disabled(desktop.window == nil || desktop.isTransitioning)
      Button("Enter or Exit Full Screen", systemImage: "arrow.up.left.and.arrow.down.right") {
        panels.presented = nil
        desktop.window?.toggleFullScreen(nil)
      }
      .disabled(desktop.window == nil || desktop.isQuiet || desktop.isTransitioning)
      panelButton("Customize Clock…", .clock, icon: "clock")
    }
  }

  private var beatSync: some View {
    VStack(alignment: .leading, spacing: 8) {
      heading("Beat Sync")
      Toggle("Enable Beat Sync", isOn: Binding(
        get: { beats.running || beats.starting },
        set: { enabled in
          if enabled, let source = model.source { Task { await beats.start(source: source) } }
          else { beats.stop() }
        }
      ))
      .disabled(model.source == nil && !beats.running && !beats.starting)
      Text(beats.state).font(.caption).foregroundStyle(.secondary)
      panelButton("Beat Sync Settings…", .beats, icon: "waveform")
    }
  }

  private var lyrics: some View {
    VStack(alignment: .leading, spacing: 8) {
      heading("Lyrics & Library")
      panelButton("Lyric Timing…", .timing, icon: "timer")
      panelButton("Lyric Library & Imports…", .library, icon: "doc.text")
      if model.track != nil, !model.isDemo, model.lines.isEmpty {
        Button(model.loading ? "Finding Synced Lyrics…" : "Retry Synced Lyrics") {
          model.retryLyrics()
        }
        .disabled(model.loading)
      }
      panelButton("Collections & Saved Songs…", .collections, icon: "music.note.list")
      panelButton("Lyric Cards…", .cards, icon: "rectangle.on.rectangle")
      panelButton("Capture & Share Lyric Map…", .map, icon: "camera")
      .disabled(model.lines.isEmpty || desktop.window?.isVisible != true)
      Toggle("Remember Chorus Arrangements", isOn: $chorusMemory)
    }
  }

  private var screenshots: some View {
    VStack(alignment: .leading, spacing: 10) {
      heading("Screenshots")
      Toggle("Offer Lyric Map After Screenshots", isOn: Binding(
        get: { screenshotCompanion.enabled }, set: { screenshotCompanion.setEnabled($0) }))
      Text(screenshotCompanion.status).foregroundStyle(.secondary)
      if screenshotCompanion.enabled {
        Button("Retry Screenshot Companion") { screenshotCompanion.retry() }
      }
    }
    .toggleStyle(.switch)
    .tint(Color.accentColor)
  }

  private var keyboardShortcuts: some View {
    VStack(alignment: .leading, spacing: 18) {
      heading("Global access")
      Text("Turn on global access to use a shortcut while another app is active.")
        .foregroundStyle(.secondary)
      VStack(spacing: 12) {
        ForEach(shortcuts.indices, id: \.self) { index in
          if index > 0 { Divider() }
          ShortcutControl(shortcut: shortcuts[index])
        }
      }
      .padding(20)
      .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 16))
      heading("In Afterglow")
      VStack(spacing: 12) {
        shortcutRow("Show Controls", keys: "⇧⌘K")
        Divider()
        shortcutRow("Back", keys: "⌘[")
        Divider()
        shortcutRow("Toggle Full Screen", keys: "⌘F")
      }
      .padding(20)
      .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 16))
      Spacer(minLength: 0)
    }
    .toggleStyle(.switch)
    .tint(Color.accentColor)
  }

  private func shortcutRow(_ title: String, keys: String) -> some View {
    HStack {
      Text(title)
      Spacer()
      ShortcutKeys(keys: keys)
    }
  }

  private func heading(_ title: String) -> some View {
    Text(title).font(.headline).accessibilityAddTraits(.isHeader)
  }

  private func panelButton(_ title: String, _ panel: DisplayPanels.Panel, icon: String) -> some View {
    Button {
      if panel == .map { panels.previewMap() } else { panels.presented = panel }
    } label: {
      HStack(spacing: 10) {
        Image(systemName: icon).frame(width: 20)
        Text(title)
        Spacer()
        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
      }
      .padding(.horizontal, 12).frame(height: 38)
      .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private func transportButton(_ title: String, icon: String, action: TransportAction) -> some View {
    Button(title, systemImage: icon) { model.transport(action) }
      .labelStyle(.iconOnly)
      .help(title)
      .disabled(model.source == nil)
  }
}

struct ControlsBackButton: View {
  let action: () -> Void

  var body: some View {
    Button("Back", systemImage: "chevron.left", action: action)
      .keyboardShortcut("[", modifiers: .command)
  }
}

private struct ShortcutKeys: View {
  let keys: String

  var body: some View {
    HStack(spacing: 4) {
      ForEach(Array(keys), id: \.self) { key in
        Text(String(key)).font(.system(size: 14, weight: .medium))
          .frame(width: 30, height: 28)
          .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(keys)
  }
}

private struct ShortcutControl: View {
  @ObservedObject var shortcut: FocusShortcut

  var body: some View {
    HStack {
      VStack(alignment: .leading, spacing: 3) {
        Text(shortcut.actionLabel)
        if shortcut.isEnabled && !shortcut.isRegistered {
          Text(shortcut.status).font(.caption).foregroundStyle(Theme.amber)
        }
      }
      Spacer()
      ShortcutKeys(keys: shortcut.keyLabel)
      Toggle("Global access for \(shortcut.actionLabel)", isOn: Binding(
        get: { shortcut.isEnabled }, set: { shortcut.setEnabled($0) }))
        .labelsHidden().frame(width: 72)
        .help(shortcut.status)
    }
  }
}
