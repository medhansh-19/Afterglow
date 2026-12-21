import AppKit
@main struct Check {
  static func main() {
    var checks = 0
    for size in [CGSize(width: 656, height: 290), CGSize(width: 1352, height: 600), CGSize(width: 2200, height: 660)] {
      for count in 1...24 {
        var variations = Set<String>()
        var reversals = false
        for seed in 0..<100 {
          let points = RandomLyricLayout.points(count: count, size: size, seed: UInt64(seed))
          precondition(points.count == count)
          variations.insert(points.map { "\(Int($0.x.rounded())),\(Int($0.y.rounded()))" }.joined(separator: ";"))
          reversals = reversals || zip(points, points.dropFirst()).contains { pair in pair.0.x > pair.1.x }
          precondition(points == RandomLyricLayout.points(count: count, size: size, seed: UInt64(seed)))
          let columns = RandomLyricLayout.columns(for: count)
          let width = max(40, size.width / Double(columns) - 18)
          let font = max(22, min(size.width / (count > 12 ? 37 : 29), 38) * 1.5)
          let top = min(size.height * 0.55, max(size.height * 0.15, font * 1.25 + 12))
          let bottom = max(top, size.height - max(5, size.height * 0.1))
          let scale = min(1, (bottom - top) / Double((count + columns - 1) / columns) / 82)
          let boxes = points.map { CGRect(x: $0.x - width / 2, y: $0.y - 82 * scale, width: width, height: 70 * scale) }
          for i in boxes.indices {
            precondition(boxes[i].minX >= -0.01 && boxes[i].maxX <= size.width + 0.01)
            for j in boxes.indices where j > i {
              precondition(!boxes[i].intersects(boxes[j]), "overlap \(size) \(count) \(seed)")
            }
          }
          if count >= 4 && size.width >= 650 && size.height >= 290 {
            let span = points.map(\.x).max()! - points.map(\.x).min()!
            precondition(span > size.width * 0.45, "unused horizontal space \(count) \(seed)")
          }
          if count == 5 {
            let span = points.map(\.y).max()! - points.map(\.y).min()!
            precondition(span > size.height * 0.3, "short phrase collapsed vertically")
          }
          checks += 1
        }
        precondition(variations.count > 20, "different pages must produce varied arrangements")
        if count >= 2 { precondition(reversals, "random paths should vary their horizontal direction") }
      }
    }
    print("Passed \(checks) random layout configurations")
  }
}
