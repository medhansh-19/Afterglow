import test from 'node:test';
import assert from 'node:assert/strict';
import { classicPoints, randomPoints, starPoints, starLabelWidth, lyricPageSeed } from '../../linux/src/lyric-layout.js';
import { graphSvgMarkup } from '../../linux/src/lyric-graph.js';
import { newLibrary, readLibrary, snapshotAppearance, resolveLine, resolveWindowsScene } from '../../linux/src/domain.js';

test('Classic follows the Mac reading-order columns and seeded height variations', () => {
  assert.deepEqual(classicPoints(4,1000,500), [{x:125,y:208},{x:375,y:292},{x:625,y:208},{x:875,y:292}]);
  assert.deepEqual(classicPoints(0,1000,500),[]);
  assert.notDeepEqual(classicPoints(4,1000,500,0),classicPoints(4,1000,500,1));
});
test('Random stays fixed through highlighting and seeking, and gives different pages distinct shapes', () => {
  const seed = lyricPageSeed(31,'Same song opening');
  assert.deepEqual(randomPoints(8,1000,500,seed),randomPoints(8,1000,500,seed));
  assert.notDeepEqual(randomPoints(8,1000,500,seed),randomPoints(8,1000,500,lyricPageSeed(62,'Same song opening')));
  const words = ['One','two','three','four','five','six'];
  const positions = active => [...graphSvgMarkup(words,{layout:'random',active,arrangementSeed:31,songOpening:'Same song opening'}).matchAll(/<text x="([^"]+)" y="([^"]+)" text-anchor="middle" fill=/g)].map(m => m.slice(1,3));
  assert.deepEqual(positions(0),positions(4));
});
test('Constellation uses the exact Mac short figures, alternating by occurrence', () => {
  const points = starPoints(5,1000,500,0);
  assert.deepEqual(points.map(p => p.x),[85,292.5,500,707.5,915]);
  [.18,.79,.33,.87,.21].forEach((height,i) => assert.ok(Math.abs(points[i].y - (68 + height * 404)) < 1e-8));
  assert.notDeepEqual(points,starPoints(5,1000,500,1));
  assert.deepEqual(points,starPoints(5,1000,500,2));
});
test('all layout sizes retain every word with finite coordinates inside the viewport', () => {
  for (const [width,height] of [[640,300],[1000,580],[1920,400],[420,800]]) for (let count=1;count<=24;count++) {
    for (const points of [classicPoints(count,width,height),randomPoints(count,width,height,42),starPoints(count,width,height,0),starPoints(count,width,height,1)]) {
      assert.equal(points.length,count);
      assert.ok(points.every(p => Number.isFinite(p.x) && Number.isFinite(p.y) && p.x>=0 && p.x<=width && p.y>=0 && p.y<=height));
    }
    const points=starPoints(count,width,height,0);
    assert.ok(points.every((_,i) => starLabelWidth(i,points,width)>0));
  }
});
test('same-size lyric pages cycle star patterns in song order, including backward seeks', () => {
  const lines=[{time:0,text:'One two three',words:[]},{time:5,text:'Four five six',words:[]},{time:10,text:'Two words',words:[]},{time:15,text:'Seven eight nine',words:[]}];
  assert.equal(resolveLine(lines,1,true,20).patternOccurrence,0);
  assert.equal(resolveLine(lines,6,true,20).patternOccurrence,1);
  assert.equal(resolveLine(lines,11,true,20).patternOccurrence,0);
  assert.equal(resolveLine(lines,16,true,20).patternOccurrence,2);
  assert.equal(resolveLine(lines,1,true,20).patternOccurrence,0);
});
test('Constellation draws one ordered trail with stars, animating only when requested', () => {
  const words=['One','two','three','four'];
  const still=graphSvgMarkup(words,{layout:'constellation',active:2});
  assert.equal((still.match(/data-star-node=/g)||[]).length,4);
  assert.equal((still.match(/data-graph-word=/g)||[]).length,4);
  assert.match(still,/data-trace-index="2"/);
  assert.doesNotMatch(still,/ag-marker-circle|animateTransform/);
  assert.doesNotMatch(still,/stroke-dasharray|stroke-dashoffset/);
  const reached=still.match(/class="constellation-trail"[^>]*d="([^"]+)"/)[1];
  const guide=still.match(/class="constellation-guide"[^>]*d="([^"]+)"/)[1];
  assert.equal((reached.match(/L/g)||[]).length,2);
  assert.equal((guide.match(/L/g)||[]).length,3);
  assert.match(graphSvgMarkup(words,{layout:'constellation',active:2,traceFrom:1}),/animateTransform/);
});

test('new layouts draw continuous connections and fit fonts uniformly', () => {
  for (const layout of ['random','constellation']) {
    const words=['Extraordinarily','wide','words','stay','readable'];
    const markup=active=>graphSvgMarkup(words,{layout,active,fontSize:60,renderWidth:640,height:300});
    const first=markup(0),last=markup(4);
    assert.doesNotMatch(first,/textLength|lengthAdjust/);
    for (const graph of [first,last]) assert.doesNotMatch(graph,/<mask| mask=|<rect[^>]+fill="black"/);
  }
});
test('layout choice is persisted in settings and scenes; old libraries default to Classic', () => {
  const library=newLibrary(); library.settings.lyricLayout='random'; library.scenes.song=snapshotAppearance(library.settings);
  const saved=readLibrary(JSON.parse(JSON.stringify(library)));
  assert.equal(saved.settings.lyricLayout,'random'); assert.equal(saved.scenes.song.lyricLayout,'random');
  assert.equal(readLibrary({}).settings.lyricLayout,'classic');
  assert.throws(() => readLibrary({settings:{lyricLayout:'invalid'}}));
});

test('subsecond breaths hold the prior page through music markers and backward seeks', () => {
  const lines = [
    { time: 0, end: 1, text: 'First verse' },
    { time: 1.1, text: '[music]' },
    { time: 1.999, text: 'Next verse' },
  ];
  for (const time of [1, 1.998, 1.2]) {
    const scene = resolveWindowsScene(lines, time, true, 10);
    assert.deepEqual(scene.words, ['First', 'verse']);
    assert.equal(scene.active, -1);
  }
  assert.equal(resolveWindowsScene(lines, 1.999, true, 10).active, 0);
  lines[2].time = 2;
  for (const [time, opacity] of [[1,0],[1.09,.5],[1.5,1],[1.91,.5]]) {
    assert.ok(Math.abs(resolveWindowsScene(lines,time,true,10).waveOpacity - opacity) < .00001);
  }
});

test('rapid word highlights settle before the next timestamp', () => {
  const lines = [{ time: 0, end: .2, text: 'Fast flow', words: [
    {time: 0, text: 'Fast'}, {time: .08, text: 'flow'},
  ]}];
  const scene = resolveWindowsScene(lines, .03, true, 5);
  assert.ok(scene.transitionSeconds > 0 && scene.transitionSeconds < .05);
  assert.equal(resolveWindowsScene(lines, .08, true, 5).active, 1);
});
