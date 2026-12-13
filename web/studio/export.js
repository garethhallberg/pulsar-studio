// File › Export Audio…: render the song to a WAV in the Mac app.
//
// The studio is described to the native mixdown as the same engine calls
// the live engine gets (engine.capture), so what you hear is what you get.

const TAURI = typeof window !== 'undefined' && window.__TAURI__ && window.__TAURI__.core ? window.__TAURI__ : null;
const esc = (t) => String(t).replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const mmss = (s) => { const t = Math.round(s); return `${Math.floor(t / 60)}:${String(t % 60).padStart(2, '0')}`; };

/**
 * studio: { calls(), songInfo() → { mode, bars, tempo }, docName() }
 */
export function createExport(studio) {
  if (!TAURI) return { open: () => {} };
  const dlg = document.createElement('dialog');
  dlg.className = 'export';
  document.body.append(dlg);
  let prefs = { what: 'song', bars: 8, bits: 24, rate: 48000, tail: true };
  try { Object.assign(prefs, JSON.parse(localStorage.getItem('pulsarExport') || '{}')); } catch (e) { /* fine */ }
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
        <label>WAV <select name="bits"><option value="24" ${prefs.bits == 24 ? 'selected' : ''}>24-bit</option><option value="16" ${prefs.bits == 16 ? 'selected' : ''}>16-bit (dithered)</option></select></label>
        <label><select name="rate"><option value="48000" ${prefs.rate == 48000 ? 'selected' : ''}>48 kHz</option><option value="44100" ${prefs.rate == 44100 ? 'selected' : ''}>44.1 kHz</option></select></label>
      </fieldset>
      ${studio.take().length ? `<p class="takenote">Includes your take (${studio.take().length} moves), so knob rides and live notes are in the file. Turn Play take off to leave it out.</p>` : ''}
      <label class="check"><input type="checkbox" name="tail" ${prefs.tail ? 'checked' : ''}> Let echo and reverb ring out at the end (up to 10 s)</label>
      <div class="prog" hidden><i></i><span>Rendering…</span></div>
      <p class="done" hidden></p>
      <menu><button value="cancel" class="sm" data-a="cancel">Cancel</button><button class="sm go" data-a="go">Export…</button></menu>
    </form>`;
    const f = dlg.querySelector('form');
    const barsecs = () => { dlg.querySelector('[data-r=barsecs]').textContent = `about ${mmss(secs(+f.bars.value || 1))}`; };
    f.bars.addEventListener('input', () => { barsecs(); f.querySelector('input[value=bars]').checked = true; });
    barsecs();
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
    prefs = { what, bars: Math.max(1, Math.min(512, Math.round(+f.bars.value || 8))), bits: +f.bits.value, rate: +f.rate.value, tail: f.tail.checked };
    try { localStorage.setItem('pulsarExport', JSON.stringify(prefs)); } catch (e) { /* fine */ }
    const bars = what === 'song' ? info.bars : prefs.bars;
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
        req: { name: studio.docName(), calls: studio.calls(), take: studio.take(), bars, sampleRate: prefs.rate, bits: prefs.bits, maxTail: prefs.tail ? 10 : 0.05 },
      });
      if (r) {
        dlg.dataset.path = r.path;
        const file = r.path.split('/').pop();
        done.innerHTML = `Saved <b>${esc(file)}</b> · ${mmss(r.seconds)}${r.tail > 0.2 ? ` (with ${r.tail.toFixed(1)} s of tail)` : ''} · peak ${r.peakDb.toFixed(1)} dBFS`;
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

  dlg.addEventListener('cancel', (e) => { if (busy) e.preventDefault(); });
  return {
    open() {
      if (busy) { dlg.showModal(); return; }
      form();
      dlg.showModal();
    },
  };
}
