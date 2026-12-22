// Reserve the largest highlight for every word, independently of playback.
// Fit the font uniformly: SVG textLength stretches glyphs horizontally.
export function fitGraphLabels(words, points, widths, { font, restingRatio, offset, width, height, padding = 3, measure }) {
  measure ||= (word, size) => ({ width: [...word].length * size * .65, ascent: size * .85, descent: size * .2 });
  const labels = words.map((word, i) => {
    const point = points[i], y = Math.max(padding + 1, point.y - offset);
    const metrics = measure(word, font);
    const available = Math.max(1, Math.min(widths[i] - padding * 2, 2 * Math.min(point.x, width - point.x) - padding * 2));
    const scale = Math.max(.001, Math.min(1, available / Math.max(1, metrics.width),
      (y - padding) / Math.max(1, metrics.ascent), (height - y - padding) / Math.max(1, metrics.descent)));
    return { x: point.x, y, font: font * scale, metrics, scale };
  });
  const bounds = label => ({
    x: label.x - label.metrics.width * label.scale / 2 - padding,
    y: label.y - label.metrics.ascent * label.scale - padding,
    width: label.metrics.width * label.scale + padding * 2,
    height: (label.metrics.ascent + label.metrics.descent) * label.scale + padding * 2,
  });
  // The Mac geometry assumes default text size. Larger text and different
  // Windows font metrics must still fit at all highlight positions.
  for (let pass = 0; pass < 40; pass++) {
    const crowded = new Set();
    labels.forEach((a, i) => labels.slice(i + 1).forEach((b, j) => {
      const ra = bounds(a), rb = bounds(b);
      if (ra.x < rb.x + rb.width && ra.x + ra.width > rb.x && ra.y < rb.y + rb.height && ra.y + ra.height > rb.y) {
        crowded.add(i); crowded.add(i + j + 1);
      }
    }));
    if (!crowded.size) break;
    for (const i of crowded) { labels[i].scale *= .9; labels[i].font *= .9; }
  }
  return labels.map(label => ({ x: label.x, y: label.y, font: label.font, restingFont: label.font * restingRatio }));
}
