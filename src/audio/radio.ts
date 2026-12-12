// Original procedural "old radio" swing music + wasteland ambience, all synthesized with WebAudio.
// Every bar is generated from a jazz chord progression so the tune keeps varying.

const NOTE = (n: number) => 440 * Math.pow(2, (n - 69) / 12);

// progressions in C (semitone offsets of chord roots + quality); key is transposed per song
type Chord = { root: number; q: 'maj7' | 'm7' | '7' | '6' | 'dim7' };
const SONGS: Chord[][] = [
  [{ root: 0, q: '6' }, { root: 9, q: 'm7' }, { root: 2, q: 'm7' }, { root: 7, q: '7' }],
  [{ root: 0, q: 'maj7' }, { root: 4, q: '7' }, { root: 9, q: 'm7' }, { root: 2, q: '7' }, { root: 2, q: 'm7' }, { root: 7, q: '7' }, { root: 0, q: '6' }, { root: 7, q: '7' }],
  [{ root: 5, q: 'maj7' }, { root: 6, q: 'dim7' }, { root: 0, q: '6' }, { root: 9, q: '7' }, { root: 2, q: 'm7' }, { root: 7, q: '7' }],
];
const SHAPES: Record<Chord['q'], number[]> = { maj7: [0, 4, 7, 11], m7: [0, 3, 7, 10], '7': [0, 4, 7, 10], '6': [0, 4, 7, 9], dim7: [0, 3, 6, 9] };

export class Radio {
  private ctx: AudioContext | null = null;
  private music!: GainNode;
  private sfx!: GainNode;
  private radioIn!: GainNode;
  private nextBar = 0;
  private bar = 0;
  private song = SONGS[0];
  private key = 5;
  private tempo = 100;
  enabled = true;

  /** Must be called from a user gesture (iOS requirement). */
  start() {
    if (this.ctx) {
      void this.ctx.resume();
      return;
    }
    const AC = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    const ctx = (this.ctx = new AC());
    const master = ctx.createGain();
    master.gain.value = 0.8;
    master.connect(ctx.destination);
    // radio chain: band-limited, slightly overdriven speaker with tape wobble
    this.radioIn = ctx.createGain();
    const hp = ctx.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 320;
    const lp = ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 3200;
    const shaper = ctx.createWaveShaper();
    const curve = new Float32Array(256);
    for (let i = 0; i < 256; i++) {
      const x = (i / 128) - 1;
      curve[i] = Math.tanh(x * 2.2) * 0.8;
    }
    shaper.curve = curve;
    this.music = ctx.createGain();
    this.music.gain.value = 0.35;
    this.radioIn.connect(hp).connect(lp).connect(shaper).connect(this.music).connect(master);
    this.sfx = ctx.createGain();
    this.sfx.gain.value = 0.5;
    this.sfx.connect(master);
    this.crackle();
    this.wind(master);
    this.newSong();
    this.nextBar = ctx.currentTime + 0.3;
    window.setInterval(() => this.schedule(), 120);
  }

  setEnabled(on: boolean) {
    this.enabled = on;
    if (this.music && this.ctx) this.music.gain.setTargetAtTime(on ? 0.35 : 0, this.ctx.currentTime, 0.2);
  }

  suspend() {
    void this.ctx?.suspend();
  }

  private noiseBuffer(sec: number) {
    const ctx = this.ctx!;
    const b = ctx.createBuffer(1, ctx.sampleRate * sec, ctx.sampleRate);
    const d = b.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
    return b;
  }

  private crackle() {
    const ctx = this.ctx!;
    const b = ctx.createBuffer(1, ctx.sampleRate * 4, ctx.sampleRate);
    const d = b.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() < 0.0008 ? (Math.random() * 2 - 1) * 0.8 : (Math.random() * 2 - 1) * 0.015;
    const src = ctx.createBufferSource();
    src.buffer = b;
    src.loop = true;
    const g = ctx.createGain();
    g.gain.value = 0.5;
    src.connect(g).connect(this.radioIn);
    src.start();
  }

  private wind(out: AudioNode) {
    const ctx = this.ctx!;
    const src = ctx.createBufferSource();
    src.buffer = this.noiseBuffer(6);
    src.loop = true;
    const f = ctx.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = 500;
    f.Q.value = 0.7;
    const lfo = ctx.createOscillator();
    lfo.frequency.value = 0.07;
    const lfoG = ctx.createGain();
    lfoG.gain.value = 260;
    lfo.connect(lfoG).connect(f.frequency);
    const g = ctx.createGain();
    g.gain.value = 0.05;
    src.connect(f).connect(g).connect(out);
    src.start();
    lfo.start();
  }

  private newSong() {
    this.song = SONGS[Math.floor(Math.random() * SONGS.length)];
    this.key = [0, 3, 5, 7, 10][Math.floor(Math.random() * 5)];
    this.tempo = 88 + Math.random() * 26;
    this.bar = 0;
  }

  private schedule() {
    const ctx = this.ctx!;
    while (this.nextBar < ctx.currentTime + 0.6) {
      this.playBar(this.nextBar);
      this.nextBar += (60 / this.tempo) * 4;
      if (++this.bar >= this.song.length * 4) {
        this.newSong();
        this.nextBar += 1.5; // a pause between "records"
      }
    }
  }

  private tone(t: number, freq: number, dur: number, vol: number, type: OscillatorType, detune = 0) {
    const ctx = this.ctx!;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.value = freq;
    o.detune.value = detune + Math.sin(t * 2.1) * 6; // tape wow
    const g = ctx.createGain();
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(vol, t + 0.012);
    g.gain.exponentialRampToValueAtTime(0.0008, t + dur);
    o.connect(g).connect(this.radioIn);
    o.start(t);
    o.stop(t + dur + 0.05);
  }

  private brush(t: number, vol: number) {
    const ctx = this.ctx!;
    const s = ctx.createBufferSource();
    s.buffer = this.noiseBuffer(0.2);
    const f = ctx.createBiquadFilter();
    f.type = 'highpass';
    f.frequency.value = 2500;
    const g = ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + 0.12);
    s.connect(f).connect(g).connect(this.radioIn);
    s.start(t);
  }

  private playBar(t0: number) {
    const beat = 60 / this.tempo;
    const swing = beat * 0.66;
    const chord = this.song[Math.floor(this.bar / 2) % this.song.length];
    const root = 48 + this.key + chord.root;
    const shape = SHAPES[chord.q];
    // walking bass
    const walk = [0, shape[1], shape[2], shape[3] === 9 || shape[3] === 10 ? 10 : 11];
    for (let b = 0; b < 4; b++) this.tone(t0 + b * beat, NOTE(root - 12 + walk[b] - (b === 3 ? 0 : 0)), beat * 0.9, 0.22, 'triangle');
    // comping piano on 2 and 4
    for (const b of [1, 3]) for (const iv of shape) this.tone(t0 + b * beat, NOTE(root + 12 + iv), beat * 0.6, 0.05, 'sine', 4);
    // brushes with swing
    for (let b = 0; b < 4; b++) {
      this.brush(t0 + b * beat, b % 2 ? 0.12 : 0.06);
      this.brush(t0 + b * beat + swing, 0.04);
    }
    // melody: chord tones and passing notes, phrased in two-bar call/response
    const phrase = this.bar % 4 < 2;
    let n = root + 24 + shape[Math.floor(Math.random() * 4)];
    for (let b = 0; b < 4; b++) {
      if (Math.random() < (phrase ? 0.75 : 0.45)) {
        const off = Math.random() < 0.5 ? 0 : swing;
        n += [-2, -1, 1, 2, 3, -3][Math.floor(Math.random() * 6)];
        const pc = ((n - root) % 12 + 12) % 12;
        if (!shape.includes(pc) && off === 0) n += 1; // land on chord tones on the beat
        this.tone(t0 + b * beat + off, NOTE(n), beat * 0.8, 0.09, 'square', -1200);
        this.tone(t0 + b * beat + off, NOTE(n), beat * 0.8, 0.05, 'triangle');
      }
    }
  }

  // ---- sound effects (dry, not through the radio) ----
  private burst(freq: number, dur: number, vol: number, type: BiquadFilterType = 'lowpass') {
    if (!this.ctx || !this.enabled) return;
    const ctx = this.ctx;
    const t = ctx.currentTime;
    const s = ctx.createBufferSource();
    s.buffer = this.noiseBuffer(dur + 0.05);
    const f = ctx.createBiquadFilter();
    f.type = type;
    f.frequency.setValueAtTime(freq, t);
    f.frequency.exponentialRampToValueAtTime(Math.max(40, freq * 0.2), t + dur);
    const g = ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    s.connect(f).connect(g).connect(this.sfx);
    s.start(t);
  }

  private blip(f0: number, f1: number, dur: number, vol: number, type: OscillatorType = 'square') {
    if (!this.ctx || !this.enabled) return;
    const ctx = this.ctx;
    const t = ctx.currentTime;
    const o = ctx.createOscillator();
    o.type = type;
    o.frequency.setValueAtTime(f0, t);
    o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    const g = ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g).connect(this.sfx);
    o.start(t);
    o.stop(t + dur + 0.02);
  }

  shot(kind: string, near: number) {
    if (near <= 0.02) return;
    if (kind === 'cannon') this.burst(2200, 0.12, 0.25 * near);
    else if (kind === 'rocket') this.burst(900, 0.35, 0.2 * near, 'bandpass');
    else this.blip(1800, 300, 0.18, 0.08 * near, 'sawtooth');
  }
  boom(near: number, big = false) {
    if (near <= 0.02) return;
    this.burst(big ? 500 : 900, big ? 1.6 : 0.6, (big ? 0.9 : 0.5) * near);
    this.blip(big ? 90 : 140, 30, big ? 1.2 : 0.4, 0.4 * near, 'sine');
  }
  ui() {
    this.blip(900, 1200, 0.05, 0.06, 'square');
  }
  chime(good: boolean) {
    if (!this.ctx || !this.enabled) return;
    const notes = good ? [72, 76, 79] : [67, 63, 60];
    notes.forEach((n, i) => setTimeout(() => this.blip(NOTE(n), NOTE(n), 0.25, 0.07, 'triangle'), i * 90));
  }
}

export const radio = new Radio();
