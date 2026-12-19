// File › Export Audio…: render the song to a WAV in the Mac app.
//
// The studio is described to the native mixdown as the same engine calls
// the live engine gets (engine.capture), so what you hear is what you get.

const TAURI = typeof window !== 'undefined' && window.__TAURI__ && window.__TAURI__.core ? window.__TAURI__ : null;
const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const mmss = (s) => { const t = Math.round(s); return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`; };
/** A level for display: one decimal, a real minus sign, "—" for silence. */
const lv = (v) => (!Number.isFinite(v) || v <= -199 ? '—' : v.toFixed(1).replace('-', '−'));
const LOUDNESS = [
  ['mixed', 'As mixed'],
  ['-14', 'Streaming · −14 LUFS'],
  ['-11', 'Balanced · −11 LUFS'],
  ['-8', 'Club · −8 LUFS'],
  ['custom', 'Your own'],
];
/** Limiting beyond this at the loudest moment costs punch: say so. */
const HEAVY_DB = 6;

/**
 * studio: { calls(), songInfo() → { mode, bars, tempo }, docName() }
 */
export function createExport(studio) {
  if (!TAURI) return { open: () => {} };
  const dlg = document.createElement('dialog');
  dlg.className = 'export';
  document.body.append(dlg);
  let prefs = { what: 'song', bars: 8, bits: 24, rate: 48000, tail: true, loud: 'mixed', lufs: -12 };
  try {
    const p = JSON.parse(localStorage.getItem('pulsarExport') || '{}');
    if (p && typeof p === 'object') {
      if (p.what === 'song' || p.what === 'bars') prefs.what = p.what;
      if (Number.isFinite(p.bars)) prefs.bars = Math.max(1, Math.min(512, Math.round(p.bars)));
      if (p.bits === 16 || p.bits === 24) prefs.bits = p.bits;
      if (p.rate === 44100 || p.rate === 48000) prefs.rate = p.rate;
      prefs.tail = p.tail !== false;
      if (LOUDNESS.some(([v]) => v === p.loud)) prefs.loud = p.loud;
      if (Number.isFinite(p.lufs)) prefs.lufs = Math.max(-30, Math.min(-5, p.lufs));
    }
  } catch (e) { /* fine */ }
  let busy = false;

  function form() {
    const info = studio.songInfo();
    const songOk = info.mode === 'song' && info.bars > 0;
    const what = songOk ? prefs.what : 'bars';
    const secs = (bars) => (bars * 4 * 60) / info.tempo;
    const modeText = { pattern: 'each box looping the bank on its panel', song: 'the song from the top', live: 'the cued section, looping' }[info.mode];
    dlg.innerHTML = `<form method="dialog">
      <h2>Export audio</h2>
      <fieldset><legend>What to render</legend>
        <label class="${songOk ? '' : 'off'}"><input type="radio" name="what" value="song" ${what === 'song' ? 'checked' : ''} ${songOk ? '' : 'disabled'}>
          The song, once through${songOk ? ` <small>${info.bars} bars · about ${mmss(secs(info.bars))}</small>` : ' <small>switch the Song view to Song mode with a song order</small>'}</label>
        <label><input type="radio" name="what" value="bars" ${what === 'bars' ? 'checked' : ''}>
          <input type="number" name="bars" min="1" max="512" value="${prefs.bars}" aria-label="Bars"> bars of ${esc(modeText)} <small data-r="barsecs"></small></label>
      </fieldset>
      <fieldset class="row"><legend>Format</legend>
        <label><select name="mode" aria-label="Output"><option value="mix">Stereo mix</option><option value="mastered">Stems · mastered</option><option value="dry">Stems · dry</option></select></label>
        <label>WAV <select name="bits"><option value="24" ${prefs.bits == 24 ? 'selected' : ''}>24-bit</option><option value="16" ${prefs.bits == 16 ? 'selected' : ''}>16-bit (dithered)</option></select></label>
        <label><select name="rate"><option value="48000" ${prefs.rate == 48000 ? 'selected' : ''}>48 kHz</option><option value="44100" ${prefs.rate == 44100 ? 'selected' : ''}>44.1 kHz</option></select></label>
      </fieldset>
      <fieldset><legend>Loudness</legend>
        <label><select name="loud">${LOUDNESS.map(([v, t]) => `<option value="${v}" ${prefs.loud === v ? 'selected' : ''}>${t}</option>`).join('')}</select>
          <span class="own" ${prefs.loud === 'custom' ? '' : 'hidden'}><input type="number" name="lufs" min="-30" max="-5" step="0.5" value="${prefs.lufs}" aria-label="Target loudness in LUFS"> LUFS</span></label>
        <small data-r="loudhint"></small>
      </fieldset>
      ${studio.take().length ? `<p class="takenote">Includes your take (${studio.take().length} moves), so knob rides and live notes are in the file. Turn Play take off to leave it out.</p>` : ''}
      <label class="check"><input type="checkbox" name="tail" ${prefs.tail ? 'checked' : ''}> Let echo and reverb ring out at the end (up to 10 s)</label>
      <label class="check" hidden data-r="long"><input type="checkbox" name="allowLong"> At the slowest tempo this could exceed one hour. Continue knowing that an overlong render will stop without saving.</label>
      <div class="prog" hidden><i></i><span>Rendering…</span></div>
      <p class="done" hidden></p>
      <menu><button value="cancel" class="sm" data-a="cancel">Cancel</button><button class="sm go" data-a="go">Export…</button></menu>
    </form>`;
    const f = dlg.querySelector('form');
    f.addEventListener('input', e => {
      if (e.target !== f.allowLong) {
        f.allowLong.checked = false;
        f.querySelector('[data-r=long]').hidden = true;
      }
    });
    const barsecs = () => { dlg.querySelector('[data-r=barsecs]').textContent = `about ${mmss(secs(+f.bars.value || 1))}`; };
    f.bars.addEventListener('input', () => { barsecs(); f.querySelector('input[value=bars]').checked = true; });
    barsecs();
    const loudhint = () => {
      const stems = f.mode.value !== 'mix';
      f.loud.disabled = stems;
      f.lufs.disabled = stems || f.loud.value !== 'custom';
      const custom = !stems && f.loud.value === 'custom';
      dlg.querySelector('.own').hidden = !custom;
      if (stems) {
        dlg.querySelector('[data-r=loudhint]').textContent = 'Seven aligned WAVs in a new folder. ' + (f.mode.value === 'dry'
          ? 'Instrument outputs before effects, pan and faders. Mutes and solos still apply.'
          : 'Each strip through its sends and the master separately. Compression can make their sum differ from the mix.');
        return;
      }
      dlg.querySelector('[data-r=loudhint]').textContent = f.loud.value === 'mixed'
        ? 'Exactly as you hear it, through Glue and Wall as set.'
        : 'Turned up or down to this loudness, with Wall holding true peaks under −1 dBTP. It renders two to four times to land on it.';
    };
    f.mode.addEventListener('change', loudhint);
    f.loud.addEventListener('change', loudhint);
    loudhint();
    f.addEventListener('submit', (e) => {
      const b = e.submitter && e.submitter.dataset.a;
      if (b === 'cancel' || b === 'close') { if (busy) e.preventDefault(); return; }
      e.preventDefault();
      if (b === 'reveal') { TAURI.core.invoke('reveal', { path: dlg.dataset.path }); return; }
      if (b === 'go') run(f, info);
    });
  }

  async function run(f, info) {
    const what = f.what.value === 'song' ? 'song' : 'bars';
    const lufs = Math.max(-30, Math.min(-5, Number.isFinite(+f.lufs.value) ? +f.lufs.value : -12));
    prefs = { what, bars: Math.max(1, Math.min(512, Math.round(+f.bars.value || 8))), bits: +f.bits.value, rate: +f.rate.value, tail: f.tail.checked, loud: f.loud.value, lufs };
    const mode = f.mode.value;
    const targetLufs = mode !== 'mix' || prefs.loud === 'mixed' ? null : prefs.loud === 'custom' ? lufs : +prefs.loud;
    try { localStorage.setItem('pulsarExport', JSON.stringify(prefs)); } catch (e) { /* fine */ }
    const bars = what === 'song' ? info.bars : prefs.bars;
    const calls = studio.calls(), take = studio.take();
    // A section or take can change tempo. Warn on the longest possible run.
    let slowest = info.tempo;
    const consider = (name, a) => {
      if ((name === 'set_section' || (name === 'set_param' && a[0] === 255 && a[1] === 0)) && a[2] > 0)
        slowest = Math.min(slowest, a[2]);
    };
    calls.forEach(([name, a]) => consider(name, a));
    take.forEach(([, name, a]) => consider(name, a));
    const long = bars * 240 > 3600 * slowest;
    f.querySelector('[data-r=long]').hidden = !long;
    if (long && !f.allowLong.checked) {
      f.allowLong.focus();
      return;
    }
    const prog = dlg.querySelector('.prog'), bar = prog.querySelector('i'), done = dlg.querySelector('.done');
    const buttons = dlg.querySelectorAll('menu button');
    busy = true;
    buttons.forEach((b) => (b.disabled = true));
    done.hidden = true;
    const un = await TAURI.event.listen('pulsar://export', (e) => {
      prog.hidden = false;
      bar.style.width = `${Math.round(e.payload * 100)}%`;
    });
    try {
      const r = await TAURI.core.invoke('export_audio', {
        req: { mode, name: studio.docName(), calls, take, samples: studio.samples(), bars, sampleRate: prefs.rate, bits: prefs.bits, maxTail: prefs.tail ? 10 : 0.05, targetLufs },
      });
      if (r) {
        dlg.dataset.path = r.path;
        const file = r.path.split('/').pop();
        done.innerHTML = mode !== 'mix' ? `Saved seven ${mode} stems in <b>${esc(file)}</b> · ${mmss(r.seconds)} each` : `Saved <b>${esc(file)}</b> · ${mmss(r.seconds)}${r.tail > 0.2 ? ` (with ${r.tail.toFixed(1)} s of tail)` : ''}`
          + `<br><b>${lv(r.lufs)} LUFS</b> integrated · true peak ${lv(r.truePeakDb)} dBTP · range ${r.rangeLu.toFixed(1)} LU · loudest 3 s ${lv(r.maxShortLufs)} LUFS`
          + summaryNote(r);
        done.hidden = false;
        dlg.querySelector('menu').innerHTML = '<button class="sm" data-a="reveal">Show in Finder</button><button value="close" class="sm go" data-a="close">Done</button>';
      }
    } catch (e) {
      done.textContent = `Export failed: ${e}`;
      done.hidden = false;
    } finally {
      un();
      busy = false;
      prog.hidden = true;
      dlg.querySelectorAll('menu button').forEach((b) => (b.disabled = false));
    }
  }

  /** What the numbers mean, when there's something worth saying. */
  function summaryNote(r) {
    const notes = [];
    if (r.targetLufs != null && r.lufs < r.targetLufs - 0.3) {
      notes.push(`${lv(r.targetLufs)} LUFS was out of reach: this mix only gets to ${lv(r.lufs)} LUFS at −1 dBTP before more gain just crushes it. Louder needs a fuller mix (more going on between the hits), not more limiting.`);
    }
    if (r.maxReductionDb > HEAVY_DB) {
      notes.push(`Wall took off up to ${r.maxReductionDb.toFixed(1)} dB at the loudest moment, so hits lose some punch. A lower target, or taming the loudest box in the mix, keeps more.`);
    } else if (r.targetLufs != null) {
      notes.push(`${r.pushDb >= 0 ? 'Turned up' : 'Turned down'} ${Math.abs(r.pushDb).toFixed(1)} dB; Wall took off up to ${r.maxReductionDb.toFixed(1)} dB.`);
    }
    return notes.map((n) => `<small>${esc(n)}</small>`).join('');
  }

  dlg.addEventListener('cancel', (e) => { if (busy) e.preventDefault(); });
  return {
    open() {
      if (busy) { dlg.showModal(); return; }
      form();
      dlg.showModal();
    },
  };
}
