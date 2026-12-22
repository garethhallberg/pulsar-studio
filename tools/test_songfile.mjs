// Tests for web/studio/songfile.js.  Run: node tools/test_songfile.mjs
import assert from 'node:assert/strict';
import { toFile, fromFile, FORMAT, VERSION } from '../web/studio/songfile.js';

import { readConductor, pushConductor } from '../web/studio/units/conductor.js';

import { readSample, excerpt, sampleSizeError } from '../web/studio/units/samples.js';
import { lessons, modularUnit } from '../web/studio/units/modular.js';
import { readLayout, movePanel, factory, showSamples } from '../web/studio/units/case-layout.js';

let n = 0;
const test = (name, f) => { f(); n++; console.log('ok', name); };

const state = {
  tempo: 124, swing: 0.12, master: 0.8,
  units: { p16: { banks: [{ pat: { BD: [true] }, len: 16 }], bank: 0 }, v9: { banks: [], bank: 2 }, sq: { banks: [], p: { cut: 0.3 } }, nv: { set: 'Deep house' }, ob: { patch: 'Classic lead', gate: 0.5 }, mod: { inputs: [2, 3], notes: [13, 0], knobs: [0.4] } },
  mixer: { strips: { p16: { level: 0.8 } } },
  song: { mode: 'song', sections: [{ name: 'Intro', bars: 4 }], order: [0] },
  take: { on: true, initial: [['set_param', 2, 10, 0.2]], events: [[4.5, 'set_param', 2, 10, 0.4], [8, 'chord_note_on', 60, 0.8]], end: 8 },
};

test('Conductor defaults, saved clock settings and hostile fields', () => {
  const original = readConductor();
  assert.equal(original.channels.length, 8);
  assert.equal(original.channels[0][0], 9);
  original.channels[2][5] = 0.31;
  original.seed = 749;
  const text = toFile('Clocks', { ...state, units: { mod: { conductor: original } } });
  const restored = readConductor(fromFile(text).state.units.mod.conductor);
  assert.deepEqual(restored, original);
  const bad = readConductor({ channels: [[99, -1, '<svg>', -2, {}, Infinity, 0, 1000, 500, 9]], seed: -1, time: 100 });
  assert.deepEqual(bad.channels[0], [15, 0, 1, 0.01, 0, 1, 1, 32, 64, 1]);
  assert.equal(bad.time, 3);
  assert.equal(bad.seed, 0);
  const calls = new Map();
  pushConductor(restored, (id, v) => calls.set(id, v));
  assert.equal(calls.size, 82);
  assert.equal(calls.get(195), 0.31);
  assert.equal(calls.get(251), 749);
});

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

test('The Machine Composes answers between Euclidean hits, including fill bars', () => {
  const file = new URL('The Machine Composes.pulsar.json', dir);
  const { state: { units: { mod }, song } } = fromFile(readFileSync(file, 'utf8'));
  assert.equal(song.mode, 'song');
  const length = 1 + Math.round(mod.knobs[13] * 31);
  const hits = Math.round(mod.knobs[14] * 32);
  const rotation = Math.round(mod.knobs[15] * 31);
  const bars = song.order.flatMap(i => {
    const { bars, banks, fills } = song.sections[i];
    return Array.from({ length: bars }, (_, j) =>
      j === bars - 1 && fills[5] >= 0 ? fills[5] : banks[5]);
  });
  const counts = bars.map(bank => {
    const notes = mod.notes.slice(bank * 8, bank * 8 + 8);
    notes.forEach((note, step) => {
      const call = ((step + length - rotation % length) * hits) % length < hits;
      if (call) assert.equal(note, 0, `bank ${bank}, step ${step + 1}`);
    });
    return notes.filter(Boolean).length;
  });
  assert.deepEqual(counts, [1,2, 2,2,2,3, 1,1, 3,3,3,5, 5,3, 2,1]);
});

test('Undertow keeps the written rhythm through both sides of the switch for four minutes and an hour', () => {
  for (const [name, minutes, parts] of [['Undertow', 4, 12], ['Undertow Hour', 60, 60]]) {
    const file = new URL(name + '.pulsar.json', dir);
    const { state: { units: { mod }, song, tempo } } = fromFile(readFileSync(file, 'utf8'));
    assert.equal(song.mode, 'song');
    assert.equal(song.order.length, parts);
    const sections = song.order.map(i => song.sections[i]);
    for (const section of sections) {
      assert.equal(section.bars * 4 / (section.tempo || tempo), minutes / parts);
      assert.equal(section.bars % 2, 0); // Each card starts on the written pitch source.
      assert.ok(section.banks[5] >= 0 && section.banks[5] < 8);
    }
    assert.deepEqual(mod.notes.slice(16, 24), [0,15,0,0,20,0,0,22]);
    assert.deepEqual(mod.inputs.slice(43, 46), [1,47,43]); // Sequence, Quantiser, bar clock
    assert.equal(mod.inputs[22], 68); // Switch to Slew
    assert.equal(mod.inputs[1], 2); // Sequence gates Envelope B on both bars
  }
});

test('sample import accepts a 69 MiB source and enforces the 128 MiB boundary', () => {
  const MiB = 1024 * 1024;
  assert.equal(sampleSizeError(69 * MiB), '');
  assert.equal(sampleSizeError(128 * MiB), '');
  assert.match(sampleSizeError(128 * MiB + 1), /128 MiB/);
});

test('sample import averages stereo, crops and bounds the embedded PCM', () => {
  const channels = [[1, 1, -1, 0, Infinity], [1, -1, -1, 1, -Infinity]];
  const data = excerpt({numberOfChannels:2, length:5, getChannelData:i=>channels[i]}, 1, 12);
  assert.deepEqual([...Buffer.from(data, 'base64')], [0,0,1,128,0,64,0,0]);
  const clip = {name:'<speech>',data,loop:true};
  assert.deepEqual(readSample({...clip,path:'/tmp/not-a-sample'}), clip);
  for (const bad of [null, 1, 'AA==', '../speech', 'A'.repeat(57_600_004)]) {
    assert.equal(readSample({...clip,data:bad}).data, '');
  }
});

test('a song keeps the final frame of a long recording', () => {
  const pcm = new Float32Array(20 * 24000);
  pcm[pcm.length-1]=1;
  const data=excerpt({numberOfChannels:1,length:pcm.length,getChannelData:()=>pcm},0,pcm.length);
  const song=structuredClone(state);
  song.units.mod.samples=[{name:'Long',data,loop:false}];
  const clip=readSample(fromFile(toFile('Long',song)).state.units.mod.samples[0]);
  const bytes=Buffer.from(clip.data,'base64');
  assert.equal(bytes.length,pcm.length*2);
  assert.equal(bytes.readInt16LE(bytes.length-2),32767);
});

test('both recordings, loop modes and trigger cables restore and clear on older files', () => {
  globalThis.document = {getElementById:()=>null};
  globalThis.ResizeObserver = class {};
  const pcm = [], params = new Map();
  const unit = modularUnit({sample:(slot,data)=>{pcm[slot]=data;},param:(u,id,v)=>{if(u===5) params.set(id,v);}, call:()=>{}});
  delete globalThis.document;
  delete globalThis.ResizeObserver;
  const song = structuredClone(state);
  const mod = song.units.mod;
  mod.samples = [{name:'Rain',data:'AID/fw==',loop:true},{name:'Cars',data:'AAA=',loop:false}];
  mod.inputs[12]=72; mod.inputs[18]=73; mod.inputs[49]=43; mod.inputs[50]=31;
  unit.restore(fromFile(toFile('Weather', song)).state.units.mod);
  unit.push();
  assert.deepEqual(unit.state().samples, mod.samples);
  assert.deepEqual(pcm, ['AID/fw==','AAA=']);
  assert.deepEqual([92,98,356,357,358,359].map(id=>params.get(id)),[72,73,43,31,1,0]);
  assert.ok(!params.has(360) && !params.has(361), 'loading a song must not send a live hit');
  unit.restore(state.units.mod);
  unit.push();
  assert.deepEqual(pcm,['','']);
  assert.deepEqual([356,357,358,359].map(id=>params.get(id)),[0,0,0,0]);
});

test('utility patches restore, clamp and send the appended parameter ids', () => {
  const calls = new Map();
  // Only exercise state and engine calls, without mounting a panel.
  globalThis.document = {getElementById:()=>null};
  globalThis.ResizeObserver = class {};
  const unit = modularUnit({param:(u,id,v)=>{if (u===5) calls.set(id,v);},call:()=>{}});
  delete globalThis.document;
  delete globalThis.ResizeObserver;
  unit.restore(state.units.mod);
  assert.deepEqual(unit.state().knobs.slice(45), [1,.5,1,.5]);
  assert.deepEqual(unit.state().inputs.slice(41), Array(10).fill(0));
  for (const [name,inputs] of lessons.slice(-4)) {
    const song = structuredClone(state);
    song.units.mod = {...unit.state(), inputs};
    unit.restore(fromFile(toFile(name, song)).state.units.mod);
    calls.clear();
    unit.push();
    assert.equal(inputs.length, 51);
    inputs.slice(41).forEach((v,i)=>assert.equal(calls.get(348+i),v));
    assert.equal(calls.get(92),15);
    assert.equal(calls.get(82),inputs[2]);
    assert.equal(calls.get(97),inputs[17]);
  }
  const {knobs,inputs} = unit.state();
  knobs.splice(45,4,-1,.75,2,'bad');
  inputs.splice(41,8,71,74,1.5,-1,'65',null,68,70);
  unit.restore({inputs,knobs});
  unit.push();
  assert.deepEqual([324,325,326,327].map(id=>calls.get(id)), [0,.75,1,.5]);
  assert.deepEqual(unit.state().inputs.slice(41), [71,0,0,0,0,0,68,70,0,0]);
});

test('old and malformed cases fall back to the six default rails', () => {
  for (const raw of [null, {}, { rails: [null, ['unknown']] }]) {
    assert.deepEqual(readLayout(raw).rails, factory);
  }
  const layout = readLayout({
    rails: [['i0', 'i0', '<script>', null, 'i23'], ['i23', 'i32'], ...Array(25).fill([])],
    folded: [true, 'true'], zoom: 9000,
  });
  assert.equal(layout.rails.length, 10);
  assert.deepEqual(layout.rails.flat(), ['i0','i23','i32']);
  assert.deepEqual(layout.folded.slice(0,2), [true,false]);
  assert.equal(layout.zoom, 100);
});

test('the old rail 6 gains both players once without resetting the case', () => {
  const old = {rails:factory.map(row=>row.slice()),zoom:80,folded:[true]};
  old.rails[5]=['i41','i43','i47','i48'];
  old.rails[0].reverse();
  const layout=readLayout(old);
  assert.deepEqual(layout.rails[5], [...old.rails[5],'i49','i50']);
  assert.deepEqual(layout.rails[0], old.rails[0]);
  assert.equal(layout.zoom,80);
  assert.equal(layout.folded[0],true);
  layout.rails[5].splice(4);
  assert.deepEqual(readLayout(layout),layout);
  old.rails[0].push('i49');
  assert.deepEqual(readLayout(old).rails,old.rails);
});

test('Samples reveals both players even in a folded Show wired layout', () => {
  const layout=readLayout({rails:[['i12'],['i49']],folded:[true,true],zoom:90});
  assert.equal(showSamples(layout),true);
  assert.deepEqual(layout.rails,[['i12'],['i49','i50']]);
  assert.deepEqual(layout.folded,[true,false]);
  assert.equal(showSamples(layout),false);
  assert.equal(layout.zoom,90);
  const small=readLayout({rails:[['i12']]});
  showSamples(small);
  assert.deepEqual(small.rails,[['i12','i49','i50']]);
});

test('moving and adding panels survives a song round trip without changing the patch or take', () => {
  const layout = readLayout();
  layout.zoom = 120;
  layout.folded[1] = true;
  movePanel(layout, 'i2', 1, '45');
  movePanel(layout, 'i23', 1, 'i2');
  movePanel(layout, 'i2', 1, 'i22');
  layout.folded[3] = true;
  const song = structuredClone(state);
  song.units.mod.layout = layout;
  const saved = fromFile(toFile('Rearranged', song)).state;
  const restored = readLayout(saved.units.mod.layout);
  assert.deepEqual(restored.rails[1], ['i23','45','i19','i21','i2','i22']);
  assert.equal(restored.rails.flat().filter(id=>id==='i2').length, 1);
  assert.equal(restored.folded[1], false);
  assert.equal(restored.folded[3], true);
  assert.equal(restored.zoom, 120);
  assert.deepEqual(saved.units.mod.inputs, state.units.mod.inputs);
  assert.deepEqual(saved.take, state.take);
  assert.equal(readLayout().rails[3][0], 'i2');
});

// ---- untrusted files: the helpers every restore() goes through ----
const { merge, restoreSynth, num, noteStep, esc } = await import('../web/studio/ui.js');

test('synth restore bounds finite extremes and retains tuning, switches and valid waveforms', () => {
  const p = { res: 0.2, cut: 0.4, tune: 0, range: 1, vca: 'env', wave: 'square' };
  const song = structuredClone(state);
  song.units.nv.p = { res: 1e38, cut: -1e30, tune: -9, range: 1e300, vca: 'gate', wave: 'bad', extra: true };
  restoreSynth(p, fromFile(toFile('Range', song)).state.units.nv.p, { range: 3 });
  assert.deepEqual(p, { res: 1, cut: 0, tune: -9, range: 3, vca: 'gate', wave: 'square' });
  restoreSynth(p, { res: Infinity, tune: 1e30, range: 2, wave: 'sawtooth' }, { range: 3 });
  assert.deepEqual(p, { res: 1, cut: 0, tune: 12, range: 2, vca: 'gate', wave: 'sawtooth' });
});

test('merge takes only known keys of the same type', () => {
  const voice = { id: 'BD', n: 'Bass drum', lv: 0.7, tu: 0.5, dc: 0.5 };
  merge(voice, { id: '<img src=x onerror=alert(1)>', n: 'x', lv: 0.9, tu: 'loud', dc: NaN, extra: 1 }, ['lv', 'tu', 'dc']);
  assert.deepEqual(voice, { id: 'BD', n: 'Bass drum', lv: 0.9, tu: 0.5, dc: 0.5 });
  const p = { cut: 0.5, on: true, vca: 'env' };
  merge(p, { cut: Infinity, on: 'yes', vca: 'gate', __proto__: { cut: 1 }, nested: { a: 1 } });
  assert.deepEqual(p, { cut: 0.5, on: true, vca: 'gate' });
  assert.deepEqual(merge({ a: 1 }, null), { a: 1 });
});

test('num and noteStep clean values from a file', () => {
  assert.equal(num('0.5', 0.8, 0, 1), 0.8);
  assert.equal(num(7, 0.8, 0, 1), 1);
  assert.deepEqual(noteStep({ n: 99, o: -5, a: 'yes', g: 1, evil: '<b>' }), { n: 12, o: -1, a: true, s: false, g: true });
  assert.deepEqual(noteStep('C'), { n: 0, o: 0, a: false, s: false, g: false });
});

test('esc makes text safe for HTML', () => {
  assert.equal(esc(`<img src=x onerror="a('b')">&`), '&lt;img src=x onerror=&quot;a(&#39;b&#39;)&quot;&gt;&amp;');
});

import { playbackPosition } from '../web/studio/song.js';

test('the rack follows the current occurrence, bar and beat through a song loop', () => {
  const st = { mode: 'song', sections: [{ name: 'Intro', bars: 4 }, { name: 'Acid', bars: 8 }], order: [0, 1, 1] };
  const pos = { section: 1, order: 1, bar: 4 };
  const half = playbackPosition(st, pos, 128, -1);
  assert.deepEqual([half.part, half.name, half.bar, half.bars, half.beat, half.fraction, half.next],
    ['Part 2/3', 'Acid', 5, 8, 1, .5, 'Acid']);
  const last = playbackPosition(st, { section: 1, order: 2, bar: 7 }, 319, -1);
  assert.deepEqual([last.part, last.beat, last.fraction, last.next], ['Part 3/3', 4, 127 / 128, 'Intro']);
  const loop = playbackPosition(st, { section: 0, order: 0, bar: 0 }, 320, -1);
  assert.deepEqual([loop.name, loop.bar, loop.beat, loop.fraction], ['Intro', 1, 1, 0]);
  assert.equal(playbackPosition(st, pos, -1, -1), null);
});

test('Live shows the queued pad and Pattern counts from Start', () => {
  const st = { mode: 'live', sections: [{ name: 'Break', bars: 2 }, { name: 'Drop', bars: 8 }], order: [] };
  const live = playbackPosition(st, { section: 1, bar: 2 }, 68, 0);
  assert.deepEqual([live.part, live.name, live.beat, live.next], ['Live', 'Drop', 2, 'Break']);
  const pattern = playbackPosition({ ...st, mode: 'pattern' }, { section: -1 }, 72, -1);
  assert.deepEqual([pattern.name, pattern.bar, pattern.beat, pattern.fraction, pattern.next], ['Pattern', 5, 3, .5, '']);
});

import { createMixer } from '../web/studio/mixer.js';
import { MIX } from '../web/studio/engine.js';

test('insert order round trips, ignores hostile fields and resets for old songs', () => {
  globalThis.document = { getElementById: () => null };
  const calls = [];
  const mixer = createMixer({ param: (...args) => calls.push(args) }, [{ key: 'sq' }]);
  delete globalThis.document;
  const sq = { order: [1, 0, 2, 3], drive: .2, key: 31, slots: [{ present: true, mix: .6, attack: 3 }] };
  mixer.restore(fromFile(toFile('test', { ...state, mixer: { strips: { sq } } })).state.mixer);
  mixer.push();
  for (const [param, v] of [[MIX.order, 225], [MIX.key, 31], [MIX.insert, 1], [MIX.insert + 4, .6]])
    assert.deepEqual(calls.find(c => c[1] === param), [2, param, v]);
  mixer.restore({ strips: { sq: { key: 999, order: [0, 0, 2, 3], slots: [{ on: 'x', attack: -20, mix: Infinity }] } } });
  const x = mixer.state().strips.sq;
  assert.deepEqual(x.order, [0, 1, 2, 3]);
  assert.deepEqual([x.key, x.slots[0].on, x.slots[0].attack, x.slots[0].mix], [0, true, 0, 1]);
  mixer.restore({ strips: { sq: { pan: -1e38, echo: 1e30 } }, glue: { release: 1e38 }, wall: { ceiling: -1e38 } });
  const restored = mixer.state();
  assert.deepEqual([restored.strips.sq.pan, restored.strips.sq.echo, restored.glue.release, restored.wall.ceiling], [0, 1, 1, -12]);
  mixer.restore(state.mixer);
  assert.ok(mixer.state().strips.sq.slots.every(p => !p.present));
});

// Exercise the same close event that the Mac host emits on Dock Quit.
{
  let menu, recording = true, edited = false, closed = false, prompts = 0;
  globalThis.document = { getElementById: () => null, body: { classList: { add() {} } } };
  globalThis.window = { __TAURI__: {
    event: { listen: (_, fn) => { menu = fn; } },
    core: { invoke: async command => {
      if (command === 'ask_unsaved') { prompts++; return 'cancel'; }
      if (command === 'close_app') closed = true;
    } },
  } };
  const { createDoc } = await import('../web/studio/doc.js');
  createDoc({
    snapshot: () => ({ edited }), recording: () => recording,
    stop: () => { recording = false; edited = true; },
  });
  const close = () => menu({ payload: { id: 'close' } });
  await Promise.all([close(), close()]);
  test('close finalises the take, prompts once and respects Cancel', () => {
    assert.deepEqual([recording, edited, prompts, closed], [false, true, 1, false]);
  });
  delete globalThis.window;
  delete globalThis.document;
}

console.log(`${n} songfile tests passed`);
