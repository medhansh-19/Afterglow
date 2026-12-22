import { CLOCK_KEYS, CLOCK_STYLES, WINDOWS_CLOCK_STYLES, clockFaceMarkup } from './clock-preview.js';
import { escape as e } from './domain.js';

export function clockSettings(s, isWindows, presetPicker) {
  const toggle = (name, label) => `<label class="toggle"><span>${label}</span><input type="checkbox" role="switch" data-setting="${name}" ${s[name] ? 'checked' : ''}></label>`;
  return `<div id="clock-customization" class="clock-settings" popover aria-labelledby="clock-editor-title">
    <header class="clock-editor-header"><h3 id="clock-editor-title">Your clock</h3>${toggle('clock', 'Show clock')}</header>
    <div class="clock-editor-preview" aria-label="Live clock preview"><div id="clock-editor-face" class="clock"></div><span class="clock-disabled-note" ${s.clock ? 'hidden' : ''}>Clock hidden on your screen</span></div>
    <div class="clock-editor-options"><fieldset class="clock-style-picker"><legend>Style</legend><div class="clock-style-grid">${(isWindows ? WINDOWS_CLOCK_STYLES : CLOCK_STYLES).map(style => `<label class="clock-style-choice"><input type="radio" name="clock-style" data-setting="clockStyle" value="${style}" ${s.clockStyle === style ? 'checked' : ''}><span class="clock-style-card"><span class="clock clock-style-face" data-style="${style}" aria-hidden="true">${clockFaceMarkup(new Date(), { ...s, clockStyle: style, seconds: false, date: false })}</span><span>${style}</span></span></label>`).join('')}</div></fieldset>
    <label class="clock-size-control"><span>Size <output id="clock-size-value">${s.clockSize}%</output></span><input type="range" aria-label="Clock size" data-setting="clockSize" min="70" max="140" value="${s.clockSize}"></label>
    <label>Time format<select data-setting="format">${[['System', 'System'], ['12', '12-hour'], ['24', '24-hour']].map(([value, label]) => `<option value="${value}" ${s.format === value ? 'selected' : ''}>${label}</option>`).join('')}</select></label>
    ${toggle('date', 'Show date')}${toggle('seconds', 'Show seconds')}
    <div class="clock-color-settings">${toggle('clockFollowsLyrics', 'Match lyric color')}<div class="form-grid" id="clock-own-color" ${s.clockFollowsLyrics ? 'hidden' : ''}><label>Custom clock color<input type="color" data-setting="clockColor" value="${e(s.clockColor)}"></label>${presetPicker('clock', s.clockColor)}</div></div>
    <p class="clock-save-note">Saved automatically. Use Save song scene to keep this clock for a particular song.</p></div>
    <footer class="clock-editor-footer"><button id="reset-clock">Reset clock</button><button popovertarget="clock-customization" popovertargetaction="hide">Done</button></footer>
  </div>`;
}

export function updateClockEditor(root, settings) {
  if (!root?.matches(':popover-open')) return;
  const date = new Date();
  const color = settings.clockFollowsLyrics ? settings.color : settings.clockColor;
  const stamp = JSON.stringify([Math.floor(date.getTime() / (settings.seconds ? 1000 : 60000)), ...CLOCK_KEYS.map(key => settings[key]), color]);
  if (root.dataset.stamp === stamp) return;
  root.dataset.stamp = stamp;
  const face = root.querySelector('#clock-editor-face');
  face.innerHTML = clockFaceMarkup(date, settings);
  face.dataset.style = settings.clockStyle;
  face.style.fontSize = `${settings.clockSize / 100 * 3.8}rem`;
  face.style.color = color;
  root.querySelector('.clock-disabled-note').hidden = settings.clock;
  root.querySelector('#clock-size-value').value = `${settings.clockSize}%`;
  root.querySelector('#clock-own-color').hidden = settings.clockFollowsLyrics;
  const preset = root.querySelector('[data-preset="clock"]');
  preset.value = [...preset.options].some(option => option.value === settings.clockColor) ? settings.clockColor : 'custom';
  root.querySelectorAll('.clock-style-face').forEach(node => {
    node.innerHTML = clockFaceMarkup(date, { ...settings, clockStyle: node.dataset.style, seconds: false, date: false });
    node.style.color = color;
  });
  root.querySelectorAll('[data-setting]').forEach(input => {
    const value = settings[input.dataset.setting];
    if (input.type === 'checkbox') input.checked = value;
    else if (input.type === 'radio') input.checked = input.value === value;
    else if (input !== document.activeElement) input.value = value;
  });
}
