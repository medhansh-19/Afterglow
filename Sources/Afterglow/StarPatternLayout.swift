import CoreGraphics

/// Points appear in lyric order so the star can trace the figure in one stroke.
enum StarPatternLayout {
  private static let shortFigures: [Int: [[CGFloat]]] = [
    1: [[0.5]],
    2: [[0.72, 0.26], [0.28, 0.70]],
    3: [[0.70, 0.19, 0.60], [0.24, 0.80, 0.43]],
    4: [[0.64, 0.29, 0.55, 0.24], [0.26, 0.49, 0.80, 0.36]],
    // Cassiopeia's W and the open roofline of Cepheus.
    5: [[0.18, 0.79, 0.33, 0.87, 0.21], [0.83, 0.37, 0.10, 0.41, 0.72]],
    6: [[0.19, 0.50, 0.76, 0.72, 0.47, 0.13], [0.73, 0.51, 0.19, 0.39, 0.69, 0.57]],
    7: [[0.19, 0.34, 0.56, 0.44, 0.82, 0.70, 0.27], [0.72, 0.25, 0.57, 0.44, 0.30, 0.77, 0.62]],
    8: [[0.60, 0.35, 0.13, 0.34, 0.65, 0.83, 0.59, 0.31],
        [0.20, 0.42, 0.68, 0.88, 0.57, 0.34, 0.16, 0.43]],
  ]

  private static func heights(count: Int, occurrence: Int) -> [CGFloat] {
    let variant = occurrence % 2
    if let options = shortFigures[count] { return options[variant % options.count] }

    // A single long curve spans the canvas. Alternating elevations give neighboring
    // labels room while keeping the route in left-to-right lyric order.
    let profile: [CGFloat] = variant == 0
      ? [0.35, 0.10, 0.30, 0.63, 0.86, 0.62, 0.40, 0.18]
      : [0.60, 0.79, 0.56, 0.33, 0.13, 0.29, 0.67, 0.80]
    return (0..<count).map { i in
      let progress = CGFloat(i) / CGFloat(count - 1) * CGFloat(profile.count - 1)
      let lower = min(Int(progress), profile.count - 2)
      let fraction = progress - CGFloat(lower)
      let elevation = profile[lower] + (profile[lower + 1] - profile[lower]) * fraction
      let bend: CGFloat = (i + variant).isMultiple(of: 2) ? -0.18 : 0.18
      return min(1, max(0, elevation + bend))
    }
  }

  static func points(count: Int, size: CGSize, occurrence: Int) -> [CGPoint] {
    guard count > 0 else { return [] }
    let width = max(0, size.width)
    let height = max(0, size.height)
    let inset = min(width * 0.11, 85)
    let top = min(height * 0.42, 68)
    let bottom = min(height * 0.12, 28)
    var points = heights(count: count, occurrence: max(0, occurrence)).enumerated().map { i, elevation in
      let x = count == 1 ? 0.5 : CGFloat(i) / CGFloat(count - 1)
      return CGPoint(x: inset + x * (width - 2 * inset), y: top + elevation * (height - top - bottom))
    }
    // On shallow windows, stars at slightly different heights may share a line
    // of text. Open horizontal space between just those neighbors. Preserve the
    // order of their x coordinates so a lid or wing keeps its silhouette.
    let order = points.indices.sorted { points[$0].x < points[$1].x }
    let clearance = labelHeight(count: count, width: width)
    var followers = Array(repeating: [(index: Int, gap: Int)](), count: count)
    var depth = Array(repeating: 0, count: count)
    for (position, i) in order.enumerated().reversed() {
      let remaining = order.dropFirst(position + 1)
      followers[i] = remaining.filter { abs(points[i].y - points[$0].y) < clearance }
        .map { (index: $0, gap: 1) }
      // Even when two labels sit on different levels, keep their left-to-right order.
      if let next = remaining.first { followers[i].append((index: next, gap: 0)) }
      depth[i] = followers[i].map { depth[$0.index] + $0.gap }.max() ?? 0
    }
    let spacing = min(width / CGFloat((depth.max() ?? 0) + 1), width * 0.15)
    var lowerBound = Array(repeating: spacing / 2, count: count)
    for i in order {
      let upperBound = width - spacing * (CGFloat(depth[i]) + 0.5)
      points[i].x = min(upperBound, max(lowerBound[i], points[i].x))
      for (next, gap) in followers[i] {
        lowerBound[next] = max(lowerBound[next], points[i].x + CGFloat(gap) * spacing)
      }
    }
    return points
  }

  private static func labelHeight(count: Int, width: CGFloat) -> CGFloat {
    max(22, min(38, width / (count > 12 ? 37 : 29)) * 1.5) * 1.2
  }

  static func labelWidth(at index: Int, points: [CGPoint], size: CGSize) -> CGFloat {
    let point = points[index]
    let fontHeight = labelHeight(count: points.count, width: size.width)
    let edgeClearance = 2 * min(point.x, size.width - point.x)
    var available = min(edgeClearance, size.width / CGFloat(min(4, points.count)))
    for (otherIndex, other) in points.enumerated() where index != otherIndex {
      if abs(other.y - point.y) < fontHeight {
        available = min(available, abs(other.x - point.x) - 4)
      }
    }
    return max(1, available)
  }
}
