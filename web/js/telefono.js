// Lo schermo segreto di Detectives vs Criminals. Si entra con il QR code o con il codice di 4 lettere; da qui si vedono
// la mappa, le proprie carte, il taccuino, e si fanno tutte le mosse. Si gioca allo stesso modo anche da lontano.
import { creaRete, RADICE } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';
import { miaChiave, cifra, apri } from './cifra.js';
import { CITTA, AREE, RISORSE, PERS, TESORI, SPECIALI, EVENTI, DPERS, RELIQUIE, CASTELLO } from './dati.js';
import { REGOLE } from './testi.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const MAX = 6;
CITTA.castello = CASTELLO;
const MW = 1930, MH = 1472;
const COL = { V: 'verde', G: 'giallo', P: 'viola' };
const NOMEC = { V: 'Carrozza', G: 'Agente', P: 'Supporto' };
const AZIONI = { terrore: 'Terrorizzare', colpo: 'Il Colpo', piano: 'Piano', servo: 'Creare un Servo', tana: 'Creare una Tana', trova: 'Trovare', trasfusione: 'Trasfusione', indizio: 'Indizio', spostaind: 'Spostare l\'Indizio', blocco: 'Posto di Blocco', cura: 'Curare', promuovi: 'Esperto', chiama: 'Chiamare rinforzi', cambia: 'Cambia personaggio', muovi: 'Muovere', indaga: 'Indagare', combatti: 'Combattere', pianifica: 'Pianificare', pesca: 'Pescare', spesca: 'Azione Speciale', pers: 'Personaggio', ruba: 'Rubare', bomba: 'Bomba', fine: 'Fine del Turno' };

let rete = null, chiave = null, codice = (q.get('s') || '').toUpperCase(), nome = carica('dvc_nome'), posto = -1;
let pub = null, seg = null, kTavolo = '', grezzo = null;
let scheda = 'gioca', sel = '', unita = '', zoom = 1, errore = '', avviso = '', stacca = [], occupato = false, inviato = -1, resta = false;
let carta = '', pagina = 0, scorri = { x: 0, y: 0 }, toccava = false;

function carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
function salva(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ok */ } }
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const nc = (c) => CITTA[c]?.n || '';
const vamp = () => pub?.var === 'dracula';
const EXTRA = { agente: ['Gli Agenti', '', '', 'Il Turno degli Agenti', 'Li guidi tu, con i rinforzi della Pianificazione'], scagnozzo: ['Gli Scagnozzi', '', '', 'Il Turno degli Scagnozzi', 'Li guidi tu, con i rinforzi della Pianificazione'] };
const scheda_p = (id) => EXTRA[id] || (vamp() ? DPERS[id] : PERS[id]) || ['', '', '', '', ''];
const lato = (sq) => (vamp() ? (sq === 'C' ? 'Dracula' : 'Cacciatore') : sq === 'C' ? 'Criminale' : 'Detective');
const nasc = (x) => 'Nascost' + (['sofia', 'naira', 'eva', 'irene'].includes(x.id) ? 'a' : 'o');
const PLUR = { V: 'Carrozze', G: 'Agenti', P: 'Supporti' };

// ---------------------------------------------------------------- ingresso
function disegnaIngresso() {
  app.innerHTML = `<div class="ingresso"><img class="cop" src="img/copertina.webp" alt="Detectives vs Criminals">
  <div class="foglio">
    <input id="nome" class="campo" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <input id="codice" class="campo codice" maxlength="4" placeholder="CODICE" value="${esc(codice)}" autocomplete="off" autocapitalize="characters">
    <button id="entra" class="bottone verde largo">Entra nel gioco</button>
    <div class="errore">${esc(errore)}</div>
    <div class="piccolo">Il codice di 4 lettere è sul tavolo (la TV), sotto il QR code.</div>
  </div></div>`;
  document.getElementById('nome').oninput = (e) => { nome = e.target.value; };
  document.getElementById('codice').oninput = (e) => { codice = e.target.value.toUpperCase(); };
  document.getElementById('entra').onclick = entra;
}

async function entra() {
  if (occupato) return;
  sbloccaAudio();
  nome = (nome || '').trim().slice(0, 14);
  codice = (codice || '').trim().toUpperCase();
  if (!nome) { errore = 'Scrivi il tuo nome.'; return disegnaIngresso(); }
  if (codice.length !== 4) { errore = 'Scrivi il codice di 4 lettere che vedi sul tavolo.'; return disegnaIngresso(); }
  occupato = true; errore = '';
  salva('dvc_nome', nome);
  try {
    if (!chiave) chiave = await miaChiave(q.get('rete') === 'locale' ? 'dvc_chiave_' + nome : 'dvc_chiave_tel');
    if (!rete) { const r = creaRete(); await r.init(); rete = r; }
    if (!(await rete.get(`${RADICE}/${codice}/host`))) throw new Error('Stanza non trovata: controlla il codice.');
    const seats = (await rete.get(`${RADICE}/${codice}/seats`)) || {};
    let mio = -1;
    for (const [k, v] of Object.entries(seats)) if (v && v.uid === rete.uid) mio = Number(k);
    const dati = { uid: rete.uid, name: nome, pk: chiave.pub };
    if (mio >= 0) await rete.set(`${RADICE}/${codice}/seats/${mio}`, dati);
    else {
      for (let i = 0; i < MAX && mio < 0; i++) {
        if (seats[i]) continue;
        try { await rete.set(`${RADICE}/${codice}/seats/${i}`, dati); mio = i; } catch (e) { /* posto appena preso */ }
      }
      if (mio < 0) throw new Error('Il tavolo è pieno: non ci sono altri posti per i telefoni.');
    }
    posto = mio;
    try { const u = new URL(location.href); u.searchParams.set('s', codice); history.replaceState(null, '', u); } catch (e) { /* ok */ }
    ascolta();
    acceso();
  } catch (e) {
    errore = String(e?.message || e); occupato = false; disegnaIngresso(); return;
  }
  occupato = false;
  disegna();
}

function ascolta() {
  for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
  stacca = [];
  let visto = false;
  stacca.push(rete.on(`${RADICE}/${codice}/seats`, (v) => {
    if (v?.[posto]?.uid === rete.uid) visto = true;
    else if (visto) esci(v ? 'Sei stato tolto dal tavolo.' : 'La stanza è stata chiusa.');
  }));
  stacca.push(rete.on(`${RADICE}/${codice}/game`, async (v) => {
    grezzo = v;
    if (!v?.pub) return;
    const p = JSON.parse(v.pub);
    let s = null;
    const mio = v.seg?.['p' + posto];
    if (mio) { try { s = JSON.parse(await apri(chiave, v.k, mio)); } catch (e) { s = null; } }
    if (grezzo !== v) return;   // nel frattempo è arrivato uno stato più nuovo
    const cambiato = pub?.n !== p.n || pub?.fase !== p.fase;
    pub = p; seg = s; kTavolo = v.k;
    if (cambiato) { sel = ''; avviso = ''; if (inviato !== p.n) inviato = -1; resta = false; }
    const tocca = !!seg?.opz?.length;
    if (tocca && !toccava) { suona('tocca'); try { navigator.vibrate?.(150); } catch (e) { /* ok */ } if (scheda !== 'regole') scheda = 'gioca'; }
    toccava = tocca;
    disegna();
  }));
}

function esci(msg) {
  for (const f of stacca) { try { f(); } catch (e) { /* ok */ } }
  stacca = []; posto = -1; pub = null; seg = null; errore = msg || '';
  disegnaIngresso();
}
async function lascia() {
  const c = codice, i = posto;
  esci('');
  try { await rete.remove(`${RADICE}/${c}/seats/${i}`); } catch (e) { /* ok */ }
}
async function acceso() { try { if ('wakeLock' in navigator) await navigator.wakeLock.request('screen'); } catch (e) { /* ok */ } }
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible' && posto >= 0) acceso(); });

async function manda(k, v) {
  try {
    const dati = JSON.stringify({ ...v, n: pub?.n });
    await rete.push(`${RADICE}/${codice}/acts`, { s: posto, k, v: await cifra(chiave, kTavolo, dati) });
  } catch (e) { inviato = -1; avviso = 'Non riesco a mandare la mossa: ' + e.message; disegna(); }
}
function gioca(i) {
  if (inviato >= 0) return;
  inviato = pub.n;
  suona('click');
  manda('mossa', { i, sco: resta && seg.opz[i][0] === 'muovi' });
  disegna();
}

// ---------------------------------------------------------------- mosse
const turno = () => seg?.opz?.some((o) => o[0] === 'fine');
const unitaPres = () => [...new Set((seg?.opz || []).filter((o) => o[4]).map((o) => o[4]))];
function mosse() {
  let l = (seg?.opz || []).map((o, i) => ({ g: o[0], t: o[1], c: o[2], k: o[3], b: o[4], i }));
  if (inviato >= 0) return [];
  if (!turno()) return sel.startsWith('c:') ? l.filter((o) => o.c === sel.slice(2)) : sel.startsWith('dk:') ? l.filter((o) => o.k === sel.slice(3)) : l;
  const u = unitaPres();
  if (u.length) { if (!u.includes(unita)) unita = u[0]; l = l.filter((o) => !o.b || o.b === unita || o.g.startsWith('k:')); }
  if (sel.startsWith('c:')) return l.filter((o) => o.c === sel.slice(2) && (o.g === 'muovi' || o.g.startsWith('k:')));
  return l.filter((o) => o.g === (sel || 'muovi'));
}

function mappa() {
  const vedi = mosse().filter((o) => o.c);
  // «c» può essere anche una strada, "a|b": il punto è a metà
  const xy = (c) => { const l = c.split('|').map((k) => CITTA[k]); return l.length > 1 ? { x: (l[0].x + l[1].x) / 2, y: (l[0].y + l[1].y) / 2 } : l[0]; };
  const p = (c, dx = 0, dy = 0) => `left:${((xy(c).x + dx) / MW * 100).toFixed(2)}%;top:${((xy(c).y + dy) / MH * 100).toFixed(2)}%`;
  let h = `<div class="mappa" id="mappa"><div class="dentro" style="width:${zoom * 100}%"><img src="img/mappa.webp" alt="Mappa">`;
  const att = new Set(vedi.map((o) => o.c));
  for (const c of att) if (CITTA[c]) h += `<button class="luce" data-c="${c}" style="${p(c)}" aria-label="${esc(nc(c))}"></button>`;
  Object.entries(pub.tok || {}).forEach(([i, l]) => l.forEach((c) => { h += `<img class="tok" src="img/p/${i % 2 ? 'q_giallo' : 'q_rosso'}.webp" style="${p(c, i % 2 ? 42 : -42, -12)}">`; }));
  (pub.avv || []).forEach((c) => { h += `<img class="tok" src="img/p/avviso.webp" style="${p(c, 42, -50)}">`; });
  (pub.tr || []).forEach((c) => { h += `<span class="passato" style="${p(c, 0, 50)}">PASSATO</span>`; });
  if (seg?.tes) seg.tes.forEach((c, j) => { h += `<span class="cerchio" style="${p(c)}"></span><img class="tes" src="img/p/${pub.tes[j].id}.webp" style="${p(c, -62, -56)}">`; });
  if (seg?.bomba) h += `<img class="tes" src="img/p/bomba.webp" style="${p(seg.bomba, -56, -50)}">`;
  for (const [k, c, dx, dy, l, t] of seg?.seg2 || pub.seg2 || []) {
    const st = `${p(c, dx, dy)};width:${(l / MW * 100).toFixed(2)}%`;
    if (k.startsWith('lente') || k.startsWith('maschera')) h += `<b class="luogo ${k.startsWith('lente') ? 'a' : 's'}" style="${st}">${k.slice(-1)}</b>`;
    else if (k === 'vuoto') h += `<b class="luogo s" style="${st}">no</b>`;
    else h += `<img class="segno" src="img/p/${k}.webp" style="${st}" alt="">`;
    if (t) h += `<span class="passato" style="${p(c, dx, dy + l * 0.5)}">${esc(t)}</span>`;
  }
  const conta = {};
  const ped = (c, img, cls, n) => { conta[c] = (conta[c] || 0) + 1; h += `<img class="ped ${cls}" src="img/p/ped_${img}.webp" style="${p(c, (conta[c] - 1) * 40, 12)}">${n ? `<b class="num ${cls}" style="${p(c, (conta[c] - 1) * 40 + 20, 4)}">${n}</b>` : ''}`; };
  if (pub.solo) pub.ag.forEach((c, i) => { if (!c) return; conta[c] = (conta[c] || 0) + 1; h += `<b class="luogo s" style="${p(c, (conta[c] - 1) * 40, -20)};width:3%">${i + 1}</b>`; });
  else pub.ag.forEach((c, i) => c && ped(c, pub.esp?.a[i] ? 'agente_e' : 'agente', 'a', i + 1));
  pub.sc.forEach((c, i) => c && ped(c, vamp() ? 'servo' : pub.esp?.s[i] ? 'scagnozzo_e' : 'scagnozzo', 's', vamp() ? 0 : i + 1));
  (pub.vamp?.br || []).forEach((c) => c && ped(c, 'brigante', 's', 0));
  pub.pers.forEach((x, i) => { const c = x.c || seg?.citta?.[i]; if (c && CITTA[c]) ped(c, x.id, x.nas ? 'ombra' : ''); });
  return h + `</div></div><div class="zoom"><button data-z="-1">-</button><button data-z="1">+</button></div>`;
}

const imgCarta = (k) => `img/c/${vamp() ? { V: 'dr_verde', G: 'dr_rosso', P: 'dr_viola' }[RISORSE[k]] : COL[RISORSE[k]]}.webp`;
function cartaRis(k, extra = '', dati = '') {
  return `<button class="carta ${extra}" ${dati} style="background-image:url(${imgCarta(k)})"><span>${esc(nc(k))}</span></button>`;
}

function comandi() {
  if (inviato >= 0) return '<div class="attesa">Mossa inviata...</div>';
  if (!seg?.opz?.length) {
    const d = (pub.dia || []).slice(-5).reverse();
    return `<div class="domanda">${esc(pub.tocca || '')}</div><div class="diario">${d.map((x) => `<p>${esc(x.t)}</p>`).join('')}</div>`;
  }
  let h = `<div class="domanda">${esc(seg.dom)}</div>`;
  const l = mosse();
  const bott = (o, cls = '') => `<button class="mossa ${cls}" data-i="${o.i}">${esc(o.t)}</button>`;
  if (!turno()) {
    const brevi = l.length <= 18 ? l : l.filter((o) => !o.c);
    if (l.length > 18) h += '<div class="aiuto">Tocca una Città illuminata sulla mappa.</div>';
    h += `<div class="elenco">${brevi.map((o) => bott(o)).join('')}</div>`;
    if (sel) h += '<button class="mossa grigia" data-sel="">Mostra tutte le scelte</button>';
    return h;
  }
  const u = unitaPres();
  if (u.length) h += `<div class="linguette">${u.map((b) => `<button class="${b === unita ? 'su' : ''}" data-u="${b}">${{ A: 'Agente', S: vamp() ? 'Servo' : 'Scagnozzo', B: 'Brigante' }[b[0]]} ${Number(b.slice(1)) + 1}</button>`).join('')}</div>`;
  if (sel) {
    h += `<div class="elenco">${l.map((o) => bott(o)).join('')}</div><button class="mossa grigia" data-sel="">Annulla</button>`;
    return h;
  }
  const tutte = seg.opz.map((o, i) => ({ g: o[0], t: o[1], b: o[4], i })).filter((o) => !o.b || o.b === unita);
  h += '<div class="azioni">';
  for (const g of Object.keys(AZIONI)) {
    const m = tutte.filter((o) => o.g === g);
    if (!m.length) continue;
    if (g === 'muovi') { h += '<span class="aiuto">Tocca la mappa per Muovere</span>'; continue; }
    const t = m.length === 1 ? m[0].t.replace(/^[^:]*: /, '').replace(/^./, (c) => c.toUpperCase()) : AZIONI[g];
    h += m.length === 1 ? `<button class="mossa ${g === 'fine' ? 'grigia' : ''}" data-i="${m[0].i}">${esc(g === 'spesca' ? 'Pesca 1 Azione Speciale' : t)}</button>` : `<button class="mossa" data-sel="${g}">${esc(t)}</button>`;
  }
  if (seg.fuga && tutte.some((o) => o.g === 'muovi')) h += `<button class="mossa ${resta ? 'oro' : 'grigia'}" id="resta">${resta ? 'Ti muovi restando In Fuga' : 'Ti muovi e ti nascondi'}</button>`;
  return h + '</div>';
}

function mani() {
  if (!seg) return '';
  const puo = new Set((seg.opz || []).filter((o) => o[0].startsWith('k:')).map((o) => o[0].slice(2)));
  const dec = !turno() ? new Set((seg.opz || []).filter((o) => o[3]).map((o) => o[3])) : new Set();
  const sq = pub.pers[seg.io[0]].sq;
  const prendi = new Set((seg.opz || []).filter((o) => o[0].startsWith('p:')).map((o) => o[0].slice(2)));
  let h = '<div class="mano">';
  for (const i of seg.io) for (const k of seg.mani[i] || []) h += cartaRis(k, (puo.has(k) || dec.has(k) ? 'puo ' : '') + (sel === 'k:' + k ? 'su' : ''), `data-k="${k}"`);
  for (const i of seg.io) for (let k = 0; k < (pub.pers[i].fer || 0); k++) h += '<span class="carta" style="background-image:url(img/c/ferita.webp)"></span>';
  (seg.spec || []).forEach((k) => { h += `<button class="carta spec" data-sp="${k}" style="background-image:url(img/c/${k}.webp)"></button>`; });
  h += '</div>';
  const com = Object.keys(seg.mani).filter((i) => !seg.io.includes(Number(i)));
  const pian = pub.pian[sq];
  h += '<div class="piccole">';
  h += `<div><i>Pianificazione</i>${pian.map((k) => cartaRis(k, 'mini ' + (prendi.has(k) || dec.has(k) ? 'puo' : ''), `data-p="${k}"`)).join('') || '<em>vuota</em>'}</div>`;
  for (const i of com) h += `<div><i>${esc(scheda_p(pub.pers[i].id)[0].replace(/^(Dr\.|Van|Sir) /, '').split(' ')[0])}</i>${seg.mani[i].map((k) => cartaRis(k, 'mini ' + (dec.has(k) ? 'puo' : ''), `data-k="${k}"`)).join('') || '<em>nessuna</em>'}</div>`;
  return h + '</div>';
}

function testa() {
  // in due si guidano entrambi i personaggi: in testa c'è quello che sta giocando
  const att = pub.due && pub.att?.[0] === 'P' ? Number(pub.att.slice(1)) : -1;
  const me = seg ? (seg.io.includes(att) ? att : seg.io[0]) : pub.pers.findIndex((x) => x.s === posto);
  const x = pub.pers[me];
  if (!x) return '';
  const dove = x.sq === 'C' ? (x.nas ? `${nasc(x)}: ${nc(seg?.citta?.[me])}` : x.c ? `IN FUGA: ${nc(x.c)}` : '') : nc(x.c);
  if (vamp()) {
    const v = pub.vamp;
    return `<div class="testa ${x.sq}"><img src="img/p/${x.id}.webp" alt=""><div><b>${esc(scheda_p(x.id)[0])}</b><span>${esc(dove)}${x.morsi ? ` - Morsi ${x.morsi}` : ''}</span></div><div class="conti"><span>${v.mom === 'N' ? 'Notte' : 'Giorno'}, Eventi ${v.ev}</span><span>Oscurità ${v.osc}/12</span><span>Servi ${v.servi}/3, Tane ${v.tane}/3</span></div></div>`;
  }
  const obi = pub.seg2 && pub.righe?.[0]?.startsWith('Il Colpo') ? 'Il Colpo' : pub.var === 'sherlock' ? `Aree ${pub.tens.length}/3` : `Tesori ${pub.rub.length}/${pub.meta}`;
  return `<div class="testa ${x.sq}"><img src="img/p/${x.id}.webp" alt=""><div><b>${esc(scheda_p(x.id)[0])}</b><span>${esc(dove)}</span></div>
  <div class="conti"><span>Pericolo ${pub.per % 4}/4</span><span>${pub.var === 'sherlock' ? 'Giri' : 'Manette'} ${Math.floor(pub.per / 4)}/${pub.meta}</span><span>${obi}</span></div></div>`;
}

function squadre() {
  let h = '<div class="scorre">';
  const rr = seg?.righe || pub.righe || [];
  if (rr.length) h += `<div class="foglio">${rr.map((t) => `<p>${esc(t)}</p>`).join('')}</div>`;
  pub.pers.forEach((x, i) => {
    if (EXTRA[x.id]) { h += `<div class="riga ${x.sq}"><img src="img/p/${x.id}.webp" alt=""><div><b>${EXTRA[x.id][0]}</b> <i>${x.tipo === 'ia' ? 'IA' : esc(x.nome)}</i></div></div>`; return; }
    const c = x.c || seg?.citta?.[i];
    h += `<div class="riga ${x.sq}"><img src="img/p/${x.id}.webp" alt=""><div><b>${esc(scheda_p(x.id)[0])}</b> <i>${x.tipo === 'ia' ? 'IA' : esc(x.nome)}</i><br>${x.nas ? nasc(x) : x.sq === 'C' && x.c ? 'In Fuga' : ''} ${esc(nc(c))} - ${x.n} cart${x.n === 1 ? 'a' : 'e'}${x.fer ? `, Ferite ${x.fer}` : ''}${x.morsi ? `, Morsi ${x.morsi}` : ''}${x.mom ? (x.mom === 'N' ? ', Notte' : ', Giorno') : ''}<br><small>${esc(scheda_p(x.id)[3])}: ${esc(scheda_p(x.id)[4])}</small></div></div>`;
  });
  if (seg?.tac) for (const [i, t] of Object.entries(seg.tac)) h += `<div class="foglio"><b>Taccuino di ${esc(scheda_p(pub.pers[i].id)[0])}</b><br>${t.map((c) => esc(nc(c))).join(', ')}</div>`;
  if (pub.tes?.length) h += `<div class="foglio"><b>Tesori in gioco</b>${pub.tes.map((t, j) => `<br>${esc(TESORI[t.id][0])}: ${Object.entries(TESORI[t.id][1]).map(([k, n]) => `${n} ${k === 'X' ? 'carte qualsiasi' : n > 1 ? PLUR[k] : NOMEC[k]}`).join(' e ')}, Lucchetti ${t.l}${seg?.tes ? `, <b>${esc(nc(seg.tes[j]))}</b>` : ''}`).join('')}</div>`;
  if (pub.var === 'sherlock') h += `<div class="foglio"><b>Bomba:</b> ${pub.bomba ? 'piazzata' : 'nessuna'}${seg?.bomba ? ' a ' + esc(nc(seg.bomba)) : ''}. Lucchetti ${pub.luc}.<br>Aree in Tensione: ${pub.tens.map((a) => esc(AREE[a])).join(', ') || 'nessuna'}.</div>`;
  if (pub.evento) h += `<div class="foglio"><b>Evento: ${esc(EVENTI[pub.evento][0])}</b><br>${esc(EVENTI[pub.evento][1])}</div>`;
  h += `<div class="foglio"><b>Diario</b>${(pub.dia || []).slice().reverse().map((x) => `<p>${esc(x.t)}</p>`).join('')}</div>`;
  return h + '<button class="bottone grigio largo" id="lascia">Lascia il tavolo</button></div>';
}

function regole() {
  const p = REGOLE[pagina];
  let h = `<div class="schede">${[['base', 'Base'], ['sherlock', 'Sherlock'], ['rf', 'Rain & Fog'], ['dracula', 'Dracula']].map(([k, t]) => `<button data-cap="${k}" class="${p.s === k ? 'su' : ''}">${t.replace('&', '&amp;')}</button>`).join('')}</div><div class="pagine"><button data-pg="-1" ${pagina ? '' : 'disabled'}>Indietro</button><b>${pagina + 1} di ${REGOLE.length}</b><button data-pg="1" ${pagina < REGOLE.length - 1 ? '' : 'disabled'}>Avanti</button></div><div class="scorre"><div class="foglio"><h2>${esc(p.t)}</h2>`;
  if (p.carte) h += `<p>${esc(p.x || '')}</p><div class="galleria">${p.carte.map((k) => `<img src="img/c/${k}.webp" data-sp="${k}" alt="">`).join('')}</div>`;
  else h += (Array.isArray(p.x) ? p.x : [p.x]).map((t) => `<div class="testo">${esc(t)}</div>`).join('');
  return h + '</div></div>';
}

function attesa() {
  let h = `<div class="ingresso"><img class="cop" src="img/copertina.webp" alt=""><div class="foglio"><b>${esc(nome)}</b>, sei al tavolo <b>${esc(codice)}</b>.<br>Scegli chi sarai, poi aspetta che la partita cominci sulla TV.</div>`;
  (pub?.ruoli || []).forEach((r, i) => {
    const mio = r.s === posto;
    h += `<button class="riga ${r.sq} ${mio ? 'mio' : ''}" data-r="${i}" ${r.tipo === 'ia' ? '' : 'disabled'}><img src="img/p/${r.id}.webp" alt=""><div><b>${esc(scheda_p(r.id)[0])}</b><br>${lato(r.sq)} - ${mio ? 'sei tu' : r.tipo === 'ia' ? 'libero, tocca per sceglierlo' : esc(r.nome)}</div></button>`;
  });
  return h + '<button class="bottone grigio largo" id="lascia">Lascia il tavolo</button></div>';
}

function disegna() {
  if (posto < 0) return disegnaIngresso();
  const m0 = document.getElementById('mappa');
  if (m0) scorri = { x: m0.scrollLeft, y: m0.scrollTop };
  if (!pub || pub.fase === 'attesa') { app.innerHTML = attesa(); collega(); return; }
  let h = testa() + `<div class="schede">${[['gioca', 'Gioca'], ['squadre', 'Squadre'], ['regole', 'Regole']].map(([k, t]) => `<button data-s="${k}" class="${scheda === k ? 'su' : ''}">${t}</button>`).join('')}</div>`;
  if (scheda === 'squadre') h += squadre();
  else if (scheda === 'regole') h += regole();
  else {
    h += mappa();
    if (pub.vince) h += `<div class="foglio fine"><h2>${vamp() ? (pub.vince === 'C' ? 'Dracula vince!' : 'Vincono i Cacciatori!') : pub.vince === 'C' ? 'Vincono i Criminali!' : pub.solo ? 'Vincono gli Agenti!' : 'Vincono i Detective!'}</h2>${esc(pub.perche)}</div>`;
    else if (!seg) h += '<div class="attesa">In questa partita guardi: i posti sono tutti presi.</div>';
    else h += `<div class="sotto ${turno() && inviato < 0 ? 'turno' : ''}">${avviso ? `<div class="errore">${esc(avviso)}</div>` : ''}${comandi()}</div>${mani()}`;
  }
  if (carta) {
    const io = (seg?.opz || []).findIndex((o) => o[0] === 'k:' + carta);
    h += `<div class="velo"><img src="img/c/${carta}.webp" alt=""><p>${esc(SPECIALI[carta]?.[1] || EVENTI[carta]?.[1] || '')}</p><div>${io >= 0 ? `<button class="bottone verde" data-i="${io}">Gioca la carta</button>` : ''}<button class="bottone grigio" id="chiudi">Chiudi</button></div></div>`;
  }
  app.innerHTML = h;
  const m = document.getElementById('mappa');
  if (m) { m.scrollLeft = scorri.x; m.scrollTop = scorri.y; pizzico(m); }
  collega();
}

// due dita sulla mappa: ingrandisce attorno al punto toccato; un dito la fa scorrere
function pizzico(m) {
  let d0 = 0, z0 = 1, c = null;
  const dist = (t) => Math.hypot(t[0].clientX - t[1].clientX, t[0].clientY - t[1].clientY);
  m.addEventListener('touchstart', (e) => {
    if (e.touches.length !== 2) return;
    const r = m.getBoundingClientRect();
    d0 = dist(e.touches); z0 = zoom;
    c = { x: (e.touches[0].clientX + e.touches[1].clientX) / 2 - r.left, y: (e.touches[0].clientY + e.touches[1].clientY) / 2 - r.top, sx: m.scrollLeft, sy: m.scrollTop };
  }, { passive: true });
  m.addEventListener('touchmove', (e) => {
    if (e.touches.length !== 2 || !d0) return;
    e.preventDefault();
    zoom = Math.min(4, Math.max(1, z0 * dist(e.touches) / d0));
    m.firstElementChild.style.width = zoom * 100 + '%';
    const f = zoom / z0;
    m.scrollLeft = (c.sx + c.x) * f - c.x; m.scrollTop = (c.sy + c.y) * f - c.y;
  }, { passive: false });
  m.addEventListener('touchend', (e) => { if (e.touches.length < 2) d0 = 0; }, { passive: true });
}

function collega() {
  const su = (s, f) => app.querySelectorAll(s).forEach((e) => { e.onclick = () => f(e.dataset, e); });
  su('[data-s]', (d) => { scheda = d.s; disegna(); });
  su('[data-r]', (d) => { suona('click'); manda('ruolo', { i: Number(d.r) }); });
  su('[data-i]', (d) => { carta = ''; gioca(Number(d.i)); });
  su('[data-sel]', (d) => { sel = d.sel; disegna(); });
  su('[data-u]', (d) => { unita = d.u; sel = ''; disegna(); });
  su('[data-c]', (d) => {
    const l = mosse().filter((o) => o.c === d.c);
    if (l.length === 1) gioca(l[0].i); else if (l.length) { sel = 'c:' + d.c; disegna(); }
  });
  su('[data-k]', (d) => {
    if (!seg?.opz?.length || inviato >= 0) return;
    if (!turno()) {
      const l = seg.opz.map((o, i) => ({ k: o[3], i })).filter((o) => o.k === d.k);
      if (l.length === 1) gioca(l[0].i); else if (l.length) { sel = 'dk:' + d.k; disegna(); }
      return;
    }
    if (seg.opz.some((o) => o[0] === 'k:' + d.k)) { sel = sel === 'k:' + d.k ? '' : 'k:' + d.k; suona('carta'); disegna(); }
  });
  su('[data-p]', (d) => {
    const i = (seg?.opz || []).findIndex((o) => o[0] === 'p:' + d.p);
    if (i >= 0) return gioca(i);
    const l = (seg?.opz || []).map((o, j) => ({ k: o[3], j })).filter((o) => !turno() && o.k === d.p);
    if (l.length === 1) gioca(l[0].j); else if (l.length) { sel = 'dk:' + d.p; disegna(); }
  });
  su('[data-sp]', (d) => { carta = d.sp; disegna(); });
  su('[data-pg]', (d) => { pagina += Number(d.pg); disegna(); });
  su('[data-cap]', (d) => { pagina = REGOLE.findIndex((x) => x.s === d.cap); disegna(); });
  su('[data-z]', (d) => {
    const m = document.getElementById('mappa'), z0 = zoom;
    zoom = Math.min(4, Math.max(1, zoom + Number(d.z) * 0.75));
    m.firstElementChild.style.width = zoom * 100 + '%';
    const f = zoom / z0, w = m.clientWidth / 2, a = m.clientHeight / 2;
    m.scrollLeft = (m.scrollLeft + w) * f - w; m.scrollTop = (m.scrollTop + a) * f - a;
  });
  const b = (id, f) => { const e = document.getElementById(id); if (e) e.onclick = f; };
  b('lascia', lascia);
  b('resta', () => { resta = !resta; disegna(); });
  b('chiudi', () => { carta = ''; disegna(); });
}

disegnaIngresso();
if (codice.length === 4 && nome) entra();
