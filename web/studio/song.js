// Song view: sections, the song order and live mode.
//
// A section is a scene: how many bars, which bank each box plays (or none),
// an optional fill bank for its last bar, mutes, which send pedals are on and
// an optional tempo. The song order is a list of sections. The engine does
// the timing; this module edits the sections and shows where the song is.

import { BANK_NAMES } from './ui.js';

const MAX_SECTIONS = 16, MAX_ORDER = 64;
const MODES = ['pattern', 'song', 'live'];
const COLOURS = ['#b8ff3a', '#3cf2ff', '#ffb21e', '#ff6fae', '#a78bff', '#ff7a4d', '#5dffb0', '#ffe14d'];
const HELP = {
  pattern: 'Each box loops the bank picked on its panel. A bank change waits for the next bar line.',
  song: 'Sections play in the order on the timeline, then the song loops. With no order, it plays like Pattern.',
  live: 'Tap a pad: that section takes over at the next bar line and loops until you pick another. Record adds every section you play to the song order.',
};

const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const section = (name, bars, banks, o = {}) => ({
  name, bars, tempo: 0, banks, fills: banks.map(() => -1), mutes: banks.map(() => false), echo: true, hall: true, ...o,
});

function starter() {
  return {
    mode: 'pattern',
    sections: [
      // Banks per box in rack order: Pulsar-16, Vector-9, Squelch-03, Nova-6, Orbit-1, Modular.
      section('Intro', 4, [-1, 0, -1, 0, -1, -1]),
      section('Groove', 8, [0, 0, 0, 0, 0, 0]),
      section('Break', 4, [-1, -1, 0, 0, -1, -1]),
      section('Drop', 8, [0, 0, 0, 0, 0, 0], { echo: false }),
    ],
    order: [0, 1, 2, 3],
    cue: 0,
  };
}

// Use the same audible step as the rack lights. Repeated sections have
// distinct places in the order, even when their names and banks match.
export function playbackPosition(st, p, step, queued) {
  if (step < 0) return null;
  const within = step % 16;
  const beat = 1 + Math.floor(within / 4);
  const section = st.sections[p.section];
  if (!section) return {
    part: '', name: 'Pattern', bar: 1 + Math.floor(step / 16), bars: null,
    beat, fraction: within / 16, next: '', colour: COLOURS[0],
  };
  const ordered = st.mode === 'song' && st.order.length > 0;
  const next = ordered ? st.order[(p.order + 1) % st.order.length] : queued;
  return {
    part: ordered ? `Part ${p.order + 1}/${st.order.length}` : 'Live',
    name: section.name, bar: p.bar + 1, bars: section.bars, beat,
    fraction: Math.min(1, (p.bar + within / 16) / section.bars),
    next: st.sections[next]?.name || '', colour: COLOURS[p.section % COLOURS.length],
  };
}

function positionStrip() {
  const host = document.getElementById('playhead');
  const field = name => host.querySelector('.' + name);
  const run = field('run'), part = field('part'), current = field('current');
  const bars = field('bars'), pulse = field('pulse'), upcoming = field('upcoming');
  const fill = host.querySelector('.elapsed i');
  const write = (el, text) => { if (el.textContent !== text) el.textContent = text; };
  return (p, recording) => {
    if (host.hidden !== !p) host.hidden = !p;
    if (!p) return;
    host.style.setProperty('--section', p.colour);
    run.classList.toggle('recording', recording);
    write(run, recording ? '● REC' : '▶ PLAY');
    write(part, p.part);
    write(current, p.name);
    write(bars, p.bars ? `Bar ${p.bar} of ${p.bars}` : `Bar ${p.bar}`);
    write(pulse, `Beat ${p.beat}`);
    fill.style.transform = `scaleX(${p.fraction})`;
    write(upcoming, p.next ? 'Next · ' + p.next : '');
  };
}

export function createSong(engine, units, save) {
  const host = document.getElementById('song');
  const display = positionStrip();
  let st = starter();
  let pos = { order: -1, section: -1, bar: 0 }, queued = -1, rec = false;

  // ---- engine ----
  const mask = (a) => a.reduce((m, on, i) => m | (on ? 1 << i : 0), 0);
  const pushSection = (i) => {
    const s = st.sections[i];
    const b = (x) => (x >= 0 ? x : 255);
    engine.call('set_section', i, s.bars, s.tempo || 0, ...s.banks.map(b), ...s.fills.map(b), mask(s.mutes), (s.echo ? 1 : 0) | (s.hall ? 2 : 0));
  };
  const pushOrder = () => {
    st.order.forEach((sec, i) => engine.call('set_song_entry', i, sec));
    engine.call('set_song_length', st.order.length);
  };
  const pushMode = () => engine.call('set_mode', MODES.indexOf(st.mode));
  const push = () => {
    st.sections.forEach((_, i) => pushSection(i));
    pushOrder();
    pushMode();
    if (st.mode === 'live') engine.call('trigger_section', st.cue);
  };

  // ---- panel ----
  host.innerHTML = `<div class="sg">
    <div class="sgtop">
      <div class="seg" role="radiogroup" aria-label="Play mode" data-r="mode"></div>
      <p class="hint" data-r="help"></p>
      <button class="sm rec" data-r="rec" aria-pressed="false">● Record</button>
    </div>
    <div class="sgh"><h2>Song order</h2><span data-r="total"></span><button class="sm" data-r="clearOrder">Clear order</button></div>
    <div class="tl" data-r="tl" aria-label="Song order"></div>
    <div class="sgh"><h2>Live pads</h2><span>Tap to cue · plays from the next bar</span></div>
    <div class="lpads" data-r="pads"></div>
    <div class="sgh"><h2>Sections</h2><span>Bank per box, a fill bank for the last bar, mutes and pedals</span></div>
    <div class="cards" data-r="cards"></div>
  </div>`;
  const q = (r) => host.querySelector(`[data-r="${r}"]`);

  const colour = (i) => COLOURS[i % COLOURS.length];
  const bankOpts = (sel, none) => `<option value="-1"${sel < 0 ? ' selected' : ''}>${none}</option>` +
    [...BANK_NAMES].map((n, b) => `<option value="${b}"${b === sel ? ' selected' : ''}>${n}</option>`).join('');

  const renderMode = () => {
    q('mode').innerHTML = MODES.map((m) => `<button role="radio" data-m="${m}" aria-checked="${st.mode === m}">${m[0].toUpperCase() + m.slice(1)}</button>`).join('');
    q('help').textContent = HELP[st.mode];
    q('rec').hidden = st.mode !== 'live';
    q('rec').setAttribute('aria-pressed', rec);
    host.classList.toggle('live', st.mode === 'live');
  };
  const renderOrder = () => {
    const bars = st.order.reduce((t, i) => t + st.sections[i].bars, 0);
    q('total').textContent = st.order.length ? `${st.order.length} parts · ${bars} bars` : 'Empty: add sections with “+ Song” or record them live';
    q('tl').innerHTML = st.order.map((sec, i) => {
      const s = st.sections[sec];
      return `<div class="blk${i === pos.order && st.mode === 'song' ? ' now' : ''}" style="flex:${s.bars} 1 0;--c:${colour(sec)}" data-i="${i}">
        <b>${esc(s.name)}</b><small>${s.bars} bar${s.bars > 1 ? 's' : ''}</small><i class="prog"></i>
        <span class="ctl"><button data-a="left" aria-label="Move ${esc(s.name)} earlier">‹</button><button data-a="del" aria-label="Remove ${esc(s.name)} from the song">×</button><button data-a="right" aria-label="Move ${esc(s.name)} later">›</button></span></div>`;
    }).join('') || '<p class="empty">No sections in the song yet.</p>';
    showPos();
  };
  const renderPads = () => {
    q('pads').innerHTML = st.sections.map((s, i) =>
      `<button data-s="${i}" style="--c:${colour(i)}" class="${i === st.cue ? 'cue' : ''}"><b>${esc(s.name)}</b><small>${s.bars} bar${s.bars > 1 ? "s" : ""}</small></button>`).join('');
    showPos();
  };
  const renderCards = () => {
    q('cards').innerHTML = st.sections.map((s, i) => `<article class="sc" style="--c:${colour(i)}" data-s="${i}">
      <header><input data-f="name" value="${esc(s.name)}" maxlength="20" aria-label="Section name">
        <button class="sm" data-a="add" ${st.order.length >= MAX_ORDER ? 'disabled' : ''}>+ Song</button></header>
      <div class="scrow">
        <div class="len" role="group" aria-label="Bars"><span>Bars</span><button data-a="barsDown" aria-label="Fewer bars">−</button><output>${s.bars}</output><button data-a="barsUp" aria-label="More bars">+</button></div>
        <label class="tempo"><span>Tempo</span><input data-f="tempo" type="number" min="60" max="200" placeholder="keep" value="${s.tempo || ''}"></label>
      </div>
      <table><thead><tr><th></th><th>Bank</th><th>Fill</th><th>Mute</th></tr></thead><tbody>
      ${units.map((u, k) => `<tr><th>${esc(u.name)}</th>
        <td><select data-f="bank" data-k="${k}" aria-label="${esc(u.name)} bank">${bankOpts(s.banks[k], '—')}</select></td>
        <td><select data-f="fill" data-k="${k}" aria-label="${esc(u.name)} fill on the last bar">${bankOpts(s.fills[k], 'none')}</select></td>
        <td><button class="sm mt" data-a="mute" data-k="${k}" aria-pressed="${s.mutes[k]}" aria-label="Mute ${esc(u.name)}">M</button></td></tr>`).join('')}
      </tbody></table>
      <div class="scrow"><button class="sm" data-a="echo" aria-pressed="${s.echo}">Echo</button><button class="sm" data-a="hall" aria-pressed="${s.hall}">Hall</button>
        <span class="sp"></span><button class="sm" data-a="dup" ${st.sections.length >= MAX_SECTIONS ? 'disabled' : ''}>Duplicate</button><button class="sm" data-a="del" ${st.sections.length <= 1 ? 'disabled' : ''}>Delete</button></div>
    </article>`).join('') + (st.sections.length < MAX_SECTIONS ? '<button class="sc newsc" data-a="new">+ New section</button>' : '');
  };
  const render = () => { renderMode(); renderOrder(); renderPads(); renderCards(); };

  // ---- position ----
  function showPos() {
    q('tl').querySelectorAll('.blk').forEach((b) => {
      const on = st.mode === 'song' && +b.dataset.i === pos.order;
      b.classList.toggle('now', on);
      const s = st.sections[st.order[+b.dataset.i]];
      b.querySelector('.prog').style.width = on ? ((pos.bar + 1) / s.bars * 100) + '%' : '0';
    });
    q('pads').querySelectorAll('button').forEach((b) => {
      const i = +b.dataset.s;
      b.classList.toggle('now', st.mode !== 'pattern' && i === pos.section);
      b.classList.toggle('queued', i === queued);
      b.classList.toggle('cue', pos.section < 0 && st.mode === 'live' && i === st.cue);
    });
    q('cards').querySelectorAll('.sc[data-s]').forEach((c) => c.classList.toggle('now', st.mode !== 'pattern' && +c.dataset.s === pos.section));
  }

  /** Called with each step as it is heard. */
  const show = (m, recording = false) => {
    const p = m.n < 0 || m.sp < 0 ? { order: -1, section: -1, bar: 0 } : { order: (m.sp >> 16) & 255, section: (m.sp >> 8) & 255, bar: m.sp & 255 };
    const q2 = m.n < 0 ? -1 : m.q;
    display(playbackPosition(st, p, m.n, q2), recording);
    const started = p.section >= 0 && p.bar === 0 && m.n % 16 === 0;
    if (rec && st.mode === 'live' && started && st.order.length < MAX_ORDER) {
      st.order.push(p.section);
      pushOrder();
      save();
      pos = p; queued = q2;
      renderOrder();
      return;
    }
    if (p.order === pos.order && p.section === pos.section && p.bar === pos.bar && q2 === queued) return;
    pos = p; queued = q2;
    showPos();
  };

  // ---- editing ----
  const changed = (i) => { pushSection(i); save(); };
  const reindex = () => { st.sections.forEach((_, i) => pushSection(i)); pushOrder(); };

  q('mode').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    st.mode = b.dataset.m;
    if (st.mode !== 'live') { rec = false; }
    pushMode();
    if (st.mode === 'live') engine.call('trigger_section', st.cue);
    save(); renderMode(); renderOrder(); showPos();
  });
  q('rec').addEventListener('click', () => { rec = !rec; renderMode(); });
  q('clearOrder').addEventListener('click', () => { st.order = []; pushOrder(); save(); renderOrder(); renderCards(); });

  q('tl').addEventListener('click', (e) => {
    const b = e.target.closest('button[data-a]'), blk = e.target.closest('.blk');
    if (!b || !blk) return;
    const i = +blk.dataset.i, a = b.dataset.a, o = st.order;
    if (a === 'del') o.splice(i, 1);
    if (a === 'left' && i > 0) [o[i - 1], o[i]] = [o[i], o[i - 1]];
    if (a === 'right' && i < o.length - 1) [o[i + 1], o[i]] = [o[i], o[i + 1]];
    pushOrder(); save(); renderOrder(); renderCards();
  });

  q('pads').addEventListener('click', (e) => {
    const b = e.target.closest('button');
    if (!b) return;
    st.cue = +b.dataset.s;
    if (st.mode !== 'live') { st.mode = 'live'; pushMode(); renderMode(); renderOrder(); }
    engine.call('trigger_section', st.cue);
    save(); showPos();
  });

  q('cards').addEventListener('click', (e) => {
    const b = e.target.closest('[data-a]');
    if (!b) return;
    const a = b.dataset.a;
    if (a === 'new') {
      st.sections.push(section('Section ' + (st.sections.length + 1), 4, units.map((u) => u.bank)));
      pushSection(st.sections.length - 1); save(); renderPads(); renderCards();
      return;
    }
    const i = +b.closest('.sc').dataset.s, s = st.sections[i];
    if (a === 'add' && st.order.length < MAX_ORDER) { st.order.push(i); pushOrder(); save(); renderOrder(); renderCards(); return; }
    if (a === 'barsDown' || a === 'barsUp') { s.bars = Math.max(1, Math.min(64, s.bars + (a === 'barsUp' ? 1 : -1))); changed(i); renderOrder(); renderPads(); renderCards(); return; }
    if (a === 'mute') { const k = +b.dataset.k; s.mutes[k] = !s.mutes[k]; b.setAttribute('aria-pressed', s.mutes[k]); changed(i); return; }
    if (a === 'echo' || a === 'hall') { s[a] = !s[a]; b.setAttribute('aria-pressed', s[a]); changed(i); return; }
    if (a === 'dup' && st.sections.length < MAX_SECTIONS) {
      const c = JSON.parse(JSON.stringify(s));
      c.name = (s.name + ' 2').slice(0, 20);
      st.sections.splice(i + 1, 0, c);
      st.order = st.order.map((x) => (x > i ? x + 1 : x));
      if (st.cue > i) st.cue++;
    }
    if (a === 'del' && st.sections.length > 1) {
      st.sections.splice(i, 1);
      st.order = st.order.filter((x) => x !== i).map((x) => (x > i ? x - 1 : x));
      st.cue = Math.min(st.cue > i ? st.cue - 1 : st.cue === i ? 0 : st.cue, st.sections.length - 1);
    }
    reindex(); save(); render();
  });
  q('cards').addEventListener('change', (e) => {
    const f = e.target.dataset.f, card = e.target.closest('.sc');
    if (!f || !card) return;
    const i = +card.dataset.s, s = st.sections[i], v = e.target.value;
    if (f === 'name') { s.name = v.trim().slice(0, 20) || 'Section'; save(); renderOrder(); renderPads(); return; }
    if (f === 'tempo') { const t = Math.round(+v); s.tempo = t >= 60 && t <= 200 ? t : 0; e.target.value = s.tempo || ''; }
    if (f === 'bank') s.banks[+e.target.dataset.k] = +v;
    if (f === 'fill') s.fills[+e.target.dataset.k] = +v;
    changed(i);
  });

  // ---- state ----
  const state = () => st;
  const restore = (o) => {
    if (!o || !Array.isArray(o.sections) || !o.sections.length) return;
    const n = Math.min(MAX_SECTIONS, o.sections.length);
    const bank = (x) => (Number.isInteger(x) && x >= 0 && x < 8 ? x : -1);
    st = {
      mode: MODES.includes(o.mode) ? o.mode : 'pattern',
      sections: o.sections.slice(0, n).map((s) => section(String(s.name || 'Section').slice(0, 20), Math.max(1, Math.min(64, s.bars | 0 || 4)),
        // Songs from before Orbit-1 have four banks: Orbit-1 sits those sections out.
        units.map((_, k) => bank(s.banks?.[k])), {
          tempo: s.tempo >= 60 && s.tempo <= 200 ? s.tempo : 0,
          fills: units.map((_, k) => bank(s.fills?.[k])),
          mutes: units.map((_, k) => !!s.mutes?.[k]),
          echo: s.echo !== false, hall: s.hall !== false,
        })),
      order: (Array.isArray(o.order) ? o.order : []).filter((x) => Number.isInteger(x) && x >= 0 && x < n).slice(0, MAX_ORDER),
      cue: Number.isInteger(o.cue) && o.cue >= 0 && o.cue < n ? o.cue : 0,
    };
  };

  return { render, push, show, state, restore, mode: () => st.mode };
}
