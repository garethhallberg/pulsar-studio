// Compare copies edited by SwiftUI with the originals using the studio's own parser.
import assert from 'node:assert/strict';
import {readFileSync, readdirSync} from 'node:fs';
import {join} from 'node:path';
import {fromFile} from '../web/studio/songfile.js';

const [, , fixtures, copies] = process.argv;
const read = (dir, file) => readFileSync(join(dir, file), 'utf8');
for (const file of readdirSync(fixtures).filter(f => f.endsWith('.pulsar.json'))) {
  const before = JSON.parse(read(fixtures, file));
  const text = read(copies, file);
  const after = JSON.parse(text);
  const {state} = fromFile(text);
  assert.equal(state.tempo, before.tempo === 137 ? 138 : 137);
  for (const key of ['mixer', 'song', 'take']) assert.deepEqual(after[key], before[key], file);
  for (const key of ['v9', 'nv', 'ob']) assert.deepEqual(after.units[key], before.units[key], file);
  for (const key of ['layout', 'samples', 'inputs', 'conductor']) {
    if (before.units.mod) assert.deepEqual(after.units.mod[key], before.units.mod[key], file);
  }
  assert.equal(state.units.mod.knobs[11], 0.73);
}
const {state} = fromFile(read(copies, 'Native.pulsar.json'));
assert.equal(state.mixer.strips.mod2.pan, 0.25);
assert.deepEqual(state.mixer.strips.mod2.order, [2,1,0,3]);
assert.equal(state.mixer.strips.mod2.slots[2].present, true);
assert.equal(state.mixer.strips.mod2.slots[2].on, false);
assert.equal(state.mixer.glue.auto, true);
assert.equal(state.mixer.wall.ceiling, -2.5);
assert.equal(state.units.mod.samples[1].data, 'AQIDBA==');
assert.equal(state.units.mod.samples[1].loop, true);
assert.equal(state.units.sq.banks.length, 8);
assert.equal(state.units.v9.bank, 3);
const vector = state.units.v9.banks[3].pat;
assert.ok(vector.CR[0] && vector.RD[6] && vector.OH[2] && vector.CH[4] && vector.AC[8]);
assert.equal(vector.CB, undefined);
assert.equal(state.units.p16.banks.length, 8);

const {state: {song}} = fromFile(read(copies, 'ArrangerCheck.pulsar.json'));
assert.equal(song.mode, 'song');
assert.deepEqual(song.order, [0, 1]);
assert.equal(song.sections[0].name, 'Roadside');
assert.equal(song.sections[0].bars, 8);
assert.deepEqual(song.sections[0].banks, [-1, -1, -1, -1, -1, 0]);
assert.equal(song.sections[1].tempo, 132);
assert.equal(song.sections[1].fills[5], 1);
assert.equal(song.sections[1].mutes[2], true);
assert.equal(song.sections[1].echo, false);
const nova = state.units.nv;
assert.equal(nova.set, 'Detroit stabs');
assert.equal(nova.mode, 'arp');
assert.equal(nova.arp, 'up-down');
assert.equal(nova.p.vca, 'gate');
assert.deepEqual(nova.banks[0].steps.slice(0, 4), [-1, -1, 0, -2]);
const orbit = state.units.ob;
assert.equal(orbit.banks[7].len, 64);
assert.deepEqual(orbit.banks[7].notes[63], {n: 9, o: -1, a: true, s: true, g: true});
assert.equal(orbit.arp.mode, 3);
assert.equal(orbit.arp.tr, -7);
assert.equal(orbit.keyTr, true);
