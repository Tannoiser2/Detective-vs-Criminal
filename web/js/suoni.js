// Suoni sintetizzati (nessun file audio da scaricare): passi, fischietti, dadi, esplosioni.
let ctx = null;
export function sbloccaAudio() {
  try {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
  } catch (e) { /* niente audio */ }
}
function nota(f, t0, dur, tipo = 'sine', vol = 0.2, f2 = null) {
  if (!ctx) return;
  const o = ctx.createOscillator(), g = ctx.createGain();
  o.type = tipo;
  o.frequency.setValueAtTime(f, ctx.currentTime + t0);
  if (f2) o.frequency.exponentialRampToValueAtTime(f2, ctx.currentTime + t0 + dur);
  g.gain.setValueAtTime(0.0001, ctx.currentTime + t0);
  g.gain.exponentialRampToValueAtTime(vol, ctx.currentTime + t0 + 0.01);
  g.gain.exponentialRampToValueAtTime(0.0001, ctx.currentTime + t0 + dur);
  o.connect(g).connect(ctx.destination);
  o.start(ctx.currentTime + t0);
  o.stop(ctx.currentTime + t0 + dur + 0.05);
}
function rumore(t0, dur, vol = 0.3, filtro = 1200) {
  if (!ctx) return;
  const n = Math.floor(ctx.sampleRate * dur), b = ctx.createBuffer(1, n, ctx.sampleRate), d = b.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 3);
  const s = ctx.createBufferSource(), f = ctx.createBiquadFilter(), g = ctx.createGain();
  s.buffer = b; f.type = 'lowpass'; f.frequency.value = filtro; g.gain.value = vol;
  s.connect(f).connect(g).connect(ctx.destination);
  s.start(ctx.currentTime + t0);
}
// colpo di tamburo
function tamburo(t0, vol = 0.35) { nota(120, t0, 0.25, 'sine', vol, 45); rumore(t0, 0.12, vol * 0.4, 600); }
function fischio(t0, vol = 0.08) { for (let i = 0; i < 6; i++) nota(2300 + (i % 2) * 160, t0 + i * 0.05, 0.06, 'square', vol); }
const SUONI = {
  click() { nota(700, 0, 0.05, 'triangle', 0.08); },
  passo() { rumore(0, 0.06, 0.18, 700); rumore(0.17, 0.06, 0.15, 600); },
  segreto() { rumore(0, 0.5, 0.06, 900); nota(220, 0.05, 0.4, 'sine', 0.05, 160); },
  entra() { nota(660, 0, 0.12, 'triangle', 0.11); nota(990, 0.1, 0.18, 'triangle', 0.09); },
  carta() { rumore(0, 0.09, 0.2, 4200); },
  indaga() { nota(520, 0, 0.1, 'sine', 0.08); nota(440, 0.12, 0.16, 'sine', 0.07); },
  traccia() { nota(660, 0, 0.12, 'triangle', 0.12); nota(880, 0.13, 0.22, 'triangle', 0.12); },
  trovato() { fischio(0); fischio(0.42); tamburo(0.1, 0.3); },
  dado() { for (let i = 0; i < 6; i++) rumore(i * 0.09 + Math.random() * 0.03, 0.05, 0.22, 2400); },
  colpo() { rumore(0, 0.22, 0.5, 1500); tamburo(0, 0.4); },
  furto() { for (let i = 0; i < 10; i++) nota(i % 2 ? 1480 : 1180, i * 0.1, 0.1, 'square', 0.05); },
  esplosione() { rumore(0, 1.3, 0.8, 500); nota(70, 0, 1.1, 'sine', 0.5, 28); },
  evento() { rumore(0, 0.16, 0.14, 5000); nota(392, 0.12, 0.2, 'triangle', 0.1); nota(523, 0.28, 0.3, 'triangle', 0.1); },
  manette() { nota(2100, 0, 0.05, 'square', 0.09); nota(1500, 0.09, 0.08, 'square', 0.09); tamburo(0.16, 0.3); },
  turno() { tamburo(0, 0.22); nota(294, 0.05, 0.3, 'triangle', 0.1); nota(440, 0.2, 0.35, 'triangle', 0.1); },
  tocca() { nota(880, 0, 0.12, 'sine', 0.22); nota(1320, 0.13, 0.25, 'sine', 0.22); },
  vittoria() { tamburo(0); tamburo(0.2); [392, 523, 659, 784, 659, 784, 1047].forEach((f, i) => nota(f, 0.4 + i * 0.16, 0.32, 'triangle', 0.1)); },
};
export function suona(n) { try { sbloccaAudio(); SUONI[n]?.(); } catch (e) { /* ok */ } }
