import test from 'node:test';
import assert from 'node:assert/strict';
import { newLibrary, readLibrary, snapshotAppearance } from '../../linux/src/domain.js';
import { audioPlayerKey, matchingAudioStream, rememberAudioSource } from '../../linux/src/audio-source.js';

test('remembered audio reconnects to a new process index after a library roundtrip', () => {
  const player = { bus: 'Spotify', identity: 'Spotify' }, library = newLibrary();
  rememberAudioSource(library, player, 'C:\\Apps\\Spotify.exe');
  const saved = readLibrary(JSON.parse(JSON.stringify(library)));
  assert.deepEqual(saved.audioSources, { spotify: 'spotify.exe' });
  assert.deepEqual(matchingAudioStream([{ index: 921, binary: 'Spotify.exe' }], player, saved.audioSources[audioPlayerKey(player)]), { index: 921, binary: 'Spotify.exe' });
  assert.equal(rememberAudioSource(saved, player, 'Spotify.exe'), false);
});

test('a saved executable does not guess between multiple processes or another player', () => {
  const streams = [{ index: 1, binary: 'Spotify.exe' }, { index: 2, binary: 'Spotify.exe' }, { index: 3, binary: 'other.exe' }];
  assert.equal(matchingAudioStream(streams, { bus: 'spotify' }, 'spotify.exe'), null);
  assert.equal(matchingAudioStream(streams, { bus: 'spotify' }, 'missing.exe'), null);
  const library = newLibrary();
  rememberAudioSource(library, { bus: 'spotify' }, 'spotify.exe');
  assert.equal(library.audioSources[audioPlayerKey({ bus: 'applemusic' })], undefined);
});

test('old libraries migrate without setup loss; invalid audio preferences are rejected', () => {
  assert.deepEqual(readLibrary({ version: 1 }).audioSources, {});
  for (const audioSources of [[], { spotify: 123 }, { spotify: '../player.exe' }, { spotify: '' }, { '': 'player.exe' }]) assert.throws(() => readLibrary({ audioSources }));
  const library = newLibrary();
  rememberAudioSource(library, { bus: 'spotify' }, 'spotify.exe');
  assert.equal(snapshotAppearance(library.settings).audioSources, undefined);
});
