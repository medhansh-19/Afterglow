import { classicPoints, randomPoints, randomColumns, randomLabelScale, starPoints, starLabelWidth, lyricPageSeed } from "./lyric-layout.js";
import { fitGraphLabels } from "./lyric-labels.js";
// Ported from Sources/Afterglow/Constellation.swift: reading-order columns,
// alternating heights, connected diamond markers and one active word.
export const GRAPH_LINES = [
  ["Rainbow,", "waiting", "by", "my", "window"],
  ["Rainbow,", "singing", "at", "my", "door"],
  ["And", "it's", "all", "I", "know"],
  ["You're", "the", "afterglow"],
  ["That", "never", "fades"],
];
const escapeXml = (value) =>
  String(value).replace(
    /[<>&"']/g,
    (c) =>
      ({
        "<": "&lt;",
        ">": "&gt;",
        "&": "&amp;",
        '"': "&quot;",
        "'": "&apos;",
      })[c],
  );
export function graphSvgMarkup(
  words,
  {
    color = "currentColor",
    fontSize = 38,
    active = 0,
    height = 580,
    lineFocus = false,
    renderWidth = 1000,
    arrangementSeed = null,
    layout = "classic",
    occurrence = 0,
    pageIdentity = 0,
    songOpening = "",
    traceProgress = null,
    traceFrom = null,
    diamondScale = 1,
    measureWord = null,
    previousActive = null,
    transitionSeconds = .18,
  } = {},
) {
  const width = 1000, viewportWidth = Math.max(1,renderWidth), unitScale = width / viewportWidth;
  const viewportHeight = height / unitScale;
  const columns = layout === "random" ? randomColumns(words.length) : Math.min(words.length, words.length > 12 ? 6 : 4);
  const raw = layout === "constellation" ? starPoints(words.length,viewportWidth,viewportHeight,occurrence)
    : layout === "random" ? randomPoints(words.length,viewportWidth,viewportHeight,lyricPageSeed(arrangementSeed ?? pageIdentity,songOpening))
    : classicPoints(words.length,viewportWidth,viewportHeight,arrangementSeed);
  const labelScale = layout === "random" ? randomLabelScale(words.length,viewportWidth,viewportHeight) : 1;
  const points = raw.map((point,i) => ({word:words[i],x:point.x * unitScale,y:point.y * unitScale}));
  const widths = raw.map((_,i) => (layout === "constellation" ? starLabelWidth(i,raw,viewportWidth) : Math.max(40,viewportWidth / Math.max(1,columns) - 18)) * unitScale);
  const unit = 1000 / Math.max(1, renderWidth),
    base =
      Math.max(14, Math.min(renderWidth / (words.length > 12 ? 37 : 29), 38)) *
      unit,
    size = fontSize / 38;
  const activeFont = Math.max(22 * unit, base * 1.5) * size * labelScale;
  const labels = layout === 'classic' ? null : fitGraphLabels(words,points,widths,{
    font:activeFont, restingRatio:base * size * labelScale / activeFont,
    offset:25 * unit * labelScale, width, height, padding:3 * unit, measure:measureWord,
  });
  const edges = [];
  points.forEach((point, i) => {
    if (!i) return;
    edges.push([i - 1, i, lineFocus || i <= active ? 0.72 : 0.34, 1.1]);
    if (i > 2) edges.push([i - 3, i, 0.36, 0.85]);
    if (i > 4 && i % 2 === 0) edges.push([1, i, 0.27, 0.8]);
  });
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 ${height}" data-layout="${layout}" data-occurrence="${occurrence}" aria-hidden="true"><g class="lyric-connections">${layout === "constellation" ? constellationTrace(points,traceProgress ?? Math.max(0,active),color,unit,traceFrom,transitionSeconds) : `<g fill="none" stroke="${color}" opacity="${layout === "random" ? .65 : 1}">${edges.map(([a, b, opacity, w]) => `<path d="M${points[a].x} ${points[a].y}L${points[b].x} ${points[b].y}" opacity="${opacity}" stroke-width="${w}" vector-effect="non-scaling-stroke"/>`).join("")}</g>`}</g>${points
    .map((p, i) => {
      const current = i === active,
        opacity = current || lineFocus ? 1 : i < active ? 0.78 : 0.48;
      const polygon = (n, star = false) =>
        Array.from({ length: n }, (_, j) => {
          const a = (j * 2 * Math.PI) / n - Math.PI / 2,
            r = 5 * (star && j % 2 ? 0.44 : 1);
          return `${p.x + Math.cos(a) * r},${p.y + Math.sin(a) * r}`;
        }).join(" ");
      const label = labels?.[i];
      const fs = label ? (current ? label.font : label.restingFont) : (current ? Math.max(22 * unit, base * 1.5) : base) * size * labelScale;
      const previousSize = label && previousActive != null ? (i === previousActive ? label.font : label.restingFont) : fs;
      const fontAnimation = previousSize !== fs ? `<animate attributeName="font-size" from="${previousSize}" to="${fs}" dur="${Math.min(.14, transitionSeconds)}s" calcMode="spline" keyTimes="0;1" keySplines="0.16 1 0.3 1"/>` : '';
      return `<g class="ag-graph-node${current ? " is-active" : ""}" data-graph-word="${i}" style="color:${color};opacity:${opacity}"><text x="${p.x}" y="${label?.y ?? p.y - 25 * unit * labelScale}" text-anchor="middle" fill="currentColor" font-family="Manrope,system-ui,sans-serif" font-weight="500" font-size="${fs}" ${!label && p.word.length * fs * 0.54 > widths[i] ? `textLength="${widths[i]}" lengthAdjust="spacingAndGlyphs"` : ""} style="${current ? "filter:drop-shadow(0 0 22px currentColor)" : ""}">${escapeXml(p.word)}${fontAnimation}</text>${layout === "constellation" ? "" : `<path d="M${p.x} ${p.y - 7}l7 7-7 7-7-7Z" fill="currentColor" transform="translate(${p.x} ${p.y}) scale(${diamondScale * (current || lineFocus ? 1 : 4 / 7)}) translate(${-p.x} ${-p.y})"/><polygon class="ag-marker-triangle" points="${polygon(3)}" fill="currentColor"/><polygon class="ag-marker-star" points="${polygon(10, true)}" fill="currentColor"/><polygon class="ag-marker-octagon" points="${polygon(8)}" fill="currentColor"/><rect class="ag-marker-rectangle" x="${p.x - 5}" y="${p.y - 3.5}" width="10" height="7" fill="currentColor"/><circle class="ag-marker-circle" cx="${p.x}" cy="${p.y}" r="${current ? 5 : 3}" fill="currentColor"/><text class="ag-marker-sparkle" x="${p.x}" y="${p.y + 5}" text-anchor="middle" font-size="14">✨</text>`}</g>`;
    })
    .join("")}</svg>`;
}
function constellationTrace(points, progress, color, unit, from, transitionSeconds) {
  if (!points.length) return '';
  const index = Math.max(0,Math.min(points.length - 1,Math.floor(progress)));
  const pathFor = list => list.map((p,i) => `${i ? 'L' : 'M'}${p.x} ${p.y}`).join('');
  const path = pathFor(points), reached = pathFor(points.slice(0,index + 1));
  const previous = from == null ? index : Math.max(0,Math.min(index,from)), tip = points[index], start = points[previous];
  const animate = from != null && previous !== index;
  const startPath = pathFor([...points.slice(0,index),start]);
  const timing = `dur="${transitionSeconds}s" calcMode="spline" keyTimes="0;1" keySplines="0.23 0.72 0.32 1"`;
  const star = radius => Array.from({length:10},(_,i) => { const angle = i * Math.PI / 5 - Math.PI / 2, r = radius * (i % 2 ? .44 : 1); return `${Math.cos(angle) * r},${Math.sin(angle) * r}`; }).join(' ');
  return `<g class="constellation-trace"><path class="constellation-guide" d="${path}" fill="none" stroke="${color}" opacity=".23" stroke-width="1" vector-effect="non-scaling-stroke"/><path class="constellation-trail" d="${reached}" fill="none" stroke="${color}" opacity=".82" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" style="filter:drop-shadow(0 0 ${6 * unit}px ${color})" vector-effect="non-scaling-stroke">${animate ? `<animate attributeName="d" from="${startPath}" to="${reached}" ${timing}/>` : ''}</path>${points.map((p,i) => `<polygon class="constellation-star" data-star-node="${i}" points="${star(4 * unit)}" transform="translate(${p.x} ${p.y})" fill="${color}" opacity="${i <= index ? .75 : .44}"/>`).join('')}<g class="constellation-tip" data-trace-index="${index}" transform="translate(${tip.x} ${tip.y})">${animate ? `<animateTransform attributeName="transform" type="translate" from="${start.x} ${start.y}" to="${tip.x} ${tip.y}" ${timing}/>` : ''}<polygon points="${star(10.5 * unit)}" fill="${color}" style="filter:drop-shadow(0 0 ${9 * unit}px ${color})"/></g></g>`;
}

export function createLyricGraph(
  container,
  {
    lines = GRAPH_LINES,
    fontSize = 38,
    progress = 0,
    height = 580,
    referenceWidth = 0,
  } = {},
) {
  let index = -1,
    active = -2,
    paused = false,
    focused = false,
    lastWidth = 0;
  container.classList.add("ag-node-graph");
  container.setAttribute("role", "img");
  function setLine(next, within = 0, options = {}) {
    next = Math.max(0, Math.min(lines.length - 1, next));
    const count =
      options.active ??
      Math.min(lines[next].length - 1, Math.floor(within * lines[next].length));
    if (next !== index || count !== active || !!options.lineFocus !== focused) {
      index = next;
      active = count;
      focused = !!options.lineFocus;
      container.innerHTML = graphSvgMarkup(lines[index], {
        fontSize,
        renderWidth: referenceWidth || container.clientWidth || 1000,
        height,
        active,
        lineFocus: options.lineFocus,
      });
      container.dataset.graphIndex = String(index);
      container.dataset.activeWord = String(active);
      container.setAttribute("aria-label", lines[index].join(" "));
    }
  }
  function setProgress(value) {
    if (paused) return;
    const p = Math.max(0, Math.min(0.999999, value)) * lines.length;
    setLine(Math.floor(p), p % 1);
    container.dataset.graphProgress = String(value);
  }
  const resize = new ResizeObserver(() => {
    if (container.clientWidth > 0 && container.clientHeight > 0) {
      const nextHeight = Math.max(
        260,
        (1000 * container.clientHeight) / container.clientWidth,
      );
      if (
        Math.abs(nextHeight - height) > 1 ||
        lastWidth !== container.clientWidth
      ) {
        lastWidth = container.clientWidth;
        height = nextHeight;
        const previous = active;
        active = -2;
        setLine(index < 0 ? 0 : index, 0, {
          active: previous,
          lineFocus: focused,
        });
      }
    }
  });
  resize.observe(container);
  setProgress(progress);
  return {
    setLine,
    setProgress,
    setPaused(value) {
      paused = !!value;
    },
    get index() {
      return index;
    },
    dispose() {
      resize.disconnect();
      container.replaceChildren();
    },
  };
}
