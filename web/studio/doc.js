// The open song as a document: its name, its file, and whether it has
// unsaved changes. Handles New, Open, Save and Save As.
//
// In the Mac app these come from the File menu (`pulsar://menu` events) and
// use native panels and files in ~/Music/Pulsar. In a browser, small buttons
// in the transport download and import `.pulsar.json` files instead.

import { toFile, fromFile } from './songfile.js';

const TAURI = typeof window !== 'undefined' && window.__TAURI__ && window.__TAURI__.core ? window.__TAURI__ : null;
const STORE = 'pulsarDoc';
const invoke = (cmd, args) => TAURI.core.invoke(cmd, args);

/**
 * studio: { snapshot(), apply(state), defaults(), stop(), togglePlay(), showView(v), exportAudio(), flush() }
 */
export function createDoc(studio) {
  let doc = { name: 'Untitled', path: null, clean: null };
  try { Object.assign(doc, JSON.parse(localStorage.getItem(STORE) || '{}')); } catch (e) { /* fine */ }
  const current = () => JSON.stringify(studio.snapshot());
  if (doc.clean === null) doc.clean = current();

  const isDirty = () => current() !== doc.clean;
  const nameEl = document.getElementById('docname');

  function show() {
    const edited = isDirty();
    if (nameEl) {
      nameEl.textContent = doc.name;
      nameEl.title = doc.path || 'Not saved to a file yet';
      nameEl.classList.toggle('edited', edited);
    }
    if (TAURI) invoke('set_doc', { name: doc.name, edited }).catch(() => {});
    else document.title = `${doc.name}${edited ? ' (edited)' : ''} — Pulsar Studio`;
  }
  function keep() {
    try { localStorage.setItem(STORE, JSON.stringify(doc)); } catch (e) { /* fine */ }
    show();
  }
  const markClean = (name, path) => { doc = { name, path, clean: current() }; keep(); };

  const fail = (title, e) => {
    const message = (e && e.message) || String(e);
    if (TAURI) invoke('show_error', { title, message });
    else alert(`${title}\n\n${message}`);
  };

  /**
   * Deal with unsaved changes. Resolves 'ok' (nothing to lose, or saved),
   * 'discard' (the user chose Don't Save) or null (cancelled).
   */
  async function settle() {
    if (!isDirty()) return 'ok';
    if (!TAURI) return confirm(`Discard the unsaved changes to “${doc.name}”?`) ? 'discard' : null;
    const a = await invoke('ask_unsaved', { name: doc.name });
    if (a === 'cancel') return null;
    if (a === 'save') return (await save()) ? 'ok' : null;
    return 'discard';
  }

  function load(text, name, path) {
    let parsed;
    try { parsed = fromFile(text); } catch (e) { fail("Couldn't open the song", e); return false; }
    studio.stop();
    studio.apply(parsed.state);
    markClean(path ? name : parsed.name, path);
    return true;
  }

  async function newSong() {
    if (!(await settle())) return;
    studio.stop();
    studio.apply(studio.defaults());
    markClean('Untitled', null);
  }

  async function open() {
    if (!(await settle())) return;
    if (!TAURI) { pickFile(); return; }
    try {
      const d = await invoke('song_open');
      if (d) load(d.text, d.name, d.path);
    } catch (e) { fail("Couldn't open the song", e); }
  }

  async function openPath(path) {
    if (!(await settle())) return;
    try {
      const d = await invoke('song_open_path', { path });
      load(d.text, d.name, d.path);
    } catch (e) { fail("Couldn't open the song", e); }
  }

  /** Resolves true once saved. */
  async function save() {
    if (!TAURI) { download(); return true; }
    if (!doc.path) return saveAs();
    try {
      const d = await invoke('song_save', { path: doc.path, text: toFile(doc.name, studio.snapshot()) });
      markClean(d.name, d.path);
      return true;
    } catch (e) {
      // The app only saves over a file chosen in a panel or in Open Recent.
      if (String(e) === 'needs-save-as') return saveAs();
      fail("Couldn't save the song", e);
      return false;
    }
  }

  async function saveAs() {
    if (!TAURI) { download(); return true; }
    try {
      const d = await invoke('song_save_as', { name: doc.name, text: toFile(doc.name, studio.snapshot()) });
      if (!d) return false;
      // The file is named by the user; keep the name inside it in step.
      if (d.name !== doc.name) await invoke('song_save', { path: d.path, text: toFile(d.name, studio.snapshot()) });
      markClean(d.name, d.path);
      return true;
    } catch (e) { fail("Couldn't save the song", e); return false; }
  }

  async function close() {
    const a = await settle();
    if (!a) return;
    studio.stop();
    // Don't Save means the edits go: put the studio back as it was last
    // saved, or the next launch would bring them back looking saved.
    if (a === 'discard') {
      try { studio.apply(JSON.parse(doc.clean)); } catch (e) { /* keep what's there */ }
    }
    studio.flush();
    doc.clean = current();
    keep();
    invoke('close_app');
  }

  // ---- browser: download and import ----
  function download() {
    let name = doc.name;
    if (name === 'Untitled') {
      const n = prompt('Name this song', 'Untitled');
      if (n === null) return;
      name = n.trim() || 'Untitled';
    }
    const blob = new Blob([toFile(name, studio.snapshot())], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = `${name}.pulsar.json`;
    document.body.append(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    markClean(name, null);
  }
  function pickFile() {
    const input = document.createElement('input');
    input.type = 'file';
    input.accept = '.json,application/json';
    input.addEventListener('change', async () => {
      const f = input.files && input.files[0];
      if (f) load(await f.text(), f.name.replace(/\.pulsar\.json$|\.json$/i, ''), null);
    });
    input.click();
  }

  // ---- wiring ----
  if (TAURI) {
    document.body.classList.add('app');
    TAURI.event.listen('pulsar://menu', ({ payload: m }) => {
      const run = {
        new: newSong, open, save, 'save-as': saveAs, close, quit: close,
        export: () => studio.exportAudio(),
        'open-path': () => openPath(m.path),
        play: () => studio.togglePlay(),
        'view:rack': () => studio.showView('rack'),
        'view:mixer': () => studio.showView('mixer'),
        'view:modular': () => studio.showView('modular'),
        'view:song': () => studio.showView('song'),
      }[m.id];
      if (run) run();
    });
  } else {
    const bar = document.getElementById('filebar');
    if (bar) {
      bar.hidden = false;
      bar.addEventListener('click', (e) => {
        const b = e.target.closest('button');
        if (!b) return;
        ({ new: newSong, open, save })[b.dataset.a]?.();
      });
    }
  }
  show();

  return {
    /** Call after every change. */
    changed: show,
    state: () => ({ ...doc, edited: isDirty() }),
    name: () => doc.name,
  };
}
