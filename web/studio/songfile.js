// Song files: the whole studio as one JSON document.
//
//   { "format": "pulsar-song", "version": 1, "name": "Acid jam",
//     "tempo": 124, "swing": 0.1, "master": 0.85,
//     "units": { "p16": {…}, "v9": {…}, "sq": {…}, "nv": {…} },
//     "mixer": {…}, "song": {…}, "take": {…} }   (take is optional)
//
// Each part's contents are whatever that part's state() returns and its
// restore() accepts; restore() already copes with missing or older fields,
// so the file format only versions the outer shape. No DOM in this module:
// tools/test_songfile.mjs runs it under Node.

export const FORMAT = 'pulsar-song';
export const VERSION = 1;
export const UNIT_KEYS = ['p16', 'v9', 'sq', 'nv', 'ob', 'mod'];

/** Studio state → file text. */
export function toFile(name, s) {
  const doc = {
    format: FORMAT,
    version: VERSION,
    name: name || 'Untitled',
    tempo: s.tempo,
    swing: s.swing,
    master: s.master,
    units: Object.fromEntries(UNIT_KEYS.map((k) => [k, s.units[k]])),
    mixer: s.mixer,
    song: s.song,
    take: s.take || undefined,
  };
  return pretty(doc, 0) + '\n';
}

/**
 * JSON with one key per line, but lists of plain values (a row of steps, a
 * set of banks) kept on one line, so files stay small and diff well.
 */
function pretty(v, depth) {
  const flat = (x) => x === null || typeof x !== 'object';
  if (Array.isArray(v) && v.every(flat)) return JSON.stringify(v);
  if (v === null || typeof v !== 'object') return JSON.stringify(v) ?? 'null';
  const pad = ' '.repeat(depth + 1), end = ' '.repeat(depth);
  const parts = Array.isArray(v)
    ? v.map((x) => pad + pretty(x, depth + 1))
    : Object.entries(v).filter(([, x]) => x !== undefined).map(([k, x]) => `${pad}${JSON.stringify(k)}: ${pretty(x, depth + 1)}`);
  if (!parts.length) return Array.isArray(v) ? '[]' : '{}';
  return Array.isArray(v) ? `[\n${parts.join(',\n')}\n${end}]` : `{\n${parts.join(',\n')}\n${end}}`;
}

/** File text → { name, state }. Throws an Error with a readable message. */
export function fromFile(text) {
  let doc;
  try {
    doc = JSON.parse(text);
  } catch (e) {
    throw new Error("This file isn't valid JSON, so it can't be a Pulsar song.");
  }
  if (!doc || typeof doc !== 'object' || doc.format !== FORMAT) {
    throw new Error("This file isn't a Pulsar song.");
  }
  if (!Number.isInteger(doc.version) || doc.version < 1) {
    throw new Error('This song file has no version number.');
  }
  if (doc.version > VERSION) {
    throw new Error(`This song was saved by a newer Pulsar (format ${doc.version}). Update Pulsar to open it.`);
  }
  doc = migrate(doc);
  const num = (x, lo, hi, d) => (typeof x === 'number' && isFinite(x) ? Math.min(hi, Math.max(lo, x)) : d);
  const units = doc.units && typeof doc.units === 'object' ? doc.units : {};
  return {
    name: typeof doc.name === 'string' && doc.name.trim() ? doc.name.trim() : 'Untitled',
    state: {
      tempo: Math.round(num(doc.tempo, 60, 180, 120)),
      swing: num(doc.swing, 0, 0.6, 0),
      master: num(doc.master, 0, 1, 0.85),
      units: Object.fromEntries(UNIT_KEYS.map((k) => [k, units[k] && typeof units[k] === 'object' ? units[k] : null])),
      mixer: doc.mixer && typeof doc.mixer === 'object' ? doc.mixer : null,
      song: doc.song && typeof doc.song === 'object' ? doc.song : null,
      take: doc.take && typeof doc.take === 'object' ? doc.take : null,
    },
  };
}

/** Bring an older document up to the current version, one step at a time. */
function migrate(doc) {
  // Version 1 is the first; future steps go here as `if (doc.version === 1) {…; doc.version = 2}`.
  return doc;
}
