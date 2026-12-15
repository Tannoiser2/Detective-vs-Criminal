// Segreti fra il tavolo e i telefoni: ogni telefono ha una coppia di chiavi, il tavolo anche.
// La stanza su Firebase può leggerla chiunque abbia il codice: per questo le posizioni dei Criminali, le carte e le
// mosse viaggiano cifrate (ECDH P-256 + AES-GCM) e le apre solo il telefono a cui sono destinate.
const C = globalThis.crypto?.subtle;
const b64 = (b) => { let s = ''; const u = new Uint8Array(b); for (let i = 0; i < u.length; i++) s += String.fromCharCode(u[i]); return btoa(s); };
const deb = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

export async function miaChiave(nome) {
  if (!C) throw new Error('Serve una connessione sicura (https) per giocare con le mosse segrete.');
  try {
    const j = JSON.parse(localStorage.getItem(nome) || 'null');
    if (j) return { priv: await C.importKey('jwk', j.priv, { name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveKey']), pub: j.pub };
  } catch (e) { /* se ne fa una nuova */ }
  const k = await C.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveKey']);
  const pub = b64(await C.exportKey('raw', k.publicKey));
  try { localStorage.setItem(nome, JSON.stringify({ priv: await C.exportKey('jwk', k.privateKey), pub })); } catch (e) { /* ok */ }
  return { priv: k.privateKey, pub };
}
const pronte = new Map();
async function comune(mia, altra) {
  const id = mia.pub + altra;
  if (!pronte.has(id)) {
    pronte.set(id, (async () => {
      const p = await C.importKey('raw', deb(altra), { name: 'ECDH', namedCurve: 'P-256' }, false, []);
      return C.deriveKey({ name: 'ECDH', public: p }, mia.priv, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
    })());
  }
  return pronte.get(id);
}
export async function cifra(mia, altra, testo) {
  const k = await comune(mia, altra);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const c = new Uint8Array(await C.encrypt({ name: 'AES-GCM', iv }, k, new TextEncoder().encode(testo)));
  const t = new Uint8Array(12 + c.length);
  t.set(iv); t.set(c, 12);
  return b64(t);
}
export async function apri(mia, altra, dati) {
  const k = await comune(mia, altra);
  const t = deb(dati);
  return new TextDecoder().decode(await C.decrypt({ name: 'AES-GCM', iv: t.slice(0, 12) }, k, t.slice(12)));
}
