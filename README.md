# Detectives vs Criminals

Versione digitale di *Detectives vs Criminals* (Luca Maragno, Dam Things) con l'espansione *Sherlock Holmes: Alta
Tensione*, fatta con Godot 4.7 per la ludoteca privata. **Contiene le scansioni di un gioco in commercio: il repository
deve restare privato.**

- **Il tavolo** (TV, iPad o computer): mappa d'Europa con zoom e spostamento (mouse, rotella, un dito, due dita), squadre,
  Pericolo e manette, Tesori o Bombe, Pianificazioni, carte in mano, diario. Alla fine il replay continuo di tutta la
  partita, con le mosse segrete.
- **I telefoni**: QR code o codice di 4 lettere. Ognuno vede mappa, carte e taccuino della sua squadra e fa da lì le mosse.
  Si gioca allo stesso modo anche da lontano.
- **Sullo stesso schermo**: se ci sono Criminali e Detective insieme, un sipario nasconde i segreti finché non tocca a te.
- **L'IA** gioca i posti vuoti, in entrambe le squadre, a tre livelli.

Si apre da `https://detective-vs-criminal.ludoteca-digitale.com/`.

## Le regole

Gioco base (3 o 5 Tesori) e Sherlock Holmes, con tutti i 12 personaggi scansionati, 28 Azioni Speciali e 51 Eventi.
Il regolamento completo è nel gioco (19 pagine, compresi i chiarimenti sui punti che il libretto lascia aperti), insieme a
due tutorial guidati: uno da Detective e uno da Criminale.

Non ci sono: la variante per due giocatori con le Azioni in comune, Rain & Fog e Dracula.

## Come ragiona l'IA

- **Nessun trucco.** Per ogni Criminale nascosto il motore tiene la probabilità di tutte le coppie «Città di prima, Città di
  adesso» compatibili con ciò che i Detective hanno visto: Avvistamenti, indagini, tracce, risposte alle carte
  (`Motore.cred`). L'IA dei Detective usa solo quella; i segnalini ? sulla mappa ne sono il disegno.
- **Detective**: prima gli Agenti, che restringono il campo; si indaga dove la probabilità è più alta; ci si sparge sugli
  incroci; si attacca chi è In Fuga per svuotargli la mano; le Speciali si usano quando l'incertezza è grande.
- **Criminali**: si dividono i Tesori, raccolgono i colori che servono, scelgono la mossa guardando che cosa saprebbe la
  polizia dopo, rubano a inizio Turno per sparire subito dopo.
- In 200 partite automatiche per modalità, a livello Normale: gioco base 100 a 100; Sherlock Holmes 93 a Moriarty e 107 ai
  Detective.

## Online e segreti

Firebase della ludoteca, radice `detectivevscriminal`, regola comune. La stanza può leggerla chiunque abbia il codice, per
questo le cose segrete (posizioni, carte, Città dei Tesori, mosse) viaggiano cifrate fra il tavolo e ogni telefono
(`web/js/cifra.js`, ECDH + AES-GCM). La partita in corso si salva in `salvataggi/<uid>`: dal menu, *Riprendi la partita*.

## Sviluppo

- `scripts/motore.gd` regole, `scripts/ia.gd` IA, `scripts/descr.gd` testi delle mosse, `scripts/testi.gd` regolamento e
  tutorial, `scripts/main.gd` tavolo, `scripts/rete.gd` ponte con la pagina web; `web/` pagina dei telefoni.
- Dati e immagini: `tools/dati.py` (città, strade, carte), `tools/mappa_it.py` (nomi italiani sulla mappa),
  `tools/ritagli.py` (ritagli di scansioni e modulo TTS), `tools/testi_web.gd` (regolamento per i telefoni).
- Prove: `tests/regole.gd` (mappa e 300 partite a caso), `tests/speciali.gd` (ogni Azione Speciale), `tests/sim.gd` (partite
  fra IA), `tests/tutorial.gd`, `tests/tocco.gd` (trascinamento e pizzico), `tests/foto.gd` (schermate), `tests/browser.py`
  (tavolo e due telefoni nel browser), `tools/controlla_glifi.py`.
- Pubblicazione solo a richiesta: Actions, *Pubblica*, *Run workflow*, oppure un commit con `[pubblica]` nel messaggio. La
  ludoteca prende da qui il pacchetto ogni due ore.
