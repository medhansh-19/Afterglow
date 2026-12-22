import { escape as e, PRESET_COLORS } from './domain';
import { CLOCK_STYLES, WINDOWS_CLOCK_STYLES } from './clock-preview';

export function appearancePanel({ s, active, track, hasScene, colors, collections, artwork,
  beatEnabled, demo, audioIndex, captureActive, isWindows, livePreview, toggle, select, presetPicker }) {
  const album = active?.color === 'album' || (!active?.color && s.albumColor);
  return `<div class="appearance-layout">
    <div class="appearance-preview-column">
      ${livePreview()}
      <section class="wallpaper-settings">
        <div class="section-heading"><h3>Wallpaper</h3><span id="wallpaper-kind">${s.wallpaper ? 'Your image' : 'Black sky'}</span></div>
        <div class="button-row"><button id="choose-wallpaper">${s.wallpaper ? 'Replace…' : 'Choose image…'}</button><button id="clear-wallpaper" ${s.wallpaper ? '' : 'disabled'}>Remove</button></div>
        <label class="opacity-control"><span>Opacity <output id="opacity-value">${Math.round(s.opacity * 100)}%</output></span><input aria-label="Image opacity" type="range" data-setting="opacity" min="0" max="1" step=".01" value="${s.opacity}" ${s.wallpaper ? '' : 'disabled'}></label>
      </section>
      <section class="song-mood"><h3>Keep this song’s mood</h3>
        <p title="${track ? e(track.title) : ''}">${track ? `Save these visuals for ${e(track.title)}.` : 'Play a song to save its scene.'}</p>
        <div class="button-row"><button id="save-scene" ${track ? '' : 'disabled'}>${hasScene ? 'Update' : 'Save'} song scene</button>${hasScene ? '<button id="remove-scene">Remove scene</button>' : ''}</div>
        ${isWindows ? `<fieldset class="lyric-layout-picker"><legend>Lyric layout</legend><div class="lyric-layout-options">${['classic','random','constellation'].map(mode => `<label class="lyric-layout-choice"><input type="radio" name="lyric-layout" data-setting="lyricLayout" value="${mode}" ${mode === (s.lyricLayout || 'classic') ? 'checked' : ''}><span>${mode[0].toUpperCase() + mode.slice(1)}</span></label>`).join('')}</div></fieldset>` : ''}
      </section>
      <section class="appearance-collections-card"><h3>Collections</h3><button id="appearance-collections" aria-haspopup="dialog">Save to a collection...</button></section>
    </div>
    <div class="appearance-controls-column">
      <div class="appearance-context"><p>${active?.color ? `Editing ${e(active.name)}’s color for all its songs.` : hasScene ? 'Editing this song’s scene color.' : 'Choose a color, then save the song scene to keep it for this recording.'}</p></div>
      <section class="lyric-color-settings"><h3>Lyric color <small id="current-color">${e(s.color.toUpperCase())}</small></h3>
        <div class="color-source-control" role="group" aria-label="Lyric color source"><button data-color-mode="album" aria-pressed="${album}">Album cover</button><button data-color-mode="custom" aria-pressed="${!album}">Choose color</button></div>
        <div class="color-source-content">
          ${album ? `<div class="album-color-preview"><div class="album-cover"><img id="appearance-artwork" alt="Current album cover" ${artwork ? `src="${e(artwork)}"` : 'hidden'}><div id="album-cover-placeholder" ${artwork ? 'hidden' : ''}><svg viewBox="0 0 80 80" aria-hidden="true"><circle cx="40" cy="40" r="29"/><circle cx="40" cy="40" r="8"/><path d="M22 27a24 24 0 0 1 14-10M58 53a24 24 0 0 1-14 10"/></svg></div></div><p id="album-artwork-status">${artwork ? 'Colors matched to the album cover.' : 'Album artwork appears here when available.'}</p></div>` : `
          <div class="custom-color-settings"><div class="preset-swatches" aria-label="Lyric colors">${Object.entries(PRESET_COLORS).map(([name, color]) => `<button data-lyric-color="${color}" style="--swatch:${color}" aria-label="${e(name)}" aria-pressed="${s.color.toLowerCase() === color}" title="${e(name)}"></button>`).join('')}</div>
          <button id="custom-color-button" popovertarget="custom-color-editor">Custom color…</button>
          <div class="section-heading saved-colors-heading"><h4>Your colors</h4><span>Saved on this computer</span></div>
          <div class="saved-color-chips">${colors.length ? colors.slice(0, 5).map((c, i) => `<button data-color="${i}" style="--swatch:${e(c.color)}" title="${e(c.name)}">${e(c.name)}</button>`).join('') + (colors.length > 5 ? '<button popovertarget="custom-color-editor">More...</button>' : '') : '<p>Save a custom shade to keep it here.</p>'}</div>
          <div id="custom-color-editor" popover aria-labelledby="custom-color-title"><h3 id="custom-color-title">Your color</h3><p>Choose a shade and give it a name to keep it.</p><div class="color-edit-row"><label>Custom color<input type="color" data-setting="tint" value="${e(s.color)}"></label>${presetPicker('lyrics', s.color, false)}</div><div class="save-color-row"><label>Color name<input id="saved-color-name" maxlength="40" placeholder="Name this color"></label><button id="save-color">Save this color</button></div><div class="swatches">${colors.map((c, i) => `<div><button data-color="${i}">${e(c.name)}</button><label>Color name<input data-color-name="${i}" value="${e(c.name)}" maxlength="40"></label><button data-delete-swatch="${i}" aria-label="Delete ${e(c.name)} color">×</button></div>`).join('')}</div></div>
          </div>`}
        </div>
      </section>
      <section class="screen-settings"><h3>On your screen</h3>
        <div class="clock-setting-row"><label class="toggle"><span>Clock</span><input type="checkbox" role="switch" data-setting="clock" ${s.clock ? 'checked' : ''}></label><button id="customize-clock" popovertarget="clock-customization" aria-expanded="false" aria-controls="clock-customization">Customize…</button></div>
        <div id="clock-customization" class="clock-settings" popover aria-labelledby="clock-editor-title"><h3 id="clock-editor-title">Your clock</h3><div class="form-grid">${select('clockStyle', 'Clock style', isWindows ? WINDOWS_CLOCK_STYLES : CLOCK_STYLES, s.clockStyle)}${select('format', 'Hour format', ['System', '12', '24'], s.format)}</div>${!isWindows ? `<div class="form-grid"><label>Clock color<input type="color" data-setting="clockColor" value="${e(s.clockColor)}"></label>${presetPicker('clock', s.clockColor)}</div>${toggle('clockFollowsLyrics', 'Clock follows lyric color', s.clockFollowsLyrics)}` : '<p class="clock-theme">Matches the current lyric color</p>'}${toggle('seconds', 'Show seconds', s.seconds)}${toggle('date', 'Show date', s.date)}<label>Clock size<input type="range" data-setting="clockSize" min="70" max="140" value="${s.clockSize}"></label></div>
        ${toggle('motion', 'Animate word changes', s.motion)}
        <label class="toggle beat-toggle"><span>Beat sync<small id="appearance-beat-state" role="status" ${beatEnabled ? '' : 'hidden'}></small></span><input id="beat-sync" type="checkbox" role="switch" ${beatEnabled ? 'checked' : ''} ${!track || demo ? 'disabled' : ''}></label>
        ${isWindows ? `<label class="wave-amplitude-control"><span>Wave amplitude <output id="wave-amplitude-value">${s.waveAmplitude ?? 100}%</output></span><input type="range" data-setting="waveAmplitude" aria-label="Wave amplitude" title="Adjust wave height during lyric gaps, including Desktop mode" min="50" max="250" step="5" value="${s.waveAmplitude ?? 100}"></label>` : ''}

        ${s.lyricLayout === 'constellation' ? '<div class="constellation-marker"><span>Lyric marker</span><span>Star</span></div>' : select('marker', 'Lyric marker', ['diamond', 'circle', 'triangle', 'star', 'octagon', 'rectangle', 'sparkle'], s.marker)}
      </section>

    </div>
  </div>`;
}
