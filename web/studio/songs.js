// Rack grooves: starting points written for this page. Drum rows use `x`
// for a hit; the bass line uses note names with ^/v (octave), a (accent),
// s (slide); chord lanes use 1–8 (a chord from the set), = (hold), - (rest).

export const SONGS = {
  'Acid house': {
    tempo: 124, swing: 0.12,
    v9: { BD: 'x...x...x...x...', CP: '....x.......x...', CH: 'x...x...x...x...', OH: '..x...x...x...x.', RD: '.x.x.x.x.x.x.x.x', AC: '..x...x...x...x.' },
    p16: { CB: '...x.....x....x.', RS: '......x.......x.' },
    sq: 'Ca C C^s D# - C C^a A#s G - Ca C D# Fs G^a -',
    nv: { set: 'Detroit stabs', patch: 'House stab', mode: 'chord', gate: 0.35, steps: '- - 1 - - - 1 - - - 4 - - - 4 -' },
  },
  'Electro funk': {
    tempo: 110, swing: 0,
    p16: { BD: 'x.....x...x..x..', SD: '....x.......x...', CH: 'x.x.x.x.x.x.x.x.', CB: '..........x.....', CP: '............x...', AC: 'x...x...x...x...' },
    v9: { RS: '..x...x....x..x.' },
    sq: 'Ca - C^ - G - A#s C - Ca D# - G - Fs Gv',
    nv: { set: 'Pop chords', patch: 'Brass', mode: 'chord', gate: 0.5, steps: '1 = = = - - - - 7 = = = 4 = - -' },
  },
  'Detroit': {
    tempo: 128, swing: 0.05,
    v9: { BD: 'x...x...x...x...', SD: '....x.......x...', CH: 'xx.xxx.xxx.xxx.x', OH: '..x...x...x...x.', CR: 'x...............', AC: 'x...x...x...x...' },
    p16: { CP: '....x.......x...', LT: '..............x.', HT: '...........x....', MT: '............x...' },
    sq: 'Ca C C^ C As G C^ C Ca D# F C^s C G F D#',
    nv: { set: 'Detroit stabs', patch: 'PWM strings', mode: 'arp', arp: 'up-down', gate: 0.6, steps: '1 = = = = = = = 3 = = = 5 = = =' },
  },
  'Slow 808': {
    tempo: 86, swing: 0.3,
    p16: { BD: 'x......xx.x.....', SD: '....x.......x...', CH: 'x.x.x.x.x.xxx.x.', OH: '.......x........', RS: '..........x.....', AC: '....x.......x...' },
    v9: {},
    sq: 'Cv - - Cvs D#v - - - Gv - Fv - D#vs C - -',
    nv: { set: 'Deep house', patch: 'Soft pad', mode: 'chord', gate: 0.9, steps: '1 = = = = = = = 2 = = = 5 = = =' },
  },
  // Odd lengths: the bass runs 7 steps and the chords 12 against 16-step drums,
  // so they drift and realign every few bars.
  'Phase (Reich)': {
    tempo: 118, swing: 0,
    p16: { BD: 'x...x...x...x...', CH: '..x...x...x...x.', AC: 'x...............' },
    v9: { RS: 'x..x..x..x..x..x' },
    sq: 'C D#a G A#s C^ G Fa', sqLen: 7,
    nv: { set: 'Deep house', patch: 'PWM strings', mode: 'arp', arp: 'up', gate: 0.5, steps: '1 = = = = = 3 = = = = =' }, nvLen: 12,
  },
};
