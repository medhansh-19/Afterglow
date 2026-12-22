import { ribbonMesh } from "./ribbon-mesh";
import { graphSvgMarkup } from "./lyric-graph";
import { isWindows } from "./bridge";
import { windowsWaveMode, windowsWaves } from "./windows-visuals";
import { clockMarkup } from "./clock-preview";
export function renderer(canvas, graph, clock) {
  const ctx = canvas.getContext("2d");
  let invalidation = 0;
  let w = 0,
    h = 0,
    phase = 0,
    last = 0,
    key = "",
    lastClock = "",
    traceState = null,
    highlightState = null,
    energy = 0,
    wallpaper = null,
    wallpaperURL = null;
  function resize() {
    const scale = Math.min(devicePixelRatio || 1, 1.5);
    w = canvas.clientWidth;
    h = canvas.clientHeight;
    canvas.width = w * scale;
    canvas.height = h * scale;
    ctx.setTransform(scale, 0, 0, scale, 0, 0);
    key = "";
    invalidation++;
  }
  const observer = new ResizeObserver(resize);
  observer.observe(canvas);
  resize();
  let disposed = false;
  document.fonts?.ready.then(() => {
    if (!disposed) { key = ""; invalidation++; }
  });
  function measureWord(word, size) {
    ctx.save();
    ctx.font = `500 ${size}px Manrope,system-ui,sans-serif`;
    const metrics = ctx.measureText(word);
    ctx.restore();
    return { width: metrics.width,
      ascent: Math.max(metrics.fontBoundingBoxAscent || size, metrics.actualBoundingBoxAscent || 0),
      descent: Math.max(size * .25, metrics.fontBoundingBoxDescent || 0, metrics.actualBoundingBoxDescent || 0) };
  }
  function draw(now, { settings, line, playing, audio, track, beat, beatEnabled }) {
    const dt = last ? Math.min(0.1, (now - last) / 1000) : 0;
    last = now;
    const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
    energy += ((playing ? audio.level || 0 : 0) - energy) * Math.min(1, dt * 8); // release smoothly after pause
    if (!playing) energy *= Math.exp(-dt * 8);
    if (playing && settings.motion && !reduced)
      phase += dt * (1 + energy * 2.4);
    ctx.fillStyle = "#09090b";
    ctx.fillRect(0, 0, w, h);
    if (wallpaperURL !== settings.wallpaper) {
      wallpaperURL = settings.wallpaper;
      wallpaper = null;
      if (wallpaperURL) {
        const image = new Image();
        image.onload = () => {
          if (wallpaperURL === settings.wallpaper) {
            wallpaper = image;
            invalidation++;
          }
        };
        image.src = wallpaperURL;
      }
    }
    if (wallpaper) {
      const scale = Math.max(w / wallpaper.width, h / wallpaper.height);
      ctx.globalAlpha = settings.opacity;
      ctx.drawImage(
        wallpaper,
        (w - wallpaper.width * scale) / 2,
        (h - wallpaper.height * scale) / 2,
        wallpaper.width * scale,
        wallpaper.height * scale,
      );
      ctx.globalAlpha = 1;
    }
    const glow = ctx.createRadialGradient(
      w * 0.5,
      h * 0.5,
      0,
      w * 0.5,
      h * 0.5,
      Math.hypot(w, h) * .55,
    );
    glow.addColorStop(0, `${settings.color}18`);
    glow.addColorStop(1, "#09090b00");
    ctx.fillStyle = glow;
    ctx.fillRect(0, 0, w, h);
    const waveMode = isWindows ? windowsWaveMode(playing, line.words, beatEnabled, beat) : null;
    const fade = settings.motion && !reduced;
    const waveOpacity = fade ? (line.waveOpacity ?? 1) : 1;
    const pulse = waveMode === "beat" ? .64 + .36 * beat.pulse : .64;
    const mesh = isWindows
      ? (waveMode ? windowsWaves(w, h, waveMode === "beat" ? beat.bands : [], pulse, settings.motion && !reduced, now, (settings.waveAmplitude ?? 100) / 100) : [])
      : ribbonMesh({
      width: w,
      height: h,
      phase,
      energy,
      bands: audio.bands || [],
      live: playing && audio.bands?.length === 32,
      pulse: energy * 0.2,
      reducedMotion: reduced,
    });
    ctx.strokeStyle = settings.color;
    ctx.shadowColor = settings.color;
    mesh.forEach((points, i) => {
      ctx.beginPath();
      points.forEach((p, j) => {
        const x = p.x, y = p.y;
        j ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
      });
      ctx.globalAlpha = isWindows
        ? waveOpacity * Math.min(1, pulse * 2) * (i === 8 ? .92 : .22 + (i % 4) * .08)
        : (line.words.length ? .18 : .6) * (i === 8 ? 1 : .45);
      ctx.lineWidth = i === 8 ? (isWindows ? 1.7 : 1.4) : .75;
      ctx.shadowBlur = isWindows && i === 8 ? 5 : 0;
      ctx.stroke();
    });
    ctx.shadowBlur = 0;
    ctx.globalAlpha = 1;
    const nextKey = JSON.stringify([
      line.words,
      line.active, line.held,
      settings.fontSize,
      settings.marker,
      settings.emoji,
      Math.round(graph.clientWidth),
      Math.round(graph.clientHeight),
      track?.title, track?.artist, track?.album, line.index,
      settings.motion, settings.estimatedWords, line.exact,
      settings.chorusMemory,
      settings.lyricLayout,
      line.patternOccurrence,
      line.songOpening,
      playing && !reduced,
      line.layoutSeed,
      line.pageStart,
    ]);
    if (nextKey !== key) {
      key = nextKey;
      const layout = settings.lyricLayout || "classic";
      const pageIdentity = line.index * 31 + (line.pageStart || 0);
      const page = JSON.stringify([track?.title,track?.artist,track?.album,line.index,line.pageStart,line.words,line.patternOccurrence,graph.clientWidth,graph.clientHeight,layout]);
      const sameTrace = traceState?.page === page && layout === "constellation";
      const traceProgress = line.active >= 0 ? line.active : sameTrace ? traceState.index : 0;
      const animate = playing && settings.motion && !reduced;
      const traceFrom = sameTrace && traceState.playing && animate && traceProgress === traceState.index + 1 ? traceState.index : null;
      const previousActive = highlightState?.page === page && highlightState.playing && animate ? highlightState.active : null;
      const enteringPage = highlightState?.page !== page;
      graph.innerHTML = line.words.length
        ? graphSvgMarkup(line.words, {
            arrangementSeed: settings.chorusMemory ? (line.layoutSeed ?? pageIdentity) : null,
            layout, occurrence: line.patternOccurrence || 0, pageIdentity,
            songOpening: line.songOpening || "", traceProgress, traceFrom,
            measureWord, previousActive, transitionSeconds: line.transitionSeconds,
            fontSize: settings.fontSize,
            active: line.active,
            lineFocus: line.active < 0 && !line.held && !line.exact && !settings.estimatedWords,
            height: Math.max(
              300,
              (1000 * graph.clientHeight) / Math.max(1, graph.clientWidth),
            ),
            renderWidth: canvas.id === "preview-waves" ? 640 : graph.clientWidth,
            diamondScale: isWindows ? .65 : 1,
          })
        : "";
      if (isWindows && enteringPage && animate && line.words.length && !line.held) {
        graph.firstElementChild.animate([{ opacity: .65 }, { opacity: 1 }], { duration: Math.min(70, (line.transitionSeconds ?? .18) * 1000), easing: "ease-out" });
      }
      traceState = line.words.length && layout === "constellation" ? {page,index:traceProgress,playing} : null;
      highlightState = line.words.length ? {page,active:line.active,playing} : null;
      graph.setAttribute("aria-label", line.words.join(" "));
    }
    graph.style.color = settings.color;
    graph.dataset.layout = settings.lyricLayout || "classic";
    graph.dataset.marker = settings.lyricLayout === "constellation" ? "star" : settings.marker;
    graph.querySelectorAll(".ag-marker-sparkle").forEach((node) => {
      node.textContent = settings.emoji || "✨";
    });
    const date = new Date(),
      nextClock = [
        Math.floor(date.getTime() / (settings.seconds ? 1000 : 60000)),
        settings.clockStyle,
        settings.format,
        settings.seconds,
        settings.date,
        settings.clockSize,
      ].join(":");
    clock.hidden = !settings.clock;
    clock.style.color = isWindows || settings.clockFollowsLyrics
      ? settings.color
      : settings.clockColor;
    if (nextClock !== lastClock) {
      lastClock = nextClock;
      clock.innerHTML =
        clockMarkup(date, {
          ...settings,
          format:
            settings.format === "System"
              ? new Intl.DateTimeFormat(undefined, {
                  hour: "numeric",
                }).resolvedOptions().hour12
                ? "12"
                : "24"
              : settings.format,
        }) +
        (settings.date
          ? `<div class="clock-date">${date.toLocaleDateString(undefined, { weekday: "long", month: "short", day: "numeric" })}</div>`
          : "");
      clock.dataset.style = settings.clockStyle;
      clock.style.fontSize = `${(settings.clockSize / 100) * 2.2}rem`;
    }
  }
  return {
    draw,
    dispose() { disposed = true; observer.disconnect(); },
    get revision() {
      return invalidation;
    },
    async drawMap(track, line, color, screenshot = false) {
      const frozen = graph.querySelector("svg")?.cloneNode(true);
      if (frozen) {
        frozen.querySelectorAll("animate, animateTransform").forEach(node => node.remove());
        frozen.setAttribute("xmlns", "http://www.w3.org/2000/svg");
        frozen.setAttribute("width", screenshot ? String(graph.clientWidth) : "1600");
        frozen.setAttribute("height", screenshot ? String(graph.clientHeight) : "700");
        frozen.style.color = color;
        frozen.querySelectorAll('[class^="ag-marker-"]').forEach((node) => {
          const wanted = node.classList.contains(
            "ag-marker-" + graph.dataset.marker,
          );
          node.style.display = wanted ? "block" : "none";
        });
        if (graph.dataset.marker !== "diamond")
          frozen
            .querySelectorAll(".ag-graph-node>path")
            .forEach((node) => (node.style.display = "none"));
      }
      const out = document.createElement("canvas");
      out.width = screenshot ? Math.max(1, Math.round(w * 2)) : 1600;
      out.height = screenshot ? Math.max(1, Math.round(h * 2)) : 1000;
      const c = out.getContext("2d");
      c.fillStyle = "#09090b";
      c.fillRect(0, 0, out.width, out.height);
      if (screenshot) {
        c.scale(2, 2);
        c.drawImage(canvas, 0, 0, w, h);
      }
      if (frozen) {
        const font = await fetch(new URL("/fonts/manrope.woff2", location.href)).then((r) => {
          if (!r.ok) throw Error("Screenshot font could not be loaded. Try again.");
          return r.arrayBuffer();
        });
        let bytes = "";
        for (const value of new Uint8Array(font))
          bytes += String.fromCharCode(value);
        const style = document.createElementNS(
          "http://www.w3.org/2000/svg",
          "style",
        );
        style.textContent = `@font-face{font-family:Manrope;src:url(data:font/woff2;base64,${btoa(bytes)}) format('woff2')}`;
        frozen.prepend(style);
        const image = new Image();
        const url = URL.createObjectURL(
          new Blob([new XMLSerializer().serializeToString(frozen)], {
            type: "image/svg+xml",
          }),
        );
        try {
          await new Promise((resolve, reject) => {
            image.onload = resolve;
            image.onerror = () =>
              reject(Error("Lyric map could not be rendered."));
            image.src = url;
          });
          if (screenshot) {
            const bounds = graph.getBoundingClientRect(), base = canvas.getBoundingClientRect();
            c.drawImage(image, bounds.left - base.left, bounds.top - base.top, bounds.width, bounds.height);
          } else c.drawImage(image, 0, 70, 1600, 700);
        } finally {
          URL.revokeObjectURL(url);
        }
      } else {
        c.drawImage(canvas, 0, 0, 1600, 780);
      }
      if (screenshot) {
        const base = canvas.getBoundingClientRect();
        const clockSvg = clock.querySelector("svg");
        if (clockSvg) {
          const copy = clockSvg.cloneNode(true), bounds = clock.getBoundingClientRect();
          copy.setAttribute("xmlns", "http://www.w3.org/2000/svg");
          copy.setAttribute("width", String(bounds.width)); copy.setAttribute("height", String(bounds.height));
          copy.style.color = getComputedStyle(clock).color;
          const image = new Image(), url = URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(copy)], {type:"image/svg+xml"}));
          try {
            await new Promise((resolve,reject) => { image.onload=resolve; image.onerror=()=>reject(Error("Screenshot clock could not be rendered.")); image.src=url; });
            c.drawImage(image,bounds.left-base.left,bounds.top-base.top,bounds.width,bounds.height);
          } finally { URL.revokeObjectURL(url); }
        }
        for (const node of [clockSvg ? null : clock, document.querySelector("#title"), document.querySelector("#artist"), document.querySelector("#time"), document.querySelector("#duration")]) {
          if (!node || !node.textContent || node.hidden) continue;
          const bounds = node.getBoundingClientRect(), style = getComputedStyle(node);
          c.fillStyle = style.color;
          c.font = `${style.fontWeight} ${style.fontSize} ${style.fontFamily}`;
          c.textAlign = "center";
          c.fillText(node.textContent, bounds.left - base.left + bounds.width / 2, bounds.top - base.top + bounds.height * .8, bounds.width);
        }
        const seek = document.querySelector("#seek");
        if (seek) {
          const bounds = seek.getBoundingClientRect();
          const fraction = Math.min(1, Math.max(0, Number(seek.value || 0) / Math.max(1, Number(seek.max || 1))));
          const x = bounds.left - base.left, y = bounds.top - base.top + bounds.height / 2;
          c.lineCap = "round"; c.lineWidth = 2;
          c.strokeStyle = "#29292d"; c.beginPath(); c.moveTo(x,y); c.lineTo(x+bounds.width,y); c.stroke();
          c.strokeStyle = "#aaa"; c.beginPath(); c.moveTo(x,y); c.lineTo(x+bounds.width*fraction,y); c.stroke();
        }
        return out;
      }
      c.fillStyle = "#eee";
      c.textAlign = "center";
      c.font = "30px Manrope, sans-serif";
      c.fillText(track?.title || "Afterglow", 800, 830, 1400);
      c.fillStyle = "#999";
      c.font = "22px Manrope, sans-serif";
      c.fillText(track?.artist || "", 800, 875, 1400);
      c.font = "18px Manrope, sans-serif";
      c.fillText("AFTERGLOW", 800, 955);
      return out;
    },
  };
}
