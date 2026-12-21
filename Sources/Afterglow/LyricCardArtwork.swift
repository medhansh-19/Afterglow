import AfterglowCore
import SwiftUI

enum LyricCardStyle: String { case text, graph }

struct LyricCardGraphSource {
  let lines: [LyricLine]
  let selected: [Int]
  let occurrences: LyricPatternOccurrences
  let chorusMemory: ChorusMemory?
}

struct LyricCardArtwork: View {
  let excerpt: SavedLyricExcerpt
  let style: LyricCardStyle
  var layout = LyricLayoutMode.classic
  var marker = LyricMarker.diamond
  var markerEmoji = "✨"
  var lyricTint: Color?
  var graphSource: LyricCardGraphSource?
  private var accent: Color { Color(red: excerpt.red, green: excerpt.green, blue: excerpt.blue) }
  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      HStack {
        Text("AFTERGLOW").font(.system(size: 11, weight: .medium, design: .rounded)).tracking(4)
        Spacer()
        Image(systemName: "waveform.path").font(.system(size: 20))
      }.foregroundStyle(accent)
      Spacer(minLength: 0)
      if style == .graph {
        LyricCardGraph(text: excerpt.text, tint: lyricTint ?? accent,
            layout: layout, marker: marker, markerEmoji: markerEmoji, source: graphSource)
          .frame(height: 345)
      } else {
        Text(excerpt.text)
          .font(.system(size: 30, weight: .medium, design: .rounded))
          .lineSpacing(8).foregroundStyle(Theme.text)
          .minimumScaleFactor(0.55)
          .frame(maxWidth: .infinity, maxHeight: 345, alignment: .leading)
      }
      Spacer(minLength: 0)
      HStack(spacing: 0) {
        ForEach(0..<8) { index in
          Diamond().fill(accent.opacity(index == 3 ? 1 : 0.45)).frame(width: 6, height: 6)
          if index < 7 { Rectangle().fill(accent.opacity(0.3)).frame(height: 1) }
        }
      }.frame(width: 180).accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 6) {
        Text(excerpt.track.title).font(.system(size: 20, weight: .semibold, design: .rounded)).lineLimit(2)
        Text(excerpt.track.artist).font(.system(size: 15)).lineLimit(2)
        if !excerpt.track.album.isEmpty {
          Text(excerpt.track.album).font(.system(size: 12)).foregroundStyle(Theme.secondary).lineLimit(2)
        }
      }.foregroundStyle(Theme.text)
    }
    .padding(42).frame(width: 540, height: 675)
    .background {
      ZStack(alignment: .topLeading) {
        Theme.background
        LinearGradient(colors: [accent.opacity(0.24), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
      }
    }
    .overlay { RoundedRectangle(cornerRadius: 18).stroke(accent.opacity(0.5), lineWidth: 1).padding(16) }
    .environment(\.colorScheme, .dark)
  }
}

/// A card fits each selected lyric page into a still of the display graph.
private struct LyricCardGraph: View {
  let text: String
  let tint: Color
  let layout: LyricLayoutMode
  let marker: LyricMarker
  let markerEmoji: String
  let source: LyricCardGraphSource?

  var body: some View {
    let lines = source?.lines ?? text.split(whereSeparator: \.isNewline).map { LyricLine(time: 0, text: String($0)) }
    let occurrences = source?.occurrences ?? LyricPatternOccurrences(lines: lines)
    let capacity = LyricWordPage.defaultPageSize
    let pages = (source?.selected ?? Array(lines.indices)).flatMap { index in
      let prepared = LyricWordPage.Prepared(line: lines[index])
      return stride(from: 0, to: prepared.wordCount, by: capacity).map { start in
        (words: prepared.words(in: start..<(start + capacity)),
          occurrence: occurrences.ordinal(line: index, pageStart: start),
          identity: index &* 31 &+ start,
          seed: source?.chorusMemory?.layoutSeed(for: index, pageStart: start))
      }
    }
    GeometryReader { geometry in
      let rowHeight = geometry.size.height / CGFloat(max(1, pages.count))
      VStack(spacing: 0) {
        ForEach(pages.indices, id: \.self) { index in
          let page = pages[index]
          let columns = page.words.count > 12 ? 6 : 4
          let rows = (page.words.count + columns - 1) / columns
          let designSize = CGSize(width: geometry.size.width, height: max(rowHeight, 185, 90 + 52 * CGFloat(rows)))
          LyricGraph(words: page.words, active: page.words.indices.last, lineFocus: true,
            tint: tint, reduceMotion: true, size: designSize, marker: marker, markerEmoji: markerEmoji,
            mode: layout, playing: false, occurrence: page.occurrence,
            songOpening: lines.first?.text ?? "", pageIdentity: page.identity, layoutSeed: page.seed,
            fittedHeight: rowHeight)
            .frame(width: geometry.size.width, height: rowHeight)
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.accessibilityLabel(text)
  }
}
