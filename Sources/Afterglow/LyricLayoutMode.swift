import AfterglowCore

enum LyricLayoutMode: String, CaseIterable {
  static let key = "afterglow.lyricLayout"
  case classic = "Classic"
  case random = "Random"
  case constellation = "Constellation"
}

/// The same-sized pages cycle through their star maps in song order, including after a seek.
struct LyricPatternOccurrences {
  private let byLine: [[Int]]

  init(lines: [LyricLine]) {
    let capacity = LyricWordPage.defaultPageSize
    var counts: [Int: Int] = [:]
    byLine = lines.map { line in
      guard LyricScene.isVocal(line) else { return [] }
      let words = LyricWordPage.Prepared(line: line).wordCount
      return stride(from: 0, to: words, by: capacity).map { start in
        let size = min(capacity, words - start)
        let ordinal = counts[size, default: 0]
        counts[size] = ordinal + 1
        return ordinal
      }
    }
  }

  func ordinal(line: Int, pageStart: Int) -> Int {
    let page = pageStart / LyricWordPage.defaultPageSize
    guard byLine.indices.contains(line), byLine[line].indices.contains(page) else { return 0 }
    return byLine[line][page]
  }
}
