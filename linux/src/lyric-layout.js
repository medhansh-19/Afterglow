// Geometry ported from release/mac at 6bb1c00: RandomLyricLayout.swift,
// StarPatternLayout.swift and Constellation.swift. Coordinates use viewport pixels.
const shortFigures = {
  1: [[.5]], 2: [[.72,.26],[.28,.70]], 3: [[.70,.19,.60],[.24,.80,.43]],
  4: [[.64,.29,.55,.24],[.26,.49,.80,.36]],
  5: [[.18,.79,.33,.87,.21],[.83,.37,.10,.41,.72]],
  6: [[.19,.50,.76,.72,.47,.13],[.73,.51,.19,.39,.69,.57]],
  7: [[.19,.34,.56,.44,.82,.70,.27],[.72,.25,.57,.44,.30,.77,.62]],
  8: [[.60,.35,.13,.34,.65,.83,.59,.31],[.20,.42,.68,.88,.57,.34,.16,.43]],
};
export const randomColumns = count => Math.min(count, count <= 6 ? 3 : count > 12 ? 6 : 4);
const activeFont = (count, width) => Math.max(22, Math.min(width / (count > 12 ? 37 : 29),38) * 1.5);
const labelHeight = (count, width) => activeFont(count, width) * 1.2;

function generator(seed) {
  let state = BigInt.asUintN(64, BigInt(Math.trunc(Number(seed) || 0)));
  return () => {
    state = BigInt.asUintN(64, state + 0x9E3779B97F4A7C15n);
    let bits = state;
    bits = BigInt.asUintN(64, (bits ^ (bits >> 30n)) * 0xBF58476D1CE4E5B9n);
    bits = BigInt.asUintN(64, (bits ^ (bits >> 27n)) * 0x94D049BB133111EBn);
    bits ^= bits >> 31n;
    return Number(bits >> 11n) / 9007199254740992;
  };
}
function shuffle(values, unit) {
  for (let i = values.length - 1; i > 0; i--) {
    const j = Math.floor(unit() * (i + 1));
    [values[i], values[j]] = [values[j], values[i]];
  }
  return values;
}
// Swift Hasher is process-specific. Use a stable UI seed so seeking/relaunching
// the same song/page does not reshuffle Windows lyrics.
export function lyricPageSeed(page, opening = '') {
  let value = 2166136261;
  for (const char of `${page}:${opening}`.normalize('NFC')) value = Math.imul(value ^ char.codePointAt(0),16777619) >>> 0;
  return value;
}
export function classicPoints(count, width, height, seed = null) {
  if (!count) return [];
  const columns = Math.min(count, count > 12 ? 6 : 4), rows = Math.ceil(count / columns);
  const variant = seed == null ? 0 : Math.abs(seed % 5), direction = variant % 2 === 0 ? 1 : -1;
  const amplitude = seed == null ? 1 : .65 + variant * .13;
  return Array.from({length:count},(_,i) => {
    const row = Math.floor(i / columns), col = i % columns, occupied = Math.min(columns,count - row * columns);
    const rowHeight = height / Math.max(2,rows);
    return {x: width * (col + .5 + (columns - occupied) / 2) / columns,
      y: height / 2 + (row - (rows - 1) / 2) * rowHeight * .8 + (col % 2 === 0 ? -1 : 1) * direction * Math.min(rowHeight * .22,42) * amplitude};
  });
}
export function randomLabelScale(count, width, height) {
  if (!count) return 1;
  const rows = Math.ceil(count / randomColumns(count));
  const top = Math.min(height * .55,Math.max(height * .15,activeFont(count,width) * 1.25 + 12));
  const bottom = Math.max(top,height - Math.max(5,height * .1));
  return Math.min(1,(bottom - top) / rows / 82);
}
export function randomPoints(count, width, height, seed) {
  if (!count) return [];
  const unit = generator(seed), columns = randomColumns(count), columnWidth = width / columns;
  const labelWidth = Math.min(columnWidth,Math.max(40,columnWidth - 18));
  const top = Math.min(height * .55,Math.max(height * .15,activeFont(count,width) * 1.25 + 12));
  const bottom = Math.max(top,height - Math.max(5,height * .1));
  const minRows = Math.ceil(count / columns), clearance = Math.min(82,(bottom - top) / minRows);
  const addRow = count >= 8 && bottom - top >= (minRows + 1) * 82 && unit() < .65;
  const rows = minRows + Number(addRow), bandHeight = (bottom - top) / rows, stagger = Math.max(0,bandHeight - clearance);
  const lengths = shuffle(Array.from({length:rows},(_,i) => Math.floor(count / rows) + Number(i < count % rows)),unit);
  const points = [];
  lengths.forEach((length,row) => {
    const weights = Array.from({length:length + 1},(_,i) => i === 0 || i === length ? .06 + unit() * .12 : .35 + unit() ** 2 * 2.8);
    const unitWidth = Math.max(0,width - length * labelWidth) / weights.reduce((a,b) => a + b,0);
    const heights = shuffle(Array.from({length},(_,i) => length <= 1 ? unit() - .5 : i === 0 ? -.5 : i === length - 1 ? .5 : unit() - .5),unit);
    const reverse = unit() < .5, rowPoints = [];
    let x = labelWidth / 2;
    for (let column = 0; column < length; column++) {
      x += weights[column] * unitWidth;
      rowPoints.push({x,y:top + (row + .5) * bandHeight + stagger * heights[column]});
      x += labelWidth;
    }
    points.push(...(reverse ? rowPoints.reverse() : rowPoints));
  });
  return points;
}
export function starPoints(count, width, height, occurrence = 0) {
  if (!count) return [];
  const variant = Math.max(0,occurrence) % 2;
  const profile = variant === 0 ? [.35,.10,.30,.63,.86,.62,.40,.18] : [.60,.79,.56,.33,.13,.29,.67,.80];
  const elevations = shortFigures[count]?.[variant % shortFigures[count].length] || Array.from({length:count},(_,i) => {
    const progress = i / (count - 1) * (profile.length - 1), lower = Math.min(Math.floor(progress),profile.length - 2), fraction = progress - lower;
    return Math.min(1,Math.max(0,profile[lower] + (profile[lower + 1] - profile[lower]) * fraction + ((i + variant) % 2 === 0 ? -.18 : .18)));
  });
  const inset = Math.min(width * .11,85), top = Math.min(height * .42,68), bottom = Math.min(height * .12,28);
  const points = elevations.map((elevation,i) => ({x:inset + (count === 1 ? .5 : i / (count - 1)) * (width - 2 * inset),y:top + elevation * (height - top - bottom)}));
  const order = points.map((_,i) => i).sort((a,b) => points[a].x - points[b].x), clearance = labelHeight(count,width);
  const followers = Array.from({length:count},() => []), depth = Array(count).fill(0);
  for (let position = order.length - 1; position >= 0; position--) {
    const i = order[position], remaining = order.slice(position + 1);
    followers[i] = remaining.filter(j => Math.abs(points[i].y - points[j].y) < clearance).map(index => ({index,gap:1}));
    if (remaining.length) followers[i].push({index:remaining[0],gap:0});
    depth[i] = Math.max(0,...followers[i].map(({index,gap}) => depth[index] + gap));
  }
  const spacing = Math.min(width / (Math.max(...depth) + 1),width * .15), lower = Array(count).fill(spacing / 2);
  for (const i of order) {
    points[i].x = Math.min(width - spacing * (depth[i] + .5),Math.max(lower[i],points[i].x));
    for (const {index,gap} of followers[i]) lower[index] = Math.max(lower[index],points[i].x + gap * spacing);
  }
  return points;
}
export function starLabelWidth(index, points, width) {
  const point = points[index], fontHeight = labelHeight(points.length,width);
  let available = Math.min(2 * Math.min(point.x,width - point.x),width / Math.min(4,points.length));
  points.forEach((other,i) => { if (i !== index && Math.abs(other.y - point.y) < fontHeight) available = Math.min(available,Math.abs(other.x - point.x) - 4); });
  return Math.max(1,available);
}
