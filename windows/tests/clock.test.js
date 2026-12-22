import test from 'node:test';
import assert from 'node:assert/strict';
import { clockMarkup, clockFaceMarkup, WINDOWS_CLOCK_STYLES, CLOCK_KEYS } from '../../linux/src/clock-preview.js';
import { defaults, newLibrary, readLibrary, snapshotAppearance } from '../../linux/src/domain.js';

test('clock time handles midnight, noon, seconds and 24-hour formatting', () => {
  const date = new Date(2026, 11, 22, 0, 5, 9);
  assert.equal(clockMarkup(date, {format:'12',seconds:true}), '12:05:09<small>AM</small>');
  assert.equal(clockMarkup(date, {format:'24',seconds:true}), '00:05:09');
  date.setHours(12);
  assert.equal(clockMarkup(date, {format:'12'}), '12:05<small>PM</small>');
  date.setHours(23);
  assert.equal(clockMarkup(date, {format:'12'}), '11:05<small>PM</small>');
  const face = clockFaceMarkup(date, {...defaults,date:true,format:'System'});
  assert.match(face, /clock-date/);
  assert.ok(!face.includes('undefined'));
});

test('all Windows faces and custom clock preferences survive global and scene roundtrips', () => {
  for (const clockStyle of WINDOWS_CLOCK_STYLES) {
    const library = newLibrary();
    const settings = {...defaults,clockStyle,clockColor:'#123456',clockFollowsLyrics:false,clockSize:140,date:true,seconds:true,format:'12'};
    library.settings = settings;
    library.scenes.song = snapshotAppearance(settings);
    const saved = readLibrary(JSON.parse(JSON.stringify(library)));
    for (const key of CLOCK_KEYS) {
      assert.equal(saved.settings[key], settings[key]);
      assert.equal(saved.scenes.song[key], settings[key]);
    }
    const date = new Date(2026,11,22,21,42,10);
    const before = clockMarkup(date, settings);
    date.setSeconds(11);
    assert.notEqual(clockMarkup(date, settings), before, `${clockStyle} should advance with seconds enabled`);
    assert.ok(!before.includes('NaN'));
  }
});
