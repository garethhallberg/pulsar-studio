// Tests for web/studio/songfile.js.  Run: node tools/test_songfile.mjs
import assert from 'node:assert/strict';
import { toFile, fromFile, FORMAT, VERSION } from '../web/studio/songfile.js';

let n = 0;
const test = (name, f) => { f(); n++; console.log('ok', name); };

const state = {
  tempo: 124, swing: 0.12, master: 0.8,
  units: { p16: { banks: [{ pat: { BD: [true] }, len: 16 }], bank: 0 }, v9: { banks: [], bank: 2 }, sq: { banks: [], p: { cut: 0.3 } }, nv: { set: 'Deep house' }, ob: { patch: 'Classic lead', gate: 0.5 } },
  mixer: { strips: { p16: { level: 0.8 } } },
  song: { mode: 'song', sections: [{ name: 'Intro', bars: 4 }], order: [0] },
  take: { on: true, initial: [['set_param', 2, 10, 0.2]], events: [[4.5, 'set_param', 2, 10, 0.4], [8, 'chord_note_on', 60, 0.8]], end: 8 },
};

test('round trip keeps everything', () => {
  const text = toFile('Acid jam', state);
  const doc = JSON.parse(text);
  assert.equal(doc.format, FORMAT);
  assert.equal(doc.version, VERSION);
  const back = fromFile(text);
  assert.equal(back.name, 'Acid jam');
  assert.deepEqual(back.state, state);
});

test('file is readable JSON with a trailing newline', () => {
  const text = toFile('x', state);
  assert.ok(text.endsWith('\n'));
  assert.ok(text.split('\n').length > 10, 'pretty-printed so it diffs well');
});

test('rejects things that are not songs, with a reason', () => {
  assert.throws(() => fromFile('not json'), /valid JSON/);
  assert.throws(() => fromFile('{"format":"something-else","version":1}'), /isn't a Pulsar song/);
  assert.throws(() => fromFile('{"format":"pulsar-song"}'), /no version/);
  assert.throws(() => fromFile(`{"format":"pulsar-song","version":${VERSION + 1}}`), /newer Pulsar/);
});

test('missing parts come back as null (defaults) and numbers are clamped', () => {
  const back = fromFile('{"format":"pulsar-song","version":1,"tempo":999,"swing":-1,"units":{"p16":{"bank":1}}}');
  assert.equal(back.name, 'Untitled');
  assert.equal(back.state.tempo, 180);
  assert.equal(back.state.swing, 0);
  assert.equal(back.state.master, 0.85);
  assert.deepEqual(back.state.units.p16, { bank: 1 });
  assert.equal(back.state.units.v9, null);
  assert.equal(back.state.mixer, null);
  assert.equal(back.state.song, null);
});

test('take events are one line each', () => {
  const text = toFile('x', state);
  assert.ok(text.includes('[4.5,"set_param",2,10,0.4]'), text.slice(text.indexOf('"take"')));
});

test('a song from before Orbit-1 opens with Orbit-1 at its defaults', () => {
  const { ob, ...four } = state.units;
  assert.equal(fromFile(toFile('x', { ...state, units: four })).state.units.ob, null);
});

test('a song without a take opens with none', () => {
  const { take, ...rest } = state;
  assert.equal(fromFile(toFile('x', rest)).state.take, null);
});

test('lists of plain values stay on one line', () => {
  const text = toFile('x', state);
  assert.ok(text.includes('"BD": [true]'), text.slice(0, 400));
  assert.deepEqual(JSON.parse(text).units, state.units);
});

import { readdirSync, readFileSync } from 'node:fs';
const dir = new URL('../songs/', import.meta.url);
for (const f of readdirSync(dir).filter((f) => f.endsWith('.pulsar.json'))) {
  test(`songs/${f} opens`, () => {
    const { name, state: s } = fromFile(readFileSync(new URL(f, dir), 'utf8'));
    assert.ok(name.length > 0);
    for (const k of ['p16', 'v9', 'sq', 'nv']) assert.ok(s.units[k] && Array.isArray(s.units[k].banks) && s.units[k].banks.length === 8, `${f}: ${k} banks`);
    // Examples were saved before Orbit-1: it comes back empty (defaults).
    assert.ok(s.units.ob === null || Array.isArray(s.units.ob.banks), `${f}: ob`);
    assert.ok(s.mixer && s.song, `${f}: mixer and song`);
  });
}

console.log(`${n} songfile tests passed`);
