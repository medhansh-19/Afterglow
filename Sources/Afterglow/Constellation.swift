import AfterglowCore
import SwiftUI

struct Constellation: View {
  let lines: [LyricLine]
  let position: Double
  let duration: Double
  let tint: Color
  let reduceMotion: Bool
  let estimatedWords: Bool
  let beatFrame: BeatFrame
  let liveBeats: Bool
  let playing: Bool
  var waveWidth: Double? = nil
  var waveHeight: Double? = nil
  var marker: LyricMarker = .diamond
  var markerEmoji: String = "✨"
  var patternOccurrences = LyricPatternOccurrences(lines: [])
  var chorusMemory: ChorusMemory? = nil
  @AppStorage(LyricLayoutMode.key) private var layoutMode = LyricLayoutMode.classic
  @State private var pageCache = LyricPageCache()

  var body: some View {
    GeometryReader { geometry in
      let scene = LyricScene.resolve(lines: lines, at: position, duration: duration)
      let index = scene.lineIndex
      let line = index.map { lines[$0] }
      let end = index.map { $0 + 1 < lines.count ? lines[$0 + 1].time : duration } ?? duration
      let vocal = line.map { position < min(end, $0.end ?? end) } ?? false
      let page = line.map {
        pageCache.resolve(line: $0, at: position, nextLineTime: end, estimated: estimatedWords)
      }
      let lineFocus = vocal && line?.words.isEmpty != false && !estimatedWords
      ZStack {
        // Keep one persistent wave clock across every lyric and gap.
        InstrumentalView(
          frame: beatFrame, live: liveBeats, playing: playing, tint: tint,
          reduceMotion: reduceMotion, visible: scene.waveOpacity > 0
        )
        .frame(
          width: max(geometry.size.width, waveWidth ?? geometry.size.width),
          height: waveHeight ?? geometry.size.height
        )
        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        .opacity(reduceMotion ? (scene.waveOpacity > 0 ? 1 : 0) : scene.waveOpacity)
        .accessibilityHidden(true)
        if let line, let page, !page.words.isEmpty {
          LyricGraph(
            words: page.words, active: page.activeIndex, lineFocus: lineFocus, tint: tint,
            reduceMotion: reduceMotion, size: geometry.size, marker: marker, markerEmoji: markerEmoji,
            mode: layoutMode, playing: layoutMode == .constellation && playing,
            occurrence: patternOccurrences.ordinal(line: index ?? 0, pageStart: page.range.lowerBound),
            songOpening: lines.first?.text ?? "",
            pageIdentity: (index ?? 0) &* 31 &+ page.range.lowerBound,
            layoutSeed: chorusMemory?.layoutSeed(for: index ?? 0, pageStart: page.range.lowerBound)
          ).equatable().id(line.id)
        }
      }
      // Line boundaries are clock events. Crossfading old lyrics would add visible latency.
      .transition(.identity)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(line?.text ?? "Instrumental passage")
    }
  }

}

/// A single current line per renderer keeps memory bounded and invalidates on text/timing edits.
@MainActor
private final class LyricPageCache {
  private var line: LyricLine?
  private var prepared: LyricWordPage.Prepared?
  func resolve(line: LyricLine, at position: Double, nextLineTime: Double, estimated: Bool) -> LyricWordPage {
    if self.line != line {
      self.line = line
      prepared = LyricWordPage.Prepared(line: line)
    }
    return prepared!.resolve(at: position, nextLineTime: nextLineTime, estimated: estimated)
  }
}

struct LyricGraph: View, Equatable {
  let words: [String]
  let active: Int?
  let lineFocus: Bool
  let tint: Color
  let reduceMotion: Bool
  let size: CGSize
  let marker: LyricMarker
  let markerEmoji: String
  let mode: LyricLayoutMode
  let playing: Bool
  let occurrence: Int
  let songOpening: String
  let pageIdentity: Int
  let layoutSeed: Int?
  var fittedHeight: CGFloat?

  var body: some View {
    let points = fitVertically(graphPoints)
    let activeSize = wordSize(true, width: size.width, count: words.count)
    let restingSize = wordSize(false, width: size.width, count: words.count)
    let fontScale = labelScale
    ZStack {
      if mode == .constellation {
        ConstellationTrace(points: points, active: active, tint: tint, animate: playing && !reduceMotion)
          .id(pageIdentity)
      } else {
        Canvas { context, _ in
          context.addFilter(.shadow(color: tint.opacity(0.45), radius: 5))
          for (from, to, emphasis) in graphEdges {
            var path = Path()
            path.move(to: points[from])
            path.addLine(to: points[to])
            let reached = lineFocus || max(from, to) <= (active ?? -1)
            switch emphasis {
            case .primary:
              context.stroke(path, with: .color(tint.opacity(reached ? 0.72 : 0.34)), lineWidth: 1.1)
            case .chord:
              context.stroke(path, with: .color(tint.opacity(0.36)), lineWidth: 0.85)
            case .crossing:
              context.stroke(path, with: .color(tint.opacity(0.27)), lineWidth: 0.8)
            }
          }
        }
        .opacity(mode == .random ? 0.65 : 1)
        .zIndex(-1)
        .accessibilityHidden(true)
      }
      ForEach(words.indices, id: \.self) { i in
        let columns = min(words.count, words.count > 12 ? 6 : 4)
        let labelWidth = mode == .constellation
          ? StarPatternLayout.labelWidth(at: i, points: points, size: size)
          : mode == .random ? RandomLyricLayout.labelWidth(count: words.count, size: size)
          : max(40, size.width / Double(columns) - 18)
        ZStack {
          Text(words[i])
            .font(
              .system(
                size: activeSize * fontScale,
                weight: .medium, design: .rounded)
            )
            .foregroundStyle(
              tint.opacity(i == active || lineFocus ? 1 : i < (active ?? -1) ? 0.78 : 0.48)
            )
            .shadow(
              color: tint.opacity(i == active ? 0.95 : lineFocus ? 0.38 : 0),
              radius: i == active ? 22 : 10
            )
            .lineLimit(1)
            .minimumScaleFactor(0.35)
            .frame(width: labelWidth, height: 70 * fontScale, alignment: .bottom)
            .scaleEffect(i == active ? 1 : restingSize / activeSize, anchor: .bottom)
            .position(x: points[i].x, y: points[i].y - labelOffset)
          if mode != .constellation {
            MarkerSymbol(marker: marker, emoji: markerEmoji, tint: tint)
              .opacity(i == active || lineFocus ? 1 : 0.45)
              .scaleEffect(i == active ? 1 : 4.0 / 7)
              .position(points[i])
          }
        }
        .zIndex(i == active ? 1 : 0)
        .animation(
          reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.14), value: active)
      }
      .accessibilityHidden(true)
    }
  }
  private enum EdgeEmphasis { case primary, chord, crossing }

  private var graphEdges: [(Int, Int, EdgeEmphasis)] {
    words.indices.dropFirst().flatMap { i -> [(Int, Int, EdgeEmphasis)] in
      var edges: [(Int, Int, EdgeEmphasis)] = [(i - 1, i, .primary)]
      if i > 2 { edges.append((i - 3, i, .chord)) }
      if i > 4 && i % 2 == 0 { edges.append((1, i, .crossing)) }
      return edges
    }
  }

  private var graphPoints: [CGPoint] {
    switch mode {
    case .classic:
      return layout(count: words.count, size: size)
    case .random:
      var hasher = Hasher()
      hasher.combine(layoutSeed ?? pageIdentity)
      hasher.combine(songOpening)
      let viewport = CGSize(width: size.width, height: fittedHeight.map { min(size.height, $0 + 30) } ?? size.height)
      return RandomLyricLayout.points(count: words.count, size: viewport,
        seed: UInt64(bitPattern: Int64(hasher.finalize())))
    case .constellation:
      // Find horizontal clearance at the card's actual row height.
      let viewport = CGSize(width: size.width, height: fittedHeight ?? size.height)
      return StarPatternLayout.points(count: words.count, size: viewport, occurrence: occurrence)
    }
  }

  private var labelScale: CGFloat {
    guard let fittedHeight else {
      guard mode == .random, !words.isEmpty else { return 1 }
      return RandomLyricLayout.labelScale(count: words.count, size: size)
    }
    let columns = words.count > 12 ? 6 : 4
    let rows = mode == .constellation ? 1 : (words.count + columns - 1) / columns
    return min(1, fittedHeight / CGFloat(28 + 56 * max(0, rows - 1)))
  }

  private var labelOffset: CGFloat {
    fittedHeight == nil ? (mode == .random ? 47 * labelScale : 47) : 40 * labelScale
  }

  /// Card rows keep their full width while fitting labels and markers vertically.
  private func fitVertically(_ points: [CGPoint]) -> [CGPoint] {
    guard let fittedHeight, let low = points.map(\.y).min(), let high = points.map(\.y).max() else {
      return points
    }
    let top = (wordSize(true, width: size.width, count: words.count) + 7) * labelScale
    let bottom = max(top, fittedHeight - 11)
    let middle = (top + bottom) / 2
    let scale = min(1, (bottom - top) / max(1, high - low))
    return points.map { CGPoint(x: $0.x, y: middle + ($0.y - (low + high) / 2) * scale) }
  }

  private func wordSize(_ active: Bool, width: Double, count: Int) -> Double {
    let base = min(width / (count > 12 ? 37 : 29), 38)
    return active ? max(22, base * 1.5) : max(14, base)
  }

  /// Columns keep labels apart; alternating heights draw the crossing constellation.
  private func layout(count: Int, size: CGSize) -> [CGPoint] {
    guard count > 0 else { return [] }
    let columns = min(count, count > 12 ? 6 : 4)
    let rows = Int(ceil(Double(count) / Double(columns)))
    // Small column-height variations give passages their own silhouette without
    // moving words out of reading order or reducing label spacing.
    let variant = layoutSeed.map { abs($0 % 5) } ?? 0
    let direction = variant % 2 == 0 ? 1.0 : -1.0
    let amplitude = layoutSeed == nil ? 1.0 : 0.65 + Double(variant) * 0.13
    return (0..<count).map { i in
      let row = i / columns
      let col = i % columns
      let occupied = min(columns, count - row * columns)
      let x = size.width * (Double(col) + 0.5 + Double(columns - occupied) / 2) / Double(columns)
      let rowHeight = size.height / Double(max(2, rows))
      let y =
        size.height / 2 + (Double(row) - Double(rows - 1) / 2) * rowHeight * 0.8
        + (col % 2 == 0 ? -1.0 : 1.0) * direction * min(rowHeight * 0.22, 42) * amplitude
      return CGPoint(x: x, y: y)
    }
  }
}

/// A single animated index controls both the pencil stroke and its star.
private struct ConstellationTrace: View {
  let points: [CGPoint]
  let active: Int?
  let tint: Color
  let animate: Bool
  @State private var progress: Double

  init(points: [CGPoint], active: Int?, tint: Color, animate: Bool) {
    self.points = points
    self.active = active
    self.tint = tint
    self.animate = animate
    _progress = State(initialValue: Double(active ?? 0))
  }

  var body: some View {
    ConstellationStroke(points: points, progress: progress, tint: tint)
      .onChange(of: active) { previous, current in
        guard let current else { return }
        let sequential = current == Int(progress) + 1 && (previous == nil || previous == current - 1)
        withAnimation(animate && sequential ? .timingCurve(0.23, 0.72, 0.32, 1, duration: 0.18) : nil) {
          progress = Double(current)
        }
      }
      .onChange(of: animate) { _, moving in
        if !moving, let active { withAnimation(nil) { progress = Double(active) } }
      }
      .accessibilityHidden(true)
  }
}

private struct ConstellationStroke: View, Animatable {
  let points: [CGPoint]
  nonisolated var progress: Double
  let tint: Color

  nonisolated var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  var body: some View {
    let index = min(max(0, Int(progress)), points.count - 1)
    let start = points[index]
    let end = points[min(index + 1, points.count - 1)]
    let fraction = progress - Double(index)
    let tip = CGPoint(x: start.x + (end.x - start.x) * fraction,
                      y: start.y + (end.y - start.y) * fraction)
    ZStack {
      Canvas { context, _ in
        var guide = Path()
        guide.addLines(points)
        context.stroke(guide, with: .color(tint.opacity(0.23)), lineWidth: 1)
        var trail = Path()
        trail.addLines(Array(points.prefix(index + 1)) + [tip])
        var glow = context
        glow.addFilter(.shadow(color: tint.opacity(0.65), radius: 6))
        glow.stroke(trail, with: .color(tint.opacity(0.82)),
                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
      }
      ForEach(points.indices, id: \.self) { node in
        MarkerShape(marker: .star).fill(tint.opacity(node <= index ? 0.75 : 0.44))
          .frame(width: 8, height: 8).position(points[node])
      }
      MarkerShape(marker: .star).fill(tint)
        .frame(width: 21, height: 21)
        .shadow(color: tint.opacity(0.9), radius: 9)
        .position(tip)
    }
  }
}

struct Diamond: Shape {
  func path(in rect: CGRect) -> Path {
    Path { p in
      p.move(to: CGPoint(x: rect.midX, y: rect.minY))
      p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
      p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
      p.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
      p.closeSubpath()
    }
  }
}
