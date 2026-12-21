import Foundation

enum RandomLyricLayout {
  static func columns(for count: Int) -> Int {
    min(count, count <= 6 ? 3 : count > 12 ? 6 : 4)
  }

  static func labelWidth(count: Int, size: CGSize) -> Double {
    max(40, size.width / Double(max(1, columns(for: count))) - 18)
  }

  static func labelScale(count: Int, size: CGSize) -> Double {
    guard count > 0 else { return 1 }
    let rows = (count + columns(for: count) - 1) / columns(for: count)
    let font = max(22, min(size.width / (count > 12 ? 37 : 29), 38) * 1.5)
    let top = min(size.height * 0.55, max(size.height * 0.15, font * 1.25 + 12))
    let bottom = max(top, size.height - max(5, size.height * 0.1))
    return min(1, (bottom - top) / Double(rows) / 82)
  }

  /// Seed once per lyric page so the graph holds its shape as words light up.
  static func points(count: Int, size: CGSize, seed: UInt64) -> [CGPoint] {
    guard count > 0 else { return [] }
    var random = Generator(state: seed)
    let columns = columns(for: count)
    let width = max(0, size.width)
    let height = max(0, size.height)
    let columnWidth = width / Double(columns)
    let labelWidth = min(columnWidth, max(40, columnWidth - 18))
    let fontSize = max(22, min(width / (count > 12 ? 37 : 29), 38) * 1.5)
    let top = min(height * 0.55, max(height * 0.15, fontSize * 1.25 + 12))
    let bottom = max(top, height - max(5, height * 0.1))
    let minRows = (count + columns - 1) / columns
    let clearance = min(82.0, (bottom - top) / Double(minRows))
    let extraRowFits = bottom - top >= Double(minRows + 1) * 82
    let addRow = count >= 8 && extraRowFits && random.unit() < 0.65
    let rows = minRows + (addRow ? 1 : 0)

    // Keep rows balanced: a short phrase must not collapse into a crowded
    // four-word row beside a single isolated word. Only geometry is shuffled.
    var lengths = (0..<rows).map { count / rows + ($0 < count % rows ? 1 : 0) }
    lengths.shuffle(using: &random)

    let bandHeight = (bottom - top) / Double(rows)
    // Keep adjacent row label envelopes apart even at the largest highlight.
    let stagger = max(0, bandHeight - clearance)
    var result: [CGPoint] = []
    for (row, length) in lengths.enumerated() {
      // Randomly divide the free width between the margins and inter-word gaps.
      // Reserving a full label width per word also protects long words at active size.
      let weights = (0...length).map { gap in
        gap == 0 || gap == length ? 0.06 + random.unit() * 0.12 : 0.35 + pow(random.unit(), 2) * 2.8
      }
      let unitWidth = max(0, width - Double(length) * labelWidth) / weights.reduce(0, +)
      // Shuffle heights instead of repeating alternating high/low rows.
      // Keep both extremes occupied so a sparse phrase still fills the canvas.
      var heights = (0..<length).map { i -> Double in
        guard length > 1 else { return random.unit() - 0.5 }
        if i == 0 { return -0.5 }
        if i == length - 1 { return 0.5 }
        return random.unit() - 0.5
      }
      heights.shuffle(using: &random)
      let reverse = random.unit() < 0.5
      var rowPoints: [CGPoint] = []
      var x = labelWidth / 2
      for column in 0..<length {
        x += weights[column] * unitWidth
        let y = top + (Double(row) + 0.5) * bandHeight + stagger * heights[column]
        rowPoints.append(CGPoint(x: x, y: y))
        x += labelWidth
      }
      // Placement may reverse, but the array still indexes the original words:
      // the shared playback clock continues highlighting them in song order.
      result.append(contentsOf: reverse ? Array(rowPoints.reversed()) : rowPoints)
    }
    return result
  }

  /// SplitMix64 provides a repeatable stream even for consecutive line seeds.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      state &+= 0x9E3779B97F4A7C15
      var bits = state
      bits = (bits ^ (bits >> 30)) &* 0xBF58476D1CE4E5B9
      bits = (bits ^ (bits >> 27)) &* 0x94D049BB133111EB
      bits ^= bits >> 31
      return bits
    }

    mutating func unit() -> Double {
      Double(next() >> 11) / 9_007_199_254_740_992
    }
  }
}
