class_name Motore
extends RefCounted
## Le regole di Detectives vs Criminals (gioco base) e delle espansioni Sherlock Holmes: Alta Tensione e Rain & Fog.
## Lo stato della partita è in «s» (solo dati semplici: si salva in JSON). Il gioco va avanti così:
##   chi_tocca()  -> {sq, p}: squadra e personaggio (o -1 = tutta la squadra) che deve scegliere
##   opzioni()    -> tutte le mosse permesse in questo momento (azioni del Turno o decisione in sospeso)
##   esegui(o)    -> esegue una di quelle mosse
## Pedine: "P0".."P3" personaggi (prima i Criminali), "A0".. Agenti, "S0".. Scagnozzi.
## «cred»: per ogni Criminale le coppie (penultima, ultima Città) compatibili con tutto quello che i Detective
## hanno visto e saputo; serve per i segnalini ? e per l'IA dei Detective, che così non bara mai.

var s: Dictionary = {}
var eventi: Array = []             # cose successe, per le animazioni e i suoni
var rng := RandomNumberGenerator.new()

static var VIC := {}               # città -> {vicina: tipo di strada}
static var DIST := {}              # città -> {città: distanza}
static var AREA_CITTA := {}        # area -> [città]
static var AREE_COLL := {}         # area -> [aree collegate]
static var NOMI: Array = []
static var CITTA: Dictionary = {}  # le Città di Dati.CITTA, più il Castello di Dracula quando serve
static var castello := false

const NOME_RIS := {"V": "Carrozza", "G": "Agente", "P": "Supporto"}

func _init() -> void:
	rng.randomize()
	if VIC.is_empty():
		_prepara_mappa()

static func _prepara_mappa(con_castello := false) -> void:
	castello = con_castello
	VIC = {}
	DIST = {}
	AREA_CITTA = {}
	AREE_COLL = {}
	CITTA = Dati.CITTA.duplicate(true)
	if castello:
		CITTA["castello"] = Dati.CASTELLO.duplicate()
	NOMI = CITTA.keys()
	for c in NOMI:
		VIC[c] = {}
		var a: String = CITTA[c].a
		if not AREA_CITTA.has(a):
			AREA_CITTA[a] = []
			AREE_COLL[a] = []
		AREA_CITTA[a].append(c)
	for st in Dati.STRADE + ([["castello", "bucarest", "b"], ["castello", "budapest", "b"], ["castello", "odessa", "b"]] if castello else []):
		VIC[st[0]][st[1]] = st[2]
		VIC[st[1]][st[0]] = st[2]
		var a1: String = CITTA[st[0]].a
		var a2: String = CITTA[st[1]].a
		if a1 != a2 and a1 != "" and a2 != "":
			if not a2 in AREE_COLL[a1]:
				AREE_COLL[a1].append(a2)
			if not a1 in AREE_COLL[a2]:
				AREE_COLL[a2].append(a1)
	for c in NOMI:
		var d := {c: 0}
		var coda := [c]
		while not coda.is_empty():
			var x = coda.pop_front()
			for v in VIC[x]:
				if not d.has(v):
					d[v] = d[x] + 1
					coda.append(v)
		DIST[c] = d

static func nome_citta(c: String) -> String:
	return CITTA[c].n if CITTA.has(c) else ""

static func area(c: String) -> String:
	return CITTA[c].a

static func dist(a: String, b: String) -> int:
	return DIST[a][b]

# ------------------------------------------------------------------ inizio
## cfg: {var: "base"|"sherlock", tesori: 3|5, due: bool, crim: [id, id], det: [id, id], seme}
## rf = moduli di Rain & Fog: {esp, sei, fer, ind: bool, colpo: ""|"corona"|"lingotti"|"bracciale", solo: numero di Agenti (0 = no)}
## due = variante per due giocatori: 4 Azioni in comune fra i due personaggi della squadra e una sola mano di carte
func nuova(cfg: Dictionary) -> void:
	if castello:
		_prepara_mappa()
	if cfg.has("seme"):
		rng.seed = int(cfg.seme)
	var sh: bool = cfg.get("var", "base") == "sherlock"
	s = {
		"var": "sherlock" if sh else "base", "meta": 5 if int(cfg.get("tesori", 3)) == 5 and not sh else 3,
		"round": 0, "fase": "prep", "attivo": "", "fatti": [], "vince": "", "perche": "",
		"pers": [], "ag": [], "sc": [], "pian": {"C": [], "D": []},
		"mazzo": [], "scarti": [], "spec": {"C": {"m": [], "h": [], "s": []}, "D": {"m": [], "h": [], "s": []}},
		"ev": [], "evs": [], "evento": "", "avv": [], "per": 0,
		"tes": [], "rubati": [], "tdisp": [], "cdisp": [], "dec": [], "cred": {},
		"neve": false, "pioggia": "", "titanic": false, "diff": false, "sab": "",
		"due": bool(cfg.get("due", false)) and not sh, "camb": false,
		"tens": [], "bomba": "", "bcred": {}, "luc": 3, "esplose": [], "diario": [], "n": 0, "tracce": [],
	}
	var rf: Dictionary = cfg.get("rf", {})
	if sh:
		# Fan Made: con Sherlock Holmes si possono usare solo Esperti e Ferite
		rf = {"esp": rf.get("esp", false), "fer": rf.get("fer", false)}
	var ns := int(rf.get("solo", 0))
	s["rf"] = {"esp": bool(rf.get("esp", false)) or bool(rf.get("sei", false)), "sei": bool(rf.get("sei", false)), "fer": bool(rf.get("fer", false)),
		"ind": bool(rf.get("ind", false)), "colpo": str(rf.get("colpo", "")), "solo": ns}
	if ns > 0:
		# in solitario non ci sono Detective: gli altri moduli non si usano
		s.rf = {"esp": false, "sei": false, "fer": false, "ind": false, "colpo": "", "solo": ns}
		s.due = false
	s["blocchi"] = []                                       # strade con un Posto di Blocco: "a|b"
	s["ind"] = {"disp": _mescola(INDIZI.keys()) if s.rf.ind else [], "map": [], "presi": []}
	s["seg"] = {}                                           # solitario: segnalini ? di ogni Criminale
	s["colpo"] = {}
	var crim: Array = cfg.crim
	for id in crim:
		s.pers.append({"id": id, "sq": "C", "c": "", "nas": false, "tac": [], "mano": [], "us": [], "un": 0, "sdr": false})
	for id in (cfg.det if ns == 0 else []):
		s.pers.append({"id": id, "sq": "D", "c": "", "nas": false, "tac": [], "mano": [], "us": [], "un": 0, "sdr": false})
	for z in s.pers:
		z["fer"] = 0
	_unisci_mani()
	var regina: bool = s.rf.colpo == "corona"   # 1 Agente e 1 Scagnozzo restano sulla scheda del Colpo
	for i in (ns if ns > 0 else (2 if sh else (3 if regina else 4))):
		s.ag.append({"c": "", "us": [], "un": 0, "sdr": false})
	for i in (1 if regina else 2):
		s.sc.append({"c": "", "us": [], "un": 0, "sdr": false})
	s.mazzo = _mescola(Dati.RISORSE.keys())
	for k in Dati.SPECIALI:
		if not k[0] in "xv" and sh == k.begins_with("s"):
			var sq := "C"
			if k.begins_with("d") or (sh and int(k.substr(1)) <= 32):
				sq = "D"
			s.spec[sq].m.append(k)
	s.spec.C.m = _mescola(s.spec.C.m)
	s.spec.D.m = _mescola(s.spec.D.m)
	for k in Dati.EVENTI:
		if not k[0] in "xv" and sh == k.begins_with("s"):
			s.ev.append(k)
	s.ev = _mescola(s.ev)
	s.cdisp = _mescola(NOMI.duplicate())
	s.tdisp = Dati.TESORI.keys()
	var aree := _mescola(Dati.AREE.keys())
	var det := di_squadra("D")
	if s.rf.colpo != "":
		_prepara_colpo(s.rf.colpo)
	if ns > 0:
		for i in ns:
			_dec({"k": "posiziona", "sq": "C", "b": "A%d" % i, "a": aree.pop_back()})
		_dec({"k": "chiparte", "sq": "C", "a": aree.pop_back() if not aree.is_empty() else _mescola(Dati.AREE.keys())[0]})
	elif sh:
		_dec({"k": "posiziona", "sq": "D", "b": "A0", "a": aree.pop_back()})
	else:
		_dec({"k": "posiziona", "sq": "D", "b": "A0", "a": aree.pop_back()})
		_dec({"k": "posiziona", "sq": "D", "b": "A1", "a": aree.pop_back()})
	for p in det:
		_dec({"k": "posiziona", "sq": "D", "b": "P%d" % p, "a": aree.pop_back()})
	if ns == 0:
		_dec({"k": "posiziona", "sq": "C", "b": "S0", "a": aree.pop_back()})
	if ns > 0:
		pass
	elif sh:
		_dec({"k": "posiziona", "sq": "C", "b": "P0", "a": aree.pop_back()})
	else:
		_dec({"k": "chiparte", "sq": "C", "a": aree.pop_back()})
	_dec({"k": "inizio", "sq": "C"})
	_scrivi("La partita comincia: le squadre scelgono le posizioni di partenza.")
	_avanza()

func _mescola(a: Array) -> Array:
	var r := a.duplicate()
	for i in range(r.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = r[i]
		r[i] = r[j]
		r[j] = t
	return r

## il motore giusto per una partita salvata
static func per(d: Dictionary) -> Motore:
	var m: Motore = load("res://scripts/vampiro.gd").new() if d.get("var", "") == "dracula" else Motore.new()
	m.carica(d)
	return m

func vampiro() -> bool:
	return s.get("var", "") == "dracula"

func carica(d: Dictionary) -> void:
	if castello != bool(d.get("cast", false)):
		_prepara_mappa(bool(d.get("cast", false)))
	s = _interi(d)
	# partite salvate prima di Rain & Fog
	if not s.has("rf"):
		s.merge({"rf": {"esp": false, "sei": false, "fer": false, "ind": false, "colpo": "", "solo": 0}, "blocchi": [],
			"ind": {"disp": [], "map": [], "presi": []}, "seg": {}, "colpo": {}})
	_unisci_mani()

## JSON trasforma gli interi in decimali: si torna agli interi
static func _interi(v):
	if v is float and v == floor(v) and absf(v) < 1e9:
		return int(v)
	if v is Dictionary:
		for k in v:
			v[k] = _interi(v[k])
	elif v is Array:
		for i in v.size():
			v[i] = _interi(v[i])
	return v

func copia() -> Motore:
	var m := Motore.new()
	m.s = s.duplicate(true)
	m._unisci_mani()
	return m

# ------------------------------------------------------------------ variante per due giocatori
func in_due() -> bool:
	return s.get("due", false)

## nella variante per due i personaggi di una squadra hanno la stessa mano: è proprio lo stesso elenco,
## da ricollegare dopo ogni copia o caricamento
func _unisci_mani() -> void:
	if not in_due():
		return
	for sq in ["C", "D"]:
		var l := di_squadra(sq)
		for p in l.slice(1):
			s.pers[p].mano = s.pers[l[0]].mano

## un personaggio per ogni mano di carte della squadra
func mani(sq: String) -> Array:
	return di_squadra(sq).slice(0, 1) if in_due() else di_squadra(sq)

## Azioni già spese nel Turno: in due si contano insieme quelle dei due personaggi
func fatte(b: String) -> int:
	if b[0] != "P" or not in_due():
		return pezzo(b).un
	var n := 0
	for p in di_squadra(squadra(b)):
		n += s.pers[p].un
	return n

## chi compie un'azione sulle carte: il personaggio, oppure tutta la squadra se la mano è una sola
func _con_mano(p: int, uno: String, tanti: String) -> String:
	if in_due():
		return ("I Criminali " if s.pers[p].sq == "C" else "I Detective ") + tanti
	return nomep(p) + " " + uno

# ------------------------------------------------------------------ Rain & Fog
const INDIZI := {"i0": {"V": 1, "G": 1, "P": 0}, "i1": {"V": 1, "G": 0, "P": 1}, "i2": {"V": 0, "G": 1, "P": 1}}
const TOUR := ["londra", "parigi", "madrid", "roma", "berlino", "vienna", "istanbul", "mosca", "copenaghen"]
const ORIENT := ["istanbul", "sofia", "belgrado", "venezia", "milano", "parigi"]   # il Treno si ferma anche a metà strada
const CASTELLI := ["edimburgo", "berlino", "bucarest"]
const COLPI := {
	"corona": {"n": "La corona della Regina", "q": [{"V": 0, "G": 1, "P": 1}, {"V": 1, "G": 0, "P": 1}]},
	"lingotti": {"n": "I lingotti dell'Orient Express", "q": [{"V": 1, "G": 1, "P": 0}, {"V": 0, "G": 0, "P": 2}]},
	"bracciale": {"n": "Il braccialetto di Cleopatra", "q": [{"V": 0, "G": 2, "P": 0}, {"V": 1, "G": 0, "P": 1}]},
}

func rf(k: String):
	return s.rf[k]

func solo() -> bool:
	return s.rf.solo > 0

## chi tiene le carte Ferita: in due la mano è una sola
func _capo_mano(p: int) -> int:
	return di_squadra(s.pers[p].sq)[0] if in_due() else p

func ferite(p: int) -> int:
	return s.pers[_capo_mano(p)].get("fer", 0)

## mano piena: 5 carte, contando anche le Ferite
func pieno(p: int) -> bool:
	return s.pers[p].mano.size() + ferite(p) >= 5

func esperto(b: String) -> bool:
	return b[0] != "P" and pezzo(b).get("esp", false)

## uno Scagnozzo Esperto impedisce di indagare nella sua Città
func indagabile(c: String) -> bool:
	return not s.sc.any(func(z): return z.c == c and z.get("esp", false))

static func strada(a: String, b: String) -> String:
	return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]

static func nome_luogo(x: String) -> String:
	if "|" in x:
		return "il Posto di Blocco fra %s e %s" % [nome_citta(x.get_slice("|", 0)), nome_citta(x.get_slice("|", 1))]
	return nome_citta(x)

func _prepara_colpo(id: String) -> void:
	var l := _mescola(NOMI.duplicate()).slice(0, 4)
	var cast := _mescola(CASTELLI.duplicate())
	s.colpo = {"id": id, "piani": [l[0], l[1]], "info": [l[2], l[3]], "pf": 0, "nf": 0, "luc": [3, 3], "gua": 0,
		"pos": -1, "vero": cast[0], "visti": [], "gcast": {}}
	_scrivi("Il Colpo: %s. I Detective cercano informazioni a %s e poi a %s." % [_min(COLPI[id].n), nome_citta(l[2]), nome_citta(l[3])])

func _vicini_a(citta: Array, sq: String) -> int:
	var n := 0
	for b in pedine(sq):
		if citta.any(func(c): return dist(pezzo(b).c, c) <= 1):
			n += 1
	return n

## quante carte servono per il prossimo Piano (C) o per la prossima Informazione (D)
func costo_piano(sq: String) -> Dictionary:
	var f: int = s.colpo.pf if sq == "C" else s.colpo.nf
	var q: Dictionary = COLPI[s.colpo.id].q[f].duplicate()
	q["x"] = int(s.colpo.luc[f]) + (_vicini_a([s.colpo.piani[f]], "D") if sq == "C" else 0)
	return q

## le Città da cui si può tentare il colpo finale
func luoghi_colpo() -> Array:
	if s.colpo.is_empty() or s.colpo.pf < 2:
		return []
	match s.colpo.id:
		"corona":
			return [TOUR[s.colpo.pos]] if s.colpo.pos in range(TOUR.size()) else []
		"bracciale":
			return [s.colpo.vero]
	var t := treno()
	return t if t.size() == 2 else t + VIC[t[0]].keys()

## dove si trova il Treno: una Città, oppure le due fra cui è fermo
func treno() -> Array:
	var i: int = maxi(0, s.colpo.pos)
	return [ORIENT[i / 2]] if i % 2 == 0 else [ORIENT[i / 2], ORIENT[i / 2 + 1]]

func costo_colpo() -> Dictionary:
	var q: Dictionary = Dati.TESORI[s.colpo.id][1]
	var r := {"V": int(q.get("V", 0)), "G": int(q.get("G", 0)), "P": int(q.get("P", 0)), "x": int(q.get("X", 0))}
	match s.colpo.id:
		"corona":
			r.x += int(s.colpo.gua) + _vicini_a(luoghi_colpo(), "D")
		"bracciale":
			r.x += int(s.colpo.gcast.get(s.colpo.vero, 0)) + _vicini_a([s.colpo.vero], "D")
		"lingotti":
			var t := treno()
			r.x += int(s.colpo.gua)
			for b in pedine("D"):
				if pezzo(b).c in t or (t.size() == 1 and dist(pezzo(b).c, t[0]) <= 1):
					r.x += 1
	return r

## i bersagli dei Criminali in questo momento: [{c, q, id, l}]. Nel gioco normale sono i due Tesori
func mete() -> Array:
	if s.colpo.is_empty():
		return s.tes.map(func(t): return {"c": t.c, "q": costo(t), "id": t.id, "l": t.l})
	if s.colpo.pf < 2:
		return [{"c": s.colpo.piani[s.colpo.pf], "q": costo_piano("C"), "id": "piano", "l": s.colpo.luc[s.colpo.pf]}]
	var q := costo_colpo()
	return luoghi_colpo().map(func(c): return {"c": c, "q": q, "id": "colpo", "l": 0})

func _bonus(sq: String, f: int) -> void:
	var id: String = s.colpo.id
	var c: String = (s.colpo.piani if sq == "C" else s.colpo.info)[f]
	match id + sq + str(f):
		"coronaC0":
			s.sc.append({"c": "", "us": [], "un": 2, "sdr": false})
			_metti("S", c, s.sc.size() - 1)
		"coronaD0":
			s.ag.append({"c": "", "us": [], "un": 2, "sdr": false})
			_metti("A", c, s.ag.size() - 1)
		"coronaC1":
			_pesca_speciale("C")
		"coronaD1", "lingottiD0", "lingottiD1":
			_pesca_speciale("D")
		"lingottiC0", "lingottiC1":
			_dec_prima({"k": "via", "sq": "C"})
		"braccialeC0", "braccialeC1":
			_dec_prima({"k": "castello", "sq": "C"})
		"braccialeD0", "braccialeD1":
			_dec_prima({"k": "guardia", "sq": "D"})
	if sq == "D" and id != "bracciale":
		s.colpo.gua += 1
		_scrivi("I Detective aggiungono una Guardia al Colpo: i Criminali dovranno scartare 1 carta in più.")
	if sq == "C" and f == 1:
		if id == "corona":
			s.colpo.pos = 0
			_scrivi("Il piano è pronto. La Regina comincia il suo viaggio da Londra.")
			eventi.append({"t": "regina", "c": TOUR[0]})
		elif id == "lingotti":
			s.colpo.pos = 0
			_scrivi("Il piano è pronto. L'Orient Express è in partenza da Istanbul.")
			eventi.append({"t": "treno", "c": ORIENT[0]})
		else:
			_scrivi("Il piano è pronto: i Criminali sanno in quale castello si trova il braccialetto.")

# ------------------------------------------------------------------ solitario e cooperativo
func _segna(i: int, l: Array) -> void:
	var u := {}
	for c in l:
		u[c] = true
	s.seg[str(i)] = u.keys()
	if not u.is_empty():
		eventi.append({"t": "segnalini", "p": i})

## segnalini ? dopo una Azione Muovere: tutte le Città compatibili con gli Avvistamenti
func _segna_mossa(i: int, da: String, era: bool, a: Array, auto: bool, fumo: bool) -> void:
	var pres := {} if fumo else presidi_tutti()
	var prima: Array = s.seg.get(str(i), [])
	var partenze: Array = [da] if not era else prima
	if era and not a.is_empty():
		partenze = NOMI.filter(func(c): return not c in a)
	if partenze.is_empty():
		return
	var l := []
	for giro in 2:
		for c in partenze:
			for q in percorsi(c, auto):
				if avvistati(q.v, pres) == a:
					l.append(q.d)
		if s.pers[i].c in l:
			break
		partenze = NOMI
	_segna(i, l)

func _agente(d: Dictionary) -> void:
	var i := int(d.i)
	var b := "A%d" % i
	var z: Dictionary = s.ag[i]
	z["att"] = false
	if z.c == "":
		var k := _pesca_mazzo()
		if k != "":
			s.scarti.append(k)
			_metti("A", k, i)
			_botte(b, [])
		return
	var fughe := di_squadra("C").filter(func(p): return not s.pers[p].nas)
	var appena := []
	if not fughe.is_empty():
		_agente_verso(b, fughe.map(func(p): return s.pers[p].c))
	else:
		var seg := []
		for p in nascosti():
			seg.append_array(s.seg.get(str(p), []))
		if seg.is_empty():
			_carte_area(b)
			_botte(b, [])
			return
		_agente_verso(b, seg)
		appena = _indaga_solo(b)
		if s.vince != "":
			return
	var qui: String = z.c
	var altri := in_gioco("A").any(func(x): return x != b and pezzo(x).c == qui)
	var preso := di_squadra("C").any(func(p): return not s.pers[p].nas and s.pers[p].c == qui)
	if altri and not preso and int(d.get("extra", 0)) < 12:
		_scrivi("L'Agente %d trova un collega a %s: si attiva di nuovo." % [i + 1, nome_citta(qui)])
		_dec_prima({"k": "agente", "sq": "D", "i": i, "extra": int(d.get("extra", 0)) + 1})
	_botte(b, appena)

## un passo verso la Città più vicina fra quelle di «l», meglio se raggiungibile subito
func _agente_verso(b: String, l: Array) -> void:
	var c: String = pezzo(b).c
	var arr := arrivi(b)
	var sub := l.filter(func(x): return x == c or arr.has(x))
	var meta := ""
	for x in (sub if not sub.is_empty() else l):
		if meta == "" or dist(c, x) < dist(c, meta):
			meta = x
	if meta == c:
		return
	var dove_va := meta
	if not arr.has(meta):
		dove_va = c
		for x in arr:
			if dist(x, meta) < dist(dove_va, meta):
				dove_va = x
	if dove_va != c:
		_scrivi("%s va da %s a %s." % [_mai(nome(b)), nome_citta(c), nome_citta(dove_va)])
		_sposta(b, dove_va, arr[dove_va].v)

func _indaga_solo(b: String) -> Array:
	var c: String = pezzo(b).c
	var presi := []
	for p in nascosti():
		if s.pers[p].c == c:
			presi.append(p)
			_scopri(p, "%s indaga a %s e scopre %s: è In Fuga!" % [_mai(nome(b)), nome_citta(c), nomep(p)])
			_pericolo(1, "%s è stat%s scopert%s" % [nomep(p), _o(p), _o(p)])
		else:
			_cred_filtra(p, func(_a, x): return x != c)
	for k in s.seg:
		s.seg[k].erase(c)
	if presi.is_empty():
		_scrivi("%s indaga a %s: nessuna traccia." % [_mai(nome(b)), nome_citta(c)])
	eventi.append({"t": "indaga", "c": c, "e": "niente" if presi.is_empty() else "trovato"})
	return presi

## gli Agenti non tirano il dado: colpiscono tutti gli Scagnozzi e i Criminali In Fuga nella loro Città
func _botte(b: String, tranne: Array) -> void:
	var c: String = pezzo(b).c
	for x in pedine("C"):
		if pezzo(x).c == c and not (x[0] == "P" and int(x.substr(1)) in tranne):
			_scrivi("%s colpisce %s." % [_mai(nome(b)), nome(x)])
			eventi.append({"t": "dado", "b": b, "contro": x, "f": "colpito", "c": c, "auto": true})
			_colpisci(x)
			if s.vince != "":
				return

func _carte_area(b: String) -> void:
	var l: Array = _mescola(s.aree).slice(0, 3)
	_scrivi("%s non ha tracce e pesca le carte Area: %s." % [_mai(nome(b)), _lista(l.map(func(a): return Dati.AREE[a].trim_prefix("Area ")))])
	eventi.append({"t": "aree", "l": l})
	var dentro := _mescola(nascosti().filter(func(p): return area(s.pers[p].c) in l))
	if dentro.is_empty():
		s.aree = s.aree.filter(func(a): return not a in l)
		return
	s.aree = Dati.AREE.keys()
	var p: int = dentro[0]
	var a := area(s.pers[p].c)
	var pres := presidi()
	_segna(p, AREA_CITTA[a].filter(func(c): return not pres.has(c)))
	_cred_filtra(p, func(_a, x): return area(x) == a)
	_scrivi("Gli Agenti sospettano di %s: cercano in tutta l'%s." % [nomep(p), Dati.AREE[a]])

# ------------------------------------------------------------------ utilità
func sherlock() -> bool:
	return s["var"] == "sherlock"

func di_squadra(sq: String) -> Array:
	var r := []
	for i in s.pers.size():
		if s.pers[i].sq == sq:
			r.append(i)
	return r

func compagno(p: int) -> int:
	for i in di_squadra(s.pers[p].sq):
		if i != p:
			return i
	return -1

func nome(b: String) -> String:
	match b[0]:
		"P":
			return Dati.PERS[s.pers[int(b.substr(1))].id][0]
		"A":
			return "l'Agente %s%d" % ["Esperto " if esperto(b) else "", int(b.substr(1)) + 1]
		"S":
			return "lo Scagnozzo %s%d" % ["Esperto " if esperto(b) else "", int(b.substr(1)) + 1]
	return b

## desinenza per gli accordi: «scoperto» / «scoperta»
func _o(p: int) -> String:
	return "a" if s.pers[p].id in ["sofia", "naira", "eva", "irene", "mina"] else "o"

func nomep(p: int) -> String:
	return Dati.PERS[s.pers[p].id][0]

func pezzo(b: String) -> Dictionary:
	var i := int(b.substr(1))
	match b[0]:
		"P":
			return s.pers[i]
		"A":
			return s.ag[i]
	return s.sc[i]

func squadra(b: String) -> String:
	match b[0]:
		"P":
			return s.pers[int(b.substr(1))].sq
		"A":
			return "D"
	return "C"

func sulla_mappa(b: String) -> bool:
	var z := pezzo(b)
	return z.c != "" and not (b[0] == "P" and z.nas)

## pedine visibili sulla mappa di una squadra
func pedine(sq: String) -> Array:
	var r := []
	for i in s.pers.size():
		if s.pers[i].sq == sq and sulla_mappa("P%d" % i):
			r.append("P%d" % i)
	var l: Array = s.ag if sq == "D" else s.sc
	for i in l.size():
		if l[i].c != "":
			r.append(("A%d" if sq == "D" else "S%d") % i)
	return r

func in_gioco(t: String) -> Array:
	var r := []
	var l: Array = s.ag if t == "A" else s.sc
	for i in l.size():
		if l[i].c != "":
			r.append("%s%d" % [t, i])
	return r

func _riserva(t: String) -> int:
	# se c'è, entra prima un Esperto; quelli eliminati dal gioco («via») non tornano
	var l: Array = s.ag if t == "A" else s.sc
	var r := -1
	for i in l.size():
		if l[i].c == "" and not l[i].get("via", false) and (r < 0 or l[i].get("esp", false) and not l[r].get("esp", false)):
			r = i
	return r

## Città presidiate da Detective o Agenti
func presidi() -> Dictionary:
	var r := {}
	for b in pedine("D"):
		r[pezzo(b).c] = true
	return r

## Detective, Agenti e Posti di Blocco: tutto quello che fa scattare un Avvistamento
func presidi_tutti() -> Dictionary:
	var r := presidi()
	for x in s.blocchi:
		r[x] = true
	return r

func manette() -> int:
	return s.per / 4

func max_azioni(b: String) -> int:
	if b[0] != "P":
		return 2
	return 3 if solo() or sherlock() and squadra(b) == "D" else 4

func _scrivi(t: String) -> void:
	s.diario.append({"r": s.get("round", 0), "t": t.replace(" a A", " ad A")})
	if s.diario.size() > 80 and not s.has("tutto"):
		s.diario.pop_front()

func _dec(d: Dictionary) -> void:
	if not d.has("p"):
		d["p"] = -1
	s.dec.append(d)

func _dec_prima(d: Dictionary) -> void:
	if not d.has("p"):
		d["p"] = -1
	s.dec.push_front(d)

func _lista(a: Array) -> String:
	if a.size() <= 1:
		return "" if a.is_empty() else str(a[0])
	return ", ".join(PackedStringArray(a.slice(0, -1))) + " e " + str(a[-1])

# ------------------------------------------------------------------ carte
func _pesca_mazzo() -> String:
	if s.mazzo.is_empty():
		s.mazzo = _mescola(s.scarti)
		s.scarti = []
	return s.mazzo.pop_back() if not s.mazzo.is_empty() else ""

func pesca(p: int, n := 1) -> int:
	var f := 0
	for i in n:
		if pieno(p):
			break
		var k := _pesca_mazzo()
		if k == "":
			break
		s.pers[p].mano.append(k)
		f += 1
	if f > 0:
		eventi.append({"t": "pesca", "p": p, "n": f})
	return f

func _scarta(p: int, k: String) -> void:
	s.pers[p].mano.erase(k)
	s.scarti.append(k)

func _pianifica(sq: String) -> void:
	var k := _pesca_mazzo()
	if k == "":
		return
	s.pian[sq].append(k)
	eventi.append({"t": "pianifica", "sq": sq, "k": k})
	if s.pian[sq].size() > 3:
		_dec_prima({"k": "scartapian", "sq": sq, "n": 1, "ultima": true})

func _pesca_speciale(sq: String) -> void:
	var z: Dictionary = s.spec[sq]
	if z.m.is_empty():
		z.m = _mescola(z.s)
		z.s = []
	if not z.m.is_empty():
		z.h.append(z.m.pop_back())
		_scrivi("%s pescano una carta Azione Speciale." % ("I Criminali" if sq == "C" else "I Detective") if not (sherlock() and sq == "C") else "Moriarty pesca una carta Azione Speciale.")
		eventi.append({"t": "speciale_pescata", "sq": sq})

static func colore_carta(k: String) -> String:
	return Dati.RISORSE[k]

# ------------------------------------------------------------------ movimento
## tutti i percorsi possibili con una Azione Muovere: [{d: arrivo, v: [partenza, ..., arrivo]}]
func percorsi(da: String, auto := false) -> Array:
	var lim := {"r": 3, "g": 2, "b": 1}
	if s.neve:
		lim.r = 1
	if s.pioggia == area(da) or (s.diff and area(da) in s.tens):
		lim = {"r": 1, "g": 1, "b": 1}
	var r := []
	if auto:
		var n := 1 if lim.g == 1 else 3
		_cammina(r, [da], "", n)
	else:
		for t in lim:
			_cammina(r, [da], t, lim[t])
	return r

func _cammina(r: Array, v: Array, t: String, n: int) -> void:
	if n == 0:
		return
	for x in VIC[v[-1]]:
		if (t == "" or VIC[v[-1]][x] == t) and not x in v:
			var w := v.duplicate()
			w.append(x)
			r.append({"d": x, "v": w})
			_cammina(r, w, t, n - 1)

func avvistati(v: Array, pres: Dictionary) -> Array:
	var r := []
	for i in v.size():
		if pres.has(v[i]):
			r.append(v[i])
		if i > 0 and not s.get("blocchi", []).is_empty() and pres.has(strada(v[i - 1], v[i])):
			r.append(strada(v[i - 1], v[i]))
	r.sort()
	return r

## per ogni arrivo il percorso con meno Avvistamenti: {arrivo: {v, a}}
func arrivi(b: String, auto := false, senza := false) -> Dictionary:
	var z := pezzo(b)
	var pres := presidi_tutti() if squadra(b) == "C" and b[0] == "P" and not senza else {}
	var r := {}
	for q in percorsi(z.c, auto):
		if _bloccato(b, q.v):
			continue
		var a := avvistati(q.v, pres)
		if not r.has(q.d) or a.size() < r[q.d].a.size() or (a.size() == r[q.d].a.size() and q.v.size() < r[q.d].v.size()):
			r[q.d] = {"v": q.v, "a": a}
	return r

## Sabotaggio: le pedine dei Detective nell'Area non ne possono uscire
func _bloccato(b: String, v: Array) -> bool:
	if s.sab == "" or squadra(b) != "D" or area(v[0]) != s.sab:
		return false
	for c in v:
		if area(c) != s.sab:
			return true
	return false

func vicine(b: String) -> Array:
	var c: String = pezzo(b).c
	var r := []
	for x in VIC[c]:
		if not _bloccato(b, [c, x]):
			r.append(x)
	return r

func _sposta(b: String, c: String, v := []) -> void:
	var z := pezzo(b)
	var da: String = z.c
	if b[0] == "P" and z.sq == "C":
		var i := int(b.substr(1))
		z.tac.append(c)
		z.c = c
		if not z.nas:
			s.cred[str(i)] = {"%s|%s" % [da, c]: 1.0}
			eventi.append({"t": "muovi", "b": b, "da": da, "c": c, "v": v})
		else:
			# solo per il replay finale e per lo schermo dei Criminali: non va mai mostrato ai Detective
			eventi.append({"t": "segreta", "b": b, "da": da, "c": c, "v": v})
		return
	z.c = c
	eventi.append({"t": "muovi", "b": b, "da": da, "c": c, "v": v})

# ------------------------------------------------------------------ quello che sanno i Detective
func _cred_norm(i: int, d: Dictionary) -> void:
	var tot := 0.0
	for k in d:
		tot += d[k]
	if tot <= 0.0:
		# non dovrebbe succedere: si riparte da «può essere ovunque»
		d = {}
		for c in NOMI:
			d["|" + c] = 1.0
		tot = NOMI.size()
	for k in d:
		# mai sotto il miliardesimo: salvando, un numero più piccolo diventerebbe zero e la possibilità sparirebbe
		d[k] = maxf(d[k] / tot, 1e-9)
	s.cred[str(i)] = d

func _cred_muovi(i: int, dichiarati, auto := false) -> void:
	var pres := presidi_tutti()
	var nuovo := {}
	var cred: Dictionary = s.cred[str(i)]
	var per_b := {}
	for k in cred:
		var b: String = k.get_slice("|", 1)
		per_b[b] = per_b.get(b, 0.0) + cred[k]
	for b in per_b:
		var l := percorsi(b, auto)
		var w: float = per_b[b] / maxi(1, l.size())
		for q in l:
			if dichiarati == null or avvistati(q.v, pres) == dichiarati:
				var kk := "%s|%s" % [b, q.d]
				nuovo[kk] = nuovo.get(kk, 0.0) + w
	_cred_norm(i, nuovo)

func _cred_passo(i: int) -> void:
	var nuovo := {}
	var cred: Dictionary = s.cred[str(i)]
	for k in cred:
		var b: String = k.get_slice("|", 1)
		for x in VIC[b]:
			var kk := "%s|%s" % [b, x]
			nuovo[kk] = nuovo.get(kk, 0.0) + float(cred[k]) / VIC[b].size()   # dopo un caricamento 1.0 è diventato 1
	_cred_norm(i, nuovo)

func _cred_filtra(i: int, f: Callable) -> void:
	var nuovo := {}
	var cred: Dictionary = s.cred[str(i)]
	for k in cred:
		if f.call(k.get_slice("|", 0), k.get_slice("|", 1)):
			nuovo[k] = cred[k]
	_cred_norm(i, nuovo)

## probabilità pubblica della Città attuale di un Criminale: {città: p}
func dove(i: int) -> Dictionary:
	var r := {}
	var cred: Dictionary = s.cred.get(str(i), {})
	for k in cred:
		var b: String = k.get_slice("|", 1)
		r[b] = r.get(b, 0.0) + cred[k]
	return r

## segnalini Indagine: le Città dove un Criminale nascosto può trovarsi (al massimo 20, come nel gioco)
func segnalini(i: int) -> Array:
	if not s.pers[i].nas:
		return []
	if solo():
		return s.seg.get(str(i), [])
	var d := dove(i)
	return d.keys() if d.size() <= 20 else []

func nascosti() -> Array:
	var r := []
	for i in di_squadra("C"):
		if s.pers[i].nas:
			r.append(i)
	return r

# ------------------------------------------------------------------ pericolo, colpi, indagini
func _pericolo(n: int, perche := "") -> void:
	if n == 0 or s.vince != "":
		return
	var m0 := manette()
	s.per = maxi(0, s.per + n)
	eventi.append({"t": "pericolo", "n": n})
	if perche != "":
		_scrivi("Il Pericolo %s di %d: %s." % ["avanza" if n > 0 else "indietreggia", absi(n), perche])
	if manette() > m0:
		_scrivi("Un giro completo: i Detective aggiungono un segnalino %s (%d su %d)!" % ["Prigioniero" if sherlock() else "Manette", manette(), s.meta])
		eventi.append({"t": "manette"})
	elif manette() < m0:
		_scrivi("I Detective perdono un segnalino %s." % ["Prigioniero" if sherlock() else "Manette"])
	if manette() >= s.meta:
		_fine("D", "Moriarty è stato arrestato!" if sherlock() else "Le manette sono complete: i Criminali sono in arresto!")

func _fine(sq: String, perche: String) -> void:
	if s.vince == "":
		s.vince = sq
		s.perche = perche
		s.fase = "fine"
		s.dec = []
		_scrivi(perche)
		eventi.append({"t": "fine", "sq": sq})

func _colpisci(b: String) -> void:
	var z := pezzo(b)
	if b[0] != "P":
		eventi.append({"t": "eliminato", "b": b, "c": z.c})
		z.c = ""
		_scrivi("%s è colpito e torna %s." % [_mai(nome(b)), "alla Centrale di Polizia" if b[0] == "A" else "al Rifugio"])
		return
	var p := int(b.substr(1))
	var manca := maxi(0, 2 - z.mano.size())
	if rf("fer") and manca > 0:
		manca = _ferisci(p, manca, z.mano.size())
	_scrivi("%s è colpit%s: scarta 2 carte." % [nomep(p), _o(p)])
	if z.mano.size() <= 2:
		for k in z.mano.duplicate():
			_scarta(p, k)
	else:
		_dec_prima({"k": "scarta", "sq": z.sq, "p": p, "n": 2})
	if manca > 0:
		_pericolo(manca if z.sq == "C" else -manca, "%s non ha abbastanza carte" % nomep(p))

## con il modulo Ferite, una carta Ferita per ogni carta che manca; restituisce quelle che non ci stanno
func _ferisci(p: int, n: int, _via: int) -> int:
	var q: Dictionary = s.pers[_capo_mano(p)]
	var f := mini(n, 5 - int(q.get("fer", 0)))
	q["fer"] = int(q.get("fer", 0)) + f
	if f > 0:
		_scrivi("%s prende %s." % [nomep(p), "1 carta Ferita" if f == 1 else "%d carte Ferita" % f])
		eventi.append({"t": "ferita", "b": "P%d" % p, "n": f, "c": s.pers[p].c})
	return n - f

static func _mai(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)

func _combatti(b: String, contro: String, sq := "") -> void:
	_tira(b, contro, squadra(b) if sq == "" else sq, false)

func _tira(b: String, contro: String, sq: String, ritiro: bool) -> void:
	var facce := ["colpito", "colpito", "colpito", "minaccia", "minaccia", "minaccia"] if esperto(b) else ["colpito", "colpito", "minaccia", "minaccia", "minaccia", "mancato"]
	var f: String = facce[rng.randi_range(0, 5)]
	eventi.append({"t": "dado", "b": b, "contro": contro, "f": f, "c": pezzo(contro).c})
	_scrivi("%s attacca %s: %s!" % [_mai(nome(b)), nome(contro), {"colpito": "colpito", "minaccia": "minaccia", "mancato": "mancato"}[f]])
	_dec_prima({"k": "esito", "sq": sq, "b": b, "x": contro, "f": f})
	# In allerta (Harker) e Mira infallibile (Quincey): una carta per annullare o ritirare il dado
	if f != "mancato":
		for x in pedine("D" if sq == "C" else "C"):
			if x[0] == "P" and pezzo(x).id == "harker" and pezzo(x).c == pezzo(contro).c and not pezzo(x).mano.is_empty():
				_dec_prima({"k": "allerta", "sq": squadra(x), "p": int(x.substr(1)), "f": f, "x": contro})
	if not ritiro and b[0] == "P" and pezzo(b).id == "quincey" and f != "colpito" and not pezzo(b).mano.is_empty():
		_dec_prima({"k": "ritira", "sq": sq, "p": int(b.substr(1)), "f": f, "x": contro})

func _esito(d: Dictionary) -> void:
	if pezzo(d.x).c == "":
		return
	match d.f:
		"colpito":
			_colpisci(d.x)
		"minaccia":
			if not vicine(d.x).is_empty():
				_dec_prima({"k": "minaccia", "sq": d.sq, "b": d.x})

func _scopri(i: int, perche: String) -> void:
	var z: Dictionary = s.pers[i]
	z.nas = false
	s.seg.erase(str(i))
	var pr: String = z.tac[-2] if z.tac.size() > 1 else ""
	s.cred[str(i)] = {"%s|%s" % [pr, z.c]: 1.0}
	eventi.append({"t": "scoperto", "b": "P%d" % i, "c": z.c})
	_scrivi(perche)

func _indaga(c: String, chi: String) -> bool:
	if not indagabile(c):
		_scrivi("%s non può indagare a %s: c'è uno Scagnozzo Esperto." % [_mai(chi), nome_citta(c)])
		return false
	s.bcred.erase(c)
	var trovato := false
	var passati := []
	for i in nascosti():
		var z: Dictionary = s.pers[i]
		if z.c == c:
			trovato = true
			_scopri(i, "%s indaga a %s e scopre %s: è In Fuga!" % [_mai(chi), nome_citta(c), nomep(i)])
			var ni: int = s.ind.presi.size()
			_pericolo(1 + ni, "%s è stat%s scopert%s%s" % [nomep(i), _o(i), _o(i), "" if ni == 0 else (" (+1 per l'Indizio)" if ni == 1 else " (+%d per gli Indizi)" % ni)])
		elif z.tac.size() > 1 and z.tac[-2] == c:
			passati.append("%s è passat%s" % [nomep(i), _o(i)])
			_cred_filtra(i, func(a, b): return a == c and b != c)
		else:
			_cred_filtra(i, func(a, b): return a != c and b != c)
	if not passati.is_empty():
		s.tracce = s.tracce.filter(func(x): return x != c)
		s.tracce.append(c)
		_scrivi("%s indaga a %s: %s di qui nel Turno scorso!" % [_mai(chi), nome_citta(c), _lista(passati)])
	elif not trovato:
		_scrivi("%s indaga a %s: nessuna traccia." % [_mai(chi), nome_citta(c)])
	eventi.append({"t": "indaga", "c": c, "e": "trovato" if trovato else ("passato" if not passati.is_empty() else "niente")})
	if s.bomba == c:
		s.scarti.append(s.bomba)
		s.bomba = ""
		s.bcred = {}
		_scrivi("La Bomba a %s è stata disinnescata!" % nome_citta(c))
		eventi.append({"t": "disinnesco", "c": c})
	return trovato

func _metti(t: String, c: String, quale := -1) -> bool:
	var i := _riserva(t) if quale < 0 else quale
	if i < 0:
		return false
	var b := "%s%d" % [t, i]
	pezzo(b).c = c
	eventi.append({"t": "entra", "b": b, "c": c})
	_scrivi("%s entra in gioco a %s." % [_mai(nome(b)), nome_citta(c)])
	return true

## può entrare in gioco un Agente (A) o uno Scagnozzo (S) in questa Città?
func puo_entrare(t: String, c: String) -> bool:
	if _riserva(t) < 0:
		return false
	if t == "A" and area(c) in s.tens:
		return false
	if s.titanic:
		return true
	for b in pedine("C" if t == "A" else "D"):
		if area(pezzo(b).c) == area(c):
			return false
	return true

# ------------------------------------------------------------------ tesori
## quanto costa rubare un tesoro: {V, G, P} carte di quel colore + x carte qualsiasi
func costo(t: Dictionary) -> Dictionary:
	if t.has("q"):
		return t.q
	var q: Dictionary = Dati.TESORI[t.id][1]
	var x := int(q.get("X", 0)) + int(t.l)
	for b in pedine("D"):
		if dist(pezzo(b).c, t.c) <= 1:
			x += 1
	return {"V": int(q.get("V", 0)), "G": int(q.get("G", 0)), "P": int(q.get("P", 0)), "x": x}

static func totale(q: Dictionary) -> int:
	return q.V + q.G + q.P + q.x

static func basta(mano: Array, q: Dictionary) -> bool:
	if mano.size() < totale(q):
		return false
	var n := {"V": 0, "G": 0, "P": 0}
	for k in mano:
		n[colore_carta(k)] += 1
	return n.V >= q.V and n.G >= q.G and n.P >= q.P

func _paga(p: int, q: Dictionary, poi: Dictionary) -> void:
	_dec_prima({"k": "paga", "sq": s.pers[p].sq, "p": p, "q": q, "poi": poi})

func _dopo_pagato(d: Dictionary) -> void:
	var p: int = d.p
	match d.poi.k:
		"ruba":
			_rubato(p, d.poi.id)
		"piano", "info":
			var sq: String = s.pers[p].sq
			var f: int = s.colpo.pf if sq == "C" else s.colpo.nf
			if sq == "C":
				s.colpo.pf += 1
				var c: String = s.colpo.piani[f]
				_scrivi("%s ha preparato il piano %d: era a %s." % [nomep(p), f + 1, nome_citta(c)])
				if s.pers[p].nas:
					_cred_filtra(p, func(_a, x): return x == c)
			else:
				s.colpo.nf += 1
				_scrivi("%s trova le informazioni a %s." % [nomep(p), nome_citta(s.colpo.info[f])])
			eventi.append({"t": "piano", "sq": sq, "c": (s.colpo.piani if sq == "C" else s.colpo.info)[f]})
			_bonus(sq, f)
		"colpo":
			_scopri(p, "Colpo riuscito! %s ha rubato %s." % [nomep(p), _min(COLPI[s.colpo.id].n)])
			eventi.append({"t": "furto", "id": s.colpo.id, "c": s.pers[p].c})
			_fine("C", "I Criminali hanno rubato %s e spariscono nella nebbia!" % _min(COLPI[s.colpo.id].n))
		"trova":
			for x in s.ind.map.duplicate():
				if x.id == d.poi.id:
					s.ind.map.erase(x)
			s.ind.presi.append(d.poi.id)
			_scrivi("%s trova un Indizio: ogni Criminale scoperto farà avanzare il Pericolo di %d." % [nomep(p), 1 + s.ind.presi.size()])
			eventi.append({"t": "indizio", "c": s.pers[p].c, "e": "preso"})
		"piazza":
			s.luc = 0
			s.bomba = d.poi.c
			s.bcred = dove(p)   # dove può essere la Bomba, per i Detective
			s.pers[p].mano.erase(d.poi.c)
			_scrivi("Moriarty ha piazzato una Bomba in una Città segreta!")
			eventi.append({"t": "bomba"})

func _rubato(p: int, id: String) -> void:
	for t in s.tes.duplicate():
		if t.id == id:
			s.tes.erase(t)
	s.rubati.append(id)
	_scopri(p, "Scatta l'allarme a %s: %s ha rubato %s!" % [nome_citta(s.pers[p].c), nomep(p), _min(Dati.TESORI[id][0])])
	eventi.append({"t": "furto", "id": id, "c": s.pers[p].c})
	if s.rubati.size() >= s.meta:
		_fine("C", "I Criminali hanno rubato %d Tesori e spariscono con il bottino!" % s.meta)
	elif not s.tdisp.is_empty():
		_dec_prima({"k": "tesoro", "sq": "C"})

static func _min(t: String) -> String:
	return t.substr(0, 1).to_lower() + t.substr(1)

## Città dove può partire il Criminale nascosto: non nelle Aree dei Tesori né in quelle collegate
func partenze() -> Array:
	var r := []
	for liv in [2, 1, 0]:
		for c in NOMI:
			var ok := true
			for t in s.tes:
				var a := area(t.c)
				if liv > 0 and area(c) == a or liv > 1 and area(c) in AREE_COLL[a]:
					ok = false
			if ok:
				r.append(c)
		if not r.is_empty():
			return r
	return r

# ------------------------------------------------------------------ svolgimento
func chi_tocca() -> Dictionary:
	if s.vince != "":
		return {"sq": "", "p": -1}
	if not s.dec.is_empty():
		return {"sq": s.dec[0].sq, "p": int(s.dec[0].p)}
	if s.attivo == "":
		return {"sq": s.fase, "p": -1}
	if s.attivo[0] == "P":
		return {"sq": s.fase, "p": int(s.attivo.substr(1))}
	return {"sq": s.fase, "p": -2 if rf("sei") else -1}   # -2: il quinto o il sesto giocatore

func elementi(sq: String) -> Array:
	var r := []
	if solo() and sq == "D":
		return r
	for i in mani(sq):
		r.append("P%d" % i)
	if not in_gioco("A" if sq == "D" else "S").is_empty() or not _opz_sei(sq).is_empty():
		r.append("AG" if sq == "D" else "SC")
	return r

func da_attivare() -> Array:
	return elementi(s.fase).filter(func(e): return not e in s.fatti)

func _avanza() -> void:
	# decisioni che si risolvono da sole, fine del Turno, della Fase e del Round
	var giri := 0
	while s.vince == "" and giri < 200:
		giri += 1
		if not s.dec.is_empty():
			var d: Dictionary = s.dec[0]
			if _auto(d):
				continue
			return
		if s.fase == "prep":
			s.fase = "C"
			_inizia_round()
			continue
		if s.attivo != "":
			if s.attivo[0] == "P" and fatte(s.attivo) >= max_azioni(s.attivo):
				_fine_turno()
				continue
			if s.attivo[0] != "P":
				var ancora := false
				for b in in_gioco("A" if s.attivo == "AG" else "S"):
					if pezzo(b).un < 2 and not pezzo(b).sdr:
						ancora = true
				if not ancora and _opz_sei(s.fase).is_empty():
					_fine_turno()
					continue
			return
		if da_attivare().is_empty():
			if s.fase == "C":
				_fase_detective()
			else:
				s.avv = []
				s.tracce = []
				s.fase = "C"
				_inizia_round()
			continue
		return

func _inizia_round() -> void:
	s.round += 1
	_azzera("C")
	s.fatti = []
	_scrivi("Round %d: Fase %s." % [s.round, "di Moriarty" if sherlock() else "dei Criminali"])
	eventi.append({"t": "fase", "f": "C"})
	if s.rf.colpo == "lingotti" and s.colpo.pos >= 0:
		_dec({"k": "treno", "sq": "C"})

func _azzera(sq: String) -> void:
	for b in di_squadra(sq):
		s.pers[b].us = []
		s.pers[b].un = 0
	for z in (s.ag if sq == "D" else s.sc):
		z.us = []
		z.un = 0

func _fase_detective() -> void:
	s.fase = "D"
	s.fatti = []
	_azzera("D")
	_scrivi("Fase degli Agenti." if solo() else "Fase dei Detective.")
	eventi.append({"t": "fase", "f": "D"})
	for i in di_squadra("C"):
		if not s.pers[i].nas:
			_pericolo(1, "%s è In Fuga" % nomep(i))
			if s.vince != "":
				return
	_evento()
	if s.vince != "":
		return
	if s.rf.colpo == "corona" and s.colpo.pos >= 0:
		s.colpo.pos += 1
		if s.colpo.pos >= TOUR.size():
			_fine("D", "La Regina è tornata a Londra con la sua corona: i Criminali hanno perso!")
			return
		_scrivi("La Regina arriva a %s." % nome_citta(TOUR[s.colpo.pos]))
		eventi.append({"t": "regina", "c": TOUR[s.colpo.pos]})
	if solo():
		for z in s.ag:
			z["att"] = true
		s["aree"] = Dati.AREE.keys()
		for i in s.ag.size():
			_dec({"k": "agente", "sq": "D", "i": i})
		_dec({"k": "ronda", "sq": "D"})
		_dec({"k": "finesolo", "sq": "D"})

func _fine_turno() -> void:
	if s.attivo[0] != "P":
		for b in in_gioco("A" if s.attivo == "AG" else "S"):
			pezzo(b).sdr = false
	s.fatti.append(s.attivo)
	if in_due() and s.attivo[0] == "P":
		for i in di_squadra(s.fase):
			if not "P%d" % i in s.fatti:
				s.fatti.append("P%d" % i)
	s.camb = false
	s.attivo = ""

# ------------------------------------------------------------------ carte Evento
func _evento() -> void:
	if s.ev.is_empty():
		s.ev = _mescola(s.evs)
		s.evs = []
	var k: String = s.ev.pop_back()
	s.evs.append(k)
	s.evento = k
	s.neve = false
	s.pioggia = ""
	s.titanic = false
	s.diff = false
	_scrivi("Evento: %s. %s" % [Dati.EVENTI[k][0], Dati.EVENTI[k][1] if not solo() else "In solitario il testo non conta."])
	eventi.append({"t": "evento", "k": k})
	_pericolo(1, "carta Evento")
	if s.vince != "":
		return
	if sherlock():
		if s.luc > 0:
			s.luc -= 1
			_scrivi("Si toglie un Lucchetto dalle Bombe: ne restano %d." % s.luc)
	else:
		var con: Array = s.tes.filter(func(t): return t.l > 0)
		if con.size() == 1:
			_togli_lucchetto(con[0])
		elif con.size() > 1:
			_dec({"k": "lucchetto", "sq": "C"})
		elif not s.colpo.is_empty():
			for f in 2:
				if s.colpo.luc[f] > 0:
					s.colpo.luc[f] -= 1
					_scrivi("Salta un Lucchetto del %s: ne restano %d." % ["primo piano" if f == 0 else "secondo piano", s.colpo.luc[f]])
					break
	var det := di_squadra("D")
	var cri := di_squadra("C")
	var tesi := func(b): return area(pezzo(b).c) in s.tens
	match k if not solo() else "":
		"e93", "e71", "s25":
			for p in s.pers.size():
				pesca(p)
		"e92":
			s.titanic = true
		"e91":
			_pesca_speciale("D")
			_pesca_speciale("C")
		"e90":
			s.neve = true
		"e89":
			var c := _pesca_mazzo()
			if c != "":
				s.scarti.append(c)
				s.pioggia = area(c)
				_scrivi("Piove nell'%s." % Dati.AREE[s.pioggia])
		"e88":
			_dec({"k": "prendipian", "sq": "C", "l": mani("C"), "da": "D"})
		"e72":
			_dec({"k": "prendipian", "sq": "D", "l": mani("D"), "da": "C"})
		"e58":
			_dec({"k": "prendipian", "sq": "D", "l": mani("D"), "da": "D"})
		"e57":
			_dec({"k": "prendipian", "sq": "C", "l": mani("C"), "da": "C"})
		"e74", "e73":
			var c := _pesca_mazzo()
			if c != "":
				s.scarti.append(c)
				if not _metti("S" if k == "e74" else "A", c):
					_scrivi("Nessuna pedina in riserva: non entra nessuno.")
		"e70":
			_dec({"k": "muovi1", "sq": "D", "l": det.map(func(p): return "P%d" % p), "n": 1})
		"e69":
			_pianifica("D")
		"e68":
			_pianifica("C")
		"e67":
			_dec({"k": "muovi1", "sq": "D", "l": in_gioco("S"), "n": 1})
		"e66":
			_dec({"k": "muovi1", "sq": "C", "l": in_gioco("S"), "n": 1})
		"e65":
			_dec({"k": "muovi1", "sq": "D", "l": in_gioco("A"), "n": 1})
		"e64":
			_dec({"k": "muovi1", "sq": "C", "l": in_gioco("A"), "n": 1})
		"e63":
			_dec({"k": "scambio", "sq": "D", "l": mani("D"), "pian": ["D"], "n": 1})
		"e62":
			_dec({"k": "scambio", "sq": "C", "l": mani("C"), "pian": ["C"], "n": 1})
		"e61", "e60":
			_dec({"k": "chipesca", "sq": "C", "l": mani("C"), "n": 1})
			_dec({"k": "chipesca", "sq": "D", "l": mani("D"), "n": 1})
		"e59":
			_dec({"k": "cambiatesoro", "sq": "C"})
		"e56", "s5", "s9":
			_dec({"k": "chipesca", "sq": "D", "l": mani("D"), "n": 1})
		"e55":
			_dec({"k": "chipesca", "sq": "C", "l": mani("C"), "n": 1})
		"s1":
			pesca(0)
		"s2":
			pesca(0, pedine("D").filter(func(b): return b[0] == "P" and tesi.call(b)).size())
		"s3":
			pesca(0, in_gioco("A").filter(tesi).size())
		"s4":
			pesca(0, in_gioco("S").filter(tesi).size())
		"s6":
			var l := det.map(func(p): return "P%d" % p).filter(func(b): return not tesi.call(b))
			_dec({"k": "muovi1", "sq": "D", "l": l, "n": l.size()})
		"s7":
			var l := in_gioco("A").filter(func(b): return not tesi.call(b))
			_dec({"k": "muovi1", "sq": "D", "l": l, "n": l.size()})
		"s8":
			var l := in_gioco("S").filter(tesi)
			_dec({"k": "muovi1", "sq": "C", "l": l, "n": l.size()})
		"s10":
			pesca(0, s.tens.size())
		"s11":
			for p in det:
				pesca(p, in_gioco("S").filter(func(b): return not tesi.call(b)).size())
		"s12":
			var n := in_gioco("A").filter(func(b): return not tesi.call(b)).size()
			if n > 0:
				_dec({"k": "chipesca", "sq": "D", "l": mani("D"), "n": n})
		"s13":
			s.diff = true
		"s14":
			_dec({"k": "muovi1", "sq": "D", "l": in_gioco("A"), "n": in_gioco("A").size(), "rete": true})
		"s15":
			_dec({"k": "passa", "sq": "D"})
		"s16", "s17", "s19", "s20":
			for sq in ["C", "D"]:
				for x in s.pian[sq].duplicate():
					if k == "s16" or colore_carta(x) == {"s17": "V", "s19": "G", "s20": "P"}[k]:
						s.pian[sq].erase(x)
						s.scarti.append(x)
		"s18":
			while _riserva("A") >= 0:
				var c := _pesca_mazzo()
				if c == "":
					break
				s.scarti.append(c)
				_metti("A", c)
				pesca(0, 2)
		"s21":
			_dec({"k": "distribuisci", "sq": "D"})
			_dec({"k": "distribuisci", "sq": "C"})
		"s22":
			for sq in ["D", "C"]:
				if not s.pian[sq].is_empty():
					_dec({"k": "scartapian", "sq": sq, "n": 1})
		"s23":
			if s.pers[0].c != "" and area(s.pers[0].c) in s.tens:
				_dec({"k": "sgattaiola", "sq": "C", "p": 0})
		"s24":
			for sq in ["D", "C"]:
				while s.pian[sq].size() < 3:
					var c := _pesca_mazzo()
					if c == "":
						break
					s.pian[sq].append(c)
	if k in Dati.RIMESCOLA:
		s.mazzo = _mescola(s.mazzo + s.scarti)
		s.scarti = []
		_scrivi("Gli scarti delle Risorse tornano nel mazzo.")

func _togli_lucchetto(t: Dictionary) -> void:
	t.l -= 1
	_scrivi("Salta un Lucchetto: %s ne ha ancora %d." % [_min(Dati.TESORI[t.id][0]), t.l])

# ------------------------------------------------------------------ opzioni del Turno
func opzioni() -> Array:
	if s.vince != "":
		return []
	if not s.dec.is_empty():
		return _opz_dec(s.dec[0])
	if s.attivo == "":
		return da_attivare().map(func(e): return {"t": "attiva", "e": e})
	var r := []
	if s.attivo[0] == "P":
		r = _opz_pers(int(s.attivo.substr(1)))
		if in_due():
			r.append({"t": "cambia", "e": "P%d" % compagno(int(s.attivo.substr(1)))})
	else:
		for b in in_gioco("A" if s.attivo == "AG" else "S"):
			r.append_array(_opz_unita(b))
		r.append_array(_opz_sei(s.fase))
	r.append({"t": "fine"})
	return r

func _bersagli(b: String) -> Array:
	var c: String = pezzo(b).c
	return pedine("C" if squadra(b) == "D" else "D").filter(func(x): return pezzo(x).c == c)

func _opz_unita(b: String) -> Array:
	var z := pezzo(b)
	var r := []
	if z.un >= 2 or z.sdr:
		return r
	if not "muovi" in z.us:
		for d in arrivi(b):
			r.append({"t": "muovi", "b": b, "c": d})
	if not "combatti" in z.us:
		for x in _bersagli(b):
			r.append({"t": "combatti", "b": b, "x": x})
	if b[0] == "A" and not "indaga" in z.us and indagabile(z.c):
		r.append({"t": "indaga", "b": b, "c": z.c})
	if not "pianifica" in z.us:
		r.append({"t": "pianifica", "b": b})
	if b[0] == "A" and z.get("esp", false) and not "blocco" in z.us:
		for c in VIC[z.c]:
			if not strada(z.c, c) in s.blocchi:
				r.append({"t": "blocco", "b": b, "c": c})
	if not "spostaind" in z.us:
		for x in s.ind.map:
			if x.c == z.c:
				for c in VIC[z.c]:
					r.append({"t": "spostaind", "b": b, "id": x.id, "c": c})
	if rf("sei") and not z.get("esp", false) and not "promuovi" in z.us:
		for k in s.pian[squadra(b)]:
			if colore_carta(k) == ("G" if b[0] == "A" else "P"):
				r.append({"t": "promuovi", "b": b, "k": k})
	return r

## quinto e sesto giocatore: una carta della Pianificazione mette in gioco una pedina nella Città indicata
func _opz_sei(sq: String) -> Array:
	var r := []
	if rf("sei"):
		var t := "A" if sq == "D" else "S"
		for k in s.pian[sq]:
			if puo_entrare(t, k):
				r.append({"t": "chiama", "k": k, "c": k})
	return r

func _opz_pers(p: int) -> Array:
	var z: Dictionary = s.pers[p]
	var b := "P%d" % p
	var sq: String = z.sq
	var r := []
	var n: int = z.mano.size()
	if not "muovi" in z.us:
		for d in arrivi(b):
			r.append({"t": "muovi", "b": b, "c": d})
	if not "combatti" in z.us and not z.nas:
		for x in _bersagli(b):
			r.append({"t": "combatti", "b": b, "x": x})
	if sq == "D" and not "indaga" in z.us and indagabile(z.c):
		r.append({"t": "indaga", "b": b, "c": z.c})
	if not "pianifica" in z.us:
		r.append({"t": "pianifica", "b": b})
	# carte Risorse
	if not pieno(p):
		if not (s.mazzo.is_empty() and s.scarti.is_empty()):
			r.append({"t": "pesca"})
		for k in s.pian[sq]:
			r.append({"t": "prendi", "k": k})
	for k in z.mano:
		match colore_carta(k):
			"V":
				if not "carrozza" in z.us:
					for c in vicine(b):
						r.append({"t": "gioca", "k": k, "f": "carrozza", "c": c})
			"P":
				if not "supporto" in z.us:
					if sq == "D":
						for c in VIC[z.c]:
							if indagabile(c):
								r.append({"t": "gioca", "k": k, "f": "supporto", "c": c})
					else:
						for x in in_gioco("S"):
							for c in vicine(x):
								r.append({"t": "gioca", "k": k, "f": "supporto", "x": x, "c": c})
			"G":
				if not "agenti" in z.us:
					for x in in_gioco("A"):
						for c in vicine(x):
							r.append({"t": "gioca", "k": k, "f": "agenti", "x": x, "c": c})
		if not "citta" in z.us and puo_entrare("A" if sq == "D" else "S", k):
			r.append({"t": "gioca", "k": k, "f": "citta", "c": k})
		if rf("esp") and not "recluta" in z.us and colore_carta(k) == ("G" if sq == "D" else "P"):
			for x in in_gioco("A" if sq == "D" else "S"):
				if not esperto(x):
					r.append({"t": "gioca", "k": k, "f": "recluta", "x": x})
	if ferite(p) > 0 and not "cura" in z.us:
		r.append({"t": "cura"})
	# Indizi
	if sq == "D" and rf("ind"):
		if not "indizio" in z.us and not s.ind.disp.is_empty():
			r.append({"t": "indizio"})
		if not "trova" in z.us:
			for x in s.ind.map:
				if x.c == z.c and basta(z.mano, costo_indizio(x)):
					r.append({"t": "trova", "id": x.id})
	# Colpi
	if not s.colpo.is_empty():
		var f: int = s.colpo.pf if sq == "C" else s.colpo.nf
		if f < 2 and not "piano" in z.us and (s.colpo.piani if sq == "C" else s.colpo.info)[f] == z.c and basta(z.mano, costo_piano(sq)):
			r.append({"t": "piano"})
		if sq == "C" and z.nas and not "colpo" in z.us and z.c in luoghi_colpo() and basta(z.mano, costo_colpo()):
			r.append({"t": "colpo"})
	# Azioni Speciali
	if not "spesca" in z.us and s.pian[sq].size() >= costo_speciale(sq) and not (s.spec[sq].m.is_empty() and s.spec[sq].s.is_empty()):
		r.append({"t": "spesca"})
	if not "speciale" in z.us:
		for k in s.spec[sq].h:
			if _giocabile(k, p):
				r.append({"t": "speciale", "k": k})
	if not "pers" in z.us and _puo_pers(p):
		r.append({"t": "pers"})
	# furto e Bombe
	if sq == "C" and not sherlock() and z.nas and not "ruba" in z.us:
		for t in s.tes:
			if t.c == z.c and basta(z.mano, costo(t)):
				r.append({"t": "ruba", "id": t.id})
	if sherlock() and sq == "C" and not "bomba" in z.us:
		if s.bomba != "":
			r.append({"t": "bomba", "m": "esplodi", "c": s.bomba})
		elif z.nas and z.c in z.mano and n >= 1 + s.luc:
			r.append({"t": "bomba", "m": "piazza", "c": z.c})
	return r

func costo_indizio(x: Dictionary) -> Dictionary:
	var q: Dictionary = INDIZI[x.id].duplicate()
	q["x"] = in_gioco("S").filter(func(b): return dist(pezzo(b).c, x.c) <= 1).size()
	return q

func costo_speciale(sq: String) -> int:
	return 2 if sq == "C" or sherlock() else 3

func _giocabile(k: String, p: int) -> bool:
	var z: Dictionary = s.pers[p]
	if Dati.SPECIALI[k][2] == 1 and z.nas:
		return false
	match k:
		"c50", "s34":
			return z.mano.any(func(x): return x != z.c)
		"c51":
			return not in_gioco("A").is_empty()
		"c86", "s35":
			return not "muovi" in z.us
		"c87":
			var q := compagno(p)
			return q >= 0 and s.pers[q].c != z.c
		"d45", "s26":
			return nascosti().any(func(i): return segnalini(i).size() > 1)
		"d46", "d47", "d48", "d49", "d85", "s30", "s31", "s32":
			return not nascosti().is_empty()
		"s28":
			return not nascosti().is_empty() and not in_gioco("A").is_empty()
		"s29":
			return not nascosti().is_empty() and not in_gioco("S").is_empty()
		"d84":
			return not in_gioco("A").is_empty()
		"s38":
			return not in_gioco("A").is_empty() and not in_gioco("S").is_empty()
		"s39":
			return not in_gioco("A").is_empty()
	return true

func _puo_pers(p: int) -> bool:
	var z: Dictionary = s.pers[p]
	var ha := func(col): return z.mano.any(func(k): return colore_carta(k) == col)
	match z.id:
		"zack":
			return ha.call("G") and not in_gioco("A").is_empty()
		"sofia":
			return not pieno(p) and not s.scarti.is_empty()
		"naira":
			var q := compagno(p)
			if in_due():
				return false   # la mano è già in comune
			return q >= 0 and ((z.mano.size() > 0 and not pieno(q)) or (not pieno(p) and s.pers[q].mano.size() > 0))
		"zoltan":
			return z.mano.size() > 0 and s.pian.C.size() + s.pian.D.size() > 0
		"eva":
			return ha.call("P")
		"dimitriy":
			return not in_gioco("S").is_empty()
		"sherlock":
			return z.mano.size() > 0 and nascosti().any(func(i): return segnalini(i).size() > 1)
		"watson":
			return ha.call("V") and not _bersagli("P%d" % p).is_empty()
		"mycroft":
			return _riserva("A") >= 0 and z.mano.any(func(k): return puo_entrare("A", k))
		"lestrade":
			return z.mano.size() > 0
		"irene":
			return not pieno(p) and s.pian["D" if z.sq == "C" else "C"].size() > 0
		"moriarty":
			return ha.call("P")
		# i personaggi di Darkness of Dracula nel gioco base (Quincey e Harker agiscono durante i combattimenti)
		"helsing":
			return ha.call("V") and compagno(p) >= 0
		"seward":
			return not _medico(p).is_empty()
		"mina":
			return z.mano.size() >= 2 and not nascosti().is_empty()
		"holmwood":
			return z.mano.size() > 0
		"dracula":
			return z.mano.size() > 0 and not "muovi" in z.us
	return false

func _medico(p: int) -> Array:
	var r := []
	var q := compagno(p)
	if q >= 0 and s.pers[q].c == s.pers[p].c and not pieno(q):
		r.append({"t": "dec", "q": q})
	if in_gioco("A").any(func(b): return pezzo(b).c == s.pers[p].c):
		r.append({"t": "dec", "m": "pianifica"})
	return r

# ------------------------------------------------------------------ esecuzione
func valida(o: Dictionary) -> bool:
	return opzioni().has(o)

func esegui(o: Dictionary) -> void:
	s.n += 1
	if not s.dec.is_empty():
		_esegui_dec(s.dec[0], o)
		_avanza()
		return
	if o.t == "attiva":
		s.attivo = o.e
		if o.e[0] == "P" and s.pers[int(o.e.substr(1))].sq == "C":
			s.sab = ""
		if o.e[0] == "P" and pezzo(o.e).sdr:
			pezzo(o.e).sdr = false
			_scrivi("%s si rialza e salta il Turno." % nome(o.e))
			_fine_turno()
		_avanza()
		return
	if o.t == "fine":
		_fine_turno()
		_avanza()
		return
	if o.t == "cambia":
		s.attivo = o.e
		s.camb = true
		return
	s.camb = false
	if o.t == "chiama":
		# non è un'Azione: la pedina entra e può fare subito il suo Turno
		s.pian[s.fase].erase(o.k)
		s.scarti.append(o.k)
		var t := "A" if s.fase == "D" else "S"
		var i := _riserva(t)
		(s.ag if t == "A" else s.sc)[i].us = []
		(s.ag if t == "A" else s.sc)[i].un = 0
		_metti(t, o.k)
		_avanza()
		return
	var b: String = o.get("b", s.attivo)
	var z := pezzo(b)
	var p := int(b.substr(1)) if b[0] == "P" else -1
	var chiave: String = o.t
	if o.t == "gioca":
		chiave = o.f
	z.us.append(chiave)
	z.un += 1
	match o.t:
		"muovi":
			_muovi(b, o.c, bool(o.get("sco", false)))
		"combatti":
			_combatti(b, o.x)
		"indaga":
			_indaga(o.c, nome(b))
		"pianifica":
			_pianifica(squadra(b))
			_scrivi("%s pianifica." % _mai(nome(b)))
		"pesca":
			pesca(p)
			_scrivi("%s pesca una carta Risorse." % nomep(p))
		"prendi":
			s.pian[z.sq].erase(o.k)
			z.mano.append(o.k)
			_scrivi("%s prende %s dalla Pianificazione." % [nomep(p), _carta(o.k)])
		"gioca":
			_gioca(p, o)
		"spesca":
			_dec_prima({"k": "scartapian", "sq": z.sq, "n": costo_speciale(z.sq), "poi": "speciale"})
		"speciale":
			s.spec[z.sq].h.erase(o.k)
			s.spec[z.sq].s.append(o.k)
			_scrivi("%s gioca «%s»." % [nomep(p), Dati.SPECIALI[o.k][0]])
			eventi.append({"t": "speciale", "k": o.k})
			_speciale(p, o.k)
		"pers":
			_scrivi("%s usa «%s»." % [nomep(p), Dati.PERS[z.id][3]])
			_azione_pers(p)
		"blocco":
			if s.blocchi.size() < 5:
				_blocca(z.c, o.c)
			else:
				_dec_prima({"k": "sblocca", "sq": "D", "da": z.c, "a": o.c})
		"spostaind":
			for x in s.ind.map:
				if x.id == o.id:
					x.c = o.c
			_scrivi("%s sposta un Indizio a %s." % [_mai(nome(b)), nome_citta(o.c)])
			eventi.append({"t": "indizio", "c": o.c, "e": "mosso"})
		"promuovi":
			s.pian[squadra(b)].erase(o.k)
			s.scarti.append(o.k)
			_promuovi(b)
		"cura":
			s.pers[_capo_mano(p)].fer -= 1
			_scrivi("%s si cura una Ferita." % nomep(p))
			eventi.append({"t": "cura", "b": b, "c": z.c})
		"indizio":
			var a: String = _mescola(Dati.AREE.keys())[0]
			_scrivi("%s segue una pista nell'%s: i Criminali scelgono dov'è l'Indizio." % [nomep(p), Dati.AREE[a]])
			_dec_prima({"k": "indizio", "sq": "C", "a": a, "id": s.ind.disp.pop_back()})
		"trova":
			for x in s.ind.map:
				if x.id == o.id:
					_paga(p, costo_indizio(x), {"k": "trova", "id": o.id})
		"piano":
			_paga(p, costo_piano(z.sq), {"k": "piano"})
		"colpo":
			_paga(p, costo_colpo(), {"k": "colpo"})
		"ruba":
			for t in s.tes:
				if t.id == o.id:
					_paga(p, costo(t), {"k": "ruba", "id": o.id})
		"bomba":
			if o.m == "piazza":
				_paga(p, {"V": 0, "G": 0, "P": 0, "x": s.luc, "no": o.c}, {"k": "piazza", "c": o.c})
			else:
				_esplodi()
	_avanza()

func _blocca(a: String, b: String) -> void:
	s.blocchi.append(strada(a, b))
	_scrivi("Un Posto di Blocco chiude la strada fra %s e %s." % [nome_citta(a), nome_citta(b)])
	eventi.append({"t": "blocco", "c": a, "d": b})

func _promuovi(b: String) -> void:
	_scrivi("%s diventa un Esperto." % _mai(nome(b)))
	pezzo(b)["esp"] = true
	eventi.append({"t": "esperto", "b": b, "c": pezzo(b).c})

func _carta(k: String) -> String:
	return "%s di %s" % [NOME_RIS[colore_carta(k)], nome_citta(k)]

func _muovi(b: String, c: String, scoperto := false, modo := "") -> void:
	var z := pezzo(b)
	var q: Dictionary = arrivi(b, modo == "auto", modo == "fumo")[c]
	if not (b[0] == "P" and z.sq == "C"):
		_scrivi("%s va da %s a %s." % [_mai(nome(b)), nome_citta(z.c), nome_citta(c)])
		_sposta(b, c, q.v)
		return
	var i := int(b.substr(1))
	if scoperto:
		_scrivi("%s va da %s a %s, restando In Fuga." % [nomep(i), nome_citta(z.c), nome_citta(c)])
		_sposta(b, c, q.v)
		return
	var era: bool = z.nas
	var partiva: String = z.c
	if not era:
		eventi.append({"t": "nasconde", "b": b, "c": z.c})
	z.nas = true
	_sposta(b, c, q.v)
	_cred_muovi(i, null if modo == "fumo" else q.a, modo == "auto")
	if solo():
		_segna_mossa(i, partiva, era, q.a, modo == "auto", modo == "fumo")
	for x in q.a:
		if "|" in x:
			s.blocchi.erase(x)   # dopo l'Avvistamento il Posto di Blocco si toglie
		elif not x in s.avv:
			s.avv.append(x)
	var t: String = ("%s si muove di nascosto" if era else "%s fa perdere le sue tracce e si nasconde") % nomep(i)
	if modo == "fumo":
		t += " nel fumo"
	elif not q.a.is_empty():
		t += ": Avvistamento a " + _lista(q.a.map(func(x): return nome_luogo(x)))
		eventi.append({"t": "avvistamento", "l": q.a})
	_scrivi(t + ".")
	eventi.append({"t": "mossa_segreta", "p": i})

func _gioca(p: int, o: Dictionary) -> void:
	var z: Dictionary = s.pers[p]
	_scarta(p, o.k)
	eventi.append({"t": "carta", "p": p, "k": o.k})
	match o.f:
		"carrozza":
			if z.sq == "C" and z.nas:
				_scrivi("%s prende una Carrozza e cambia Città di nascosto." % nomep(p))
				_sposta("P%d" % p, o.c)
				_cred_passo(p)
				if solo() and not s.seg.get(str(p), []).is_empty():
					var l: Array = s.seg[str(p)].duplicate()
					for c in s.seg[str(p)]:
						l.append_array(VIC[c].keys())
					_segna(p, l)
				eventi.append({"t": "mossa_segreta", "p": p})
			else:
				_scrivi("%s va in Carrozza a %s." % [nomep(p), nome_citta(o.c)])
				_sposta("P%d" % p, o.c)
		"supporto":
			if z.sq == "D":
				_indaga(o.c, "%s, con una carta Supporto," % nomep(p))
			else:
				_scrivi("%s manda %s a %s." % [nomep(p), nome(o.x), nome_citta(o.c)])
				_sposta(o.x, o.c)
		"agenti":
			_scrivi("%s sposta %s a %s." % [nomep(p), nome(o.x), nome_citta(o.c)])
			_sposta(o.x, o.c)
		"citta":
			_metti("A" if z.sq == "D" else "S", o.k)
		"recluta":
			_promuovi(o.x)

func _esplodi() -> void:
	var c: String = s.bomba
	s.bomba = ""
	s.luc = 3
	s.bcred = {}
	s.scarti.append(c)
	s.esplose.append(c)
	_scrivi("ESPLOSIONE a %s! L'%s è in Tensione." % [nome_citta(c), Dati.AREE[area(c)]])
	eventi.append({"t": "esplosione", "c": c})
	if not area(c) in s.tens:
		s.tens.append(area(c))
	for b in pedine("D") + pedine("C"):
		if pezzo(b).c == c:
			_colpisci(b)
	if s.tens.size() >= 3 and s.vince == "":
		_fine("C", "Tre Aree in Tensione: il piano di Moriarty è riuscito!")

func _azione_pers(p: int) -> void:
	var z: Dictionary = s.pers[p]
	var sq: String = z.sq
	match z.id:
		"zack":
			_dec_prima({"k": "muovi1", "sq": sq, "p": p, "l": in_gioco("A"), "n": 2})
			_paga(p, {"V": 0, "G": 1, "P": 0, "x": 0}, {"k": ""})
		"sofia":
			z.mano.append(s.scarti.pop_back())
		"naira":
			_dec_prima({"k": "posta", "sq": sq, "p": p})
		"zoltan":
			_dec_prima({"k": "scambio", "sq": sq, "p": p, "l": [p], "pian": ["C", "D"], "n": 5})
		"eva":
			_dec_prima({"k": "indaga2", "sq": sq, "p": p, "l": VIC[z.c].keys(), "n": 2})
			_paga(p, {"V": 0, "G": 0, "P": 1, "x": 0}, {"k": ""})
		"dimitriy":
			_dec_prima({"k": "sacrifica", "sq": sq, "p": p})
		"sherlock":
			_dec_prima({"k": "deduzione", "sq": sq, "p": p})
			_paga(p, {"V": 0, "G": 0, "P": 0, "x": 1}, {"k": ""})
		"watson":
			_dec_prima({"k": "spara", "sq": sq, "p": p})
			_paga(p, {"V": 1, "G": 0, "P": 0, "x": 0}, {"k": ""})
		"mycroft":
			_dec_prima({"k": "spie", "sq": sq, "p": p})
		"lestrade":
			_dec_prima({"k": "acaso", "sq": sq, "p": p})
		"irene":
			_dec_prima({"k": "prendipian", "sq": sq, "p": p, "l": [p], "da": "D" if sq == "C" else "C"})
		"moriarty":
			_dec_prima({"k": "muovi1", "sq": sq, "p": p, "l": di_squadra("D").map(func(x): return "P%d" % x), "n": 1})
			_paga(p, {"V": 0, "G": 0, "P": 1, "x": 0}, {"k": ""})
		"helsing":
			_dec_prima({"k": "muovi1", "sq": sq, "p": p, "l": ["P%d" % compagno(p)], "n": 1})
			_paga(p, {"V": 1, "G": 0, "P": 0, "x": 0}, {"k": ""})
		"seward":
			_dec_prima({"k": "medico", "sq": sq, "p": p})
		"mina":
			_dec_prima({"k": "quale", "sq": sq, "p": p, "poi": "mina"})
			_paga(p, {"V": 0, "G": 0, "P": 0, "x": 2}, {"k": ""})
		"holmwood":
			_dec_prima({"k": "risorse", "sq": sq, "p": p, "n": 2})
			_paga(p, {"V": 0, "G": 0, "P": 0, "x": 1}, {"k": ""})
		"dracula":
			z.us.append("muovi")
			_dec_prima({"k": "corri", "sq": sq, "p": p, "modo": "fumo"})
			_paga(p, {"V": 0, "G": 0, "P": 0, "x": 1}, {"k": ""})

func _speciale(p: int, k: String) -> void:
	var z: Dictionary = s.pers[p]
	var sq: String = z.sq
	var b := "P%d" % p
	match k:
		"c50", "s34":
			_dec_prima({"k": "mongolfiera", "sq": sq, "p": p})
		"c51":
			_dec_prima({"k": "divisa", "sq": sq, "p": p})
		"c52":
			_dec_prima({"k": "vai", "sq": sq, "p": p, "l": AREA_CITTA[area(z.c)].filter(func(c): return c != z.c)})
		"c53":
			_dec_prima({"k": "corri", "sq": sq, "p": p, "modo": ""})
		"c86":
			z.us.append("muovi")
			_dec_prima({"k": "corri", "sq": sq, "p": p, "modo": "fumo"})
		"s35":
			z.us.append("muovi")
			_dec_prima({"k": "corri", "sq": sq, "p": p, "modo": "auto"})
		"c54":
			_dec_prima({"k": "allarme", "sq": sq, "p": p})
		"c87":
			var q := compagno(p)
			var c: String = s.pers[q].c
			_scrivi("%s raggiunge %s a %s." % [nomep(p), nomep(q), nome_citta(c)])
			_sposta(b, c)
			if s.pers[q].nas:
				_cred_filtra(q, func(_a, x): return x == c)
		"d45", "s26":
			_false_piste()
		"d46":
			_dec_prima({"k": "quale", "sq": sq, "p": p, "poi": "d46"})
		"d48", "d85":
			_dec_prima({"k": "quale", "sq": sq, "p": p, "poi": k})
		"s28", "s29", "s30":
			_dichiara(0, k)
		"d47":
			_dec_prima({"k": "quarea", "sq": sq, "p": p})
		"d49":
			_area_si_no(area(z.c))
		"d84":
			_dec_prima({"k": "brillante", "sq": sq, "p": p})
		"s27":
			for c in AREA_CITTA[area(z.c)]:
				if s.vince == "":
					_indaga(c, "un ragazzo di Baker Street")
		"s31":
			var l: Array = _mescola(dove(0).keys().filter(func(c): return c != z_c(0))).slice(0, 6)
			l.append(z_c(0))
			_cred_filtra(0, func(_a, x): return x in l)
			l.sort()
			_scrivi("Moriarty è in una di queste Città: %s." % _lista(l.map(func(c): return nome_citta(c))))
		"s32":
			_dec_prima({"k": "pantofola", "sq": "C", "p": 0})
		"s33":
			_dec_prima({"k": "trappola", "sq": sq, "p": p})
		"s36":
			s.sab = area(z.c)
			_scrivi("Sabotaggio nell'%s: gli avversari non possono uscirne." % Dati.AREE[s.sab])
		"s37":
			var l := pedine("D")
			l.reverse()
			for x in l:
				_dec_prima({"k": "spingi", "sq": sq, "p": p, "b": x})
		"s38":
			_dec_prima({"k": "controspia", "sq": sq, "p": p})
		"s39":
			_dec_prima({"k": "corrotti", "sq": sq, "p": p, "l": in_gioco("A").slice(0, 2).map(func(x): return {"b": x, "us": []})})

func z_c(i: int) -> String:
	return s.pers[i].c

## «Eliminare le false piste» e «Violino»: via metà (per eccesso) dei segnalini ?, scelti fra quelli falsi
func _false_piste() -> void:
	var tot := 0
	var falsi := []
	for i in nascosti():
		var l := segnalini(i)
		tot += l.size()
		for c in l:
			if c != s.pers[i].c:
				falsi.append([i, c])
	var via := _mescola(falsi).slice(0, (tot + 1) / 2)
	for i in nascosti():
		var fuori := via.filter(func(x): return x[0] == i).map(func(x): return x[1])
		if not fuori.is_empty():
			_cred_filtra(i, func(_a, b): return not b in fuori)
	_scrivi("I Criminali tolgono %d segnalini falsi dalla mappa." % via.size())

func _area_si_no(a: String) -> void:
	var si := di_squadra("C").any(func(i): return area(s.pers[i].c) == a)
	_scrivi("«C'è uno di voi nell'%s?» I Criminali rispondono: %s." % [Dati.AREE[a], "sì" if si else "no"])
	eventi.append({"t": "risposta", "si": si, "a": a})
	if not si:
		for i in nascosti():
			_cred_filtra(i, func(_a, b): return area(b) != a)
		return
	if di_squadra("C").any(func(i): return not s.pers[i].nas and area(s.pers[i].c) == a):
		return
	# se solo uno dei nascosti può essere lì, è lui
	var poss := nascosti().filter(func(i): return dove(i).keys().any(func(c): return area(c) == a))
	if poss.size() == 1:
		_cred_filtra(poss[0], func(_a, b): return area(b) == a)

func _dichiara(i: int, k: String) -> void:
	var pezzi: Array
	match k:
		"s28":
			pezzi = in_gioco("A")
		"s29":
			pezzi = in_gioco("S")
		"s30":
			pezzi = di_squadra("D").map(func(x): return "P%d" % x)
		_:
			pezzi = pedine("D")
	var c: String = s.pers[i].c
	if k.begins_with("mina"):
		var mia := area(s.pers[int(k.substr(4))].c)
		_scrivi("%s sente %s: «%s nella tua Area»." % [nomep(int(k.substr(4))), nomep(i), "Sono" if area(c) == mia else "Non sono"])
		eventi.append({"t": "risposta", "si": area(c) == mia, "a": mia})
		_cred_filtra(i, func(_a, x): return (area(x) == mia) == (area(c) == mia))
		return
	if k == "d85":
		var vicini := func(x: String) -> Array:
			var dm := 99
			for b in pezzi:
				dm = mini(dm, dist(x, pezzo(b).c))
			return pezzi.filter(func(b): return dist(x, pezzo(b).c) == dm)
		var l: Array = vicini.call(c)
		_scrivi("%s: «Il più vicino a me è %s»." % [nomep(i), _lista(l.map(func(b): return "%s (%s)" % [nome(b), nome_citta(pezzo(b).c)]))])
		_cred_filtra(i, func(_a, x): return vicini.call(x) == l)
		return
	var stessa := func(x: String) -> Array: return pezzi.filter(func(b): return area(pezzo(b).c) == area(x))
	var l: Array = stessa.call(c)
	if l.is_empty():
		_scrivi("%s: «Non sono nell'Area di nessuno di loro»." % nomep(i))
	else:
		_scrivi("%s: «Sono nella stessa Area di %s»." % [nomep(i), _lista(l.map(func(b): return "%s (%s)" % [nome(b), nome_citta(pezzo(b).c)]))])
	eventi.append({"t": "risposta", "si": not l.is_empty()})
	_cred_filtra(i, func(_a, x): return stessa.call(x) == l)

# ------------------------------------------------------------------ decisioni in sospeso
## decisioni senza scelta: si risolvono da sole (restituisce true se l'ha fatto)
func _auto(d: Dictionary) -> bool:
	match d.k:
		"inizio":
			s.dec.pop_front()
			if sherlock():
				_dopo_preparazione()
			else:
				if s.colpo.is_empty():
					_dec({"k": "tesoro", "sq": "C"})
					_dec({"k": "tesoro", "sq": "C"})
				_dec({"k": "nascondi", "sq": "C", "p": di_squadra("C").filter(func(i): return s.pers[i].c == "")[0]})
			return true
		"paga":
			var q: Dictionary = d.q
			var mano := _mano_paga(d)
			if totale(q) == 0:
				s.dec.pop_front()
				_dopo_pagato(d)
				return true
			if mano.size() == totale(q):
				for k in mano:
					_scarta(d.p, k)
				s.dec.pop_front()
				_dopo_pagato(d)
				return true
			return false
		"scartapian":
			if d.n <= 0 or s.pian[d.sq].is_empty():
				s.dec.pop_front()
				if d.get("poi", "") == "speciale":
					_pesca_speciale(d.sq)
				return true
			if not d.get("ultima", false) and s.pian[d.sq].size() <= d.n:
				for k in s.pian[d.sq].duplicate():
					s.pian[d.sq].erase(k)
					s.scarti.append(k)
				d.n = 0
				return true
			return false
		"sgattaiola", "agente", "ronda":
			return false
		"esito":
			s.dec.pop_front()
			_esito(d)
			return true
		"finesolo":
			s.dec.pop_front()
			s.seg = {}
			for p in nascosti():
				# senza più segnalini gli Agenti non ricordano niente
				s.cred[str(p)] = {}
				for c in NOMI:
					s.cred[str(p)]["|" + c] = 1.0 / NOMI.size()
			_scrivi("La Fase degli Agenti è finita: si tolgono tutti i segnalini ?.")
			return true
	var o := _opz_dec(d)
	if o.is_empty() or (o.size() == 1 and o[0].get("no", false)):
		s.dec.pop_front()
		return true
	if o.size() == 1 and d.k in ["tesoro", "quale", "spara", "lucchetto", "sacrifica", "brillante", "chipesca", "medico", "via"]:
		_esegui_dec(d, o[0])
		return true
	return false

func _mano_paga(d: Dictionary) -> Array:
	# la carta della Città della Bomba non si può usare per pagare i Lucchetti
	return s.pers[d.p].mano.filter(func(k): return k != d.q.get("no", ""))

func _opz_dec(d: Dictionary) -> Array:
	var r := []
	var no := {"t": "dec", "no": true}
	match d.k:
		"posiziona":
			for c in AREA_CITTA[d.a]:
				r.append({"t": "dec", "c": c})
		"agente", "ronda":
			r.append({"t": "dec", "ok": true})
		"indizio":
			for c in AREA_CITTA[d.a]:
				r.append({"t": "dec", "c": c})
		"sblocca":
			for x in s.blocchi:
				r.append({"t": "dec", "x": x})
		"via":
			for b in in_gioco("A"):
				r.append({"t": "dec", "b": b, "c": pezzo(b).c})
			if _riserva("A") >= 0:
				r.append({"t": "dec", "b": "A%d" % _riserva("A"), "c": ""})
		"castello":
			for c in CASTELLI:
				if not c in s.colpo.visti:
					r.append({"t": "dec", "c": c})
		"guardia":
			for c in CASTELLI:
				r.append({"t": "dec", "c": c})
		"treno":
			for n in [1, 2, 3]:
				if s.colpo.pos + n <= 2 * (ORIENT.size() - 1):
					r.append({"t": "dec", "n": n, "pos": s.colpo.pos + n})
		"medico":
			r = _medico(d.p)
		"risorse":
			if d.n > 0:
				r.append({"t": "dec", "m": "pianifica"})
				if not pieno(d.p):
					for k in s.pian[d.sq]:
						r.append({"t": "dec", "m": "prendi", "k": k, "pian": d.sq})
				r.append(no)
		"ritira", "allerta":
			for k in s.pers[d.p].mano:
				r.append({"t": "dec", "k": k})
			r.append(no)
		"chiparte":
			for i in di_squadra("C"):
				for c in AREA_CITTA[d.a]:
					r.append({"t": "dec", "q": i, "c": c})
		"tesoro":
			for id in s.tdisp:
				r.append({"t": "dec", "id": id})
		"nascondi":
			for c in partenze():
				r.append({"t": "dec", "c": c})
		"lucchetto":
			for t in s.tes:
				if t.l > 0:
					r.append({"t": "dec", "id": t.id})
		"cambiatesoro":
			if not s.cdisp.is_empty():
				for t in s.tes:
					r.append({"t": "dec", "id": t.id})
			r.append(no)
		"scarta":
			for k in s.pers[d.p].mano:
				r.append({"t": "dec", "k": k})
		"paga":
			var mano := _mano_paga(d)
			for k in mano:
				var q2: Dictionary = d.q.duplicate()
				var m2 := mano.duplicate()
				m2.erase(k)
				var col := colore_carta(k)
				if q2[col] > 0:
					q2[col] -= 1
				elif q2.x > 0:
					q2.x -= 1
				else:
					continue
				if basta(m2, q2):
					r.append({"t": "dec", "k": k})
		"minaccia", "spingi":
			for c in vicine(d.b):
				r.append({"t": "dec", "b": d.b, "c": c})
		"scartapian":
			var l: Array = s.pian[d.sq]
			if d.get("ultima", false):
				l = l.slice(0, -1)
			for k in l:
				r.append({"t": "dec", "k": k, "pian": d.sq})
		"muovi1":
			if d.n > 0:
				for b in d.l:
					if pezzo(b).c == "":
						continue
					if d.get("rete", false):
						var visti := {}
						for x in pedine("D"):
							if x != b and pezzo(x).c != pezzo(b).c and not visti.has(pezzo(x).c) and not _bloccato(b, [pezzo(b).c, pezzo(x).c]):
								visti[pezzo(x).c] = true
								r.append({"t": "dec", "b": b, "c": pezzo(x).c})
					else:
						for c in vicine(b):
							r.append({"t": "dec", "b": b, "c": c})
			if not r.is_empty():
				r.append(no)
		"prendipian":
			for p in d.l:
				if not pieno(p):
					for k in s.pian[d.da]:
						r.append({"t": "dec", "q": p, "k": k, "pian": d.da})
		"scambio":
			var ci := false
			for q in d.pian:
				if not s.pian[q].is_empty():
					ci = true
			if ci and d.n > 0:
				for p in d.l:
					for k in s.pers[p].mano:
						r.append({"t": "dec", "q": p, "k": k})
				r.append(no)
		"scambio2":
			for q in d.pian:
				for k in s.pian[q]:
					r.append({"t": "dec", "k": k, "pian": q})
		"chipesca":
			for p in d.l:
				if not pieno(p):
					r.append({"t": "dec", "q": p})
		"passa":
			var det := di_squadra("D")
			for i in 2:
				var a: int = det[i]
				var b: int = det[1 - i]
				if not pieno(b):
					for k in s.pers[a].mano:
						if not k in d.get("gia", []):
							r.append({"t": "dec", "q": a, "k": k})
			if not r.is_empty():
				r.append(no)
		"distribuisci":
			for k in s.pian[d.sq]:
				for p in di_squadra(d.sq):
					if not pieno(p):
						r.append({"t": "dec", "q": p, "k": k, "pian": d.sq})
			if not r.is_empty():
				r.append(no)
		"sgattaiola":
			for c in VIC[s.pers[0].c]:
				r.append({"t": "dec", "b": "P0", "c": c})
			r.append(no)
		"posta":
			var q := compagno(d.p)
			if not pieno(q):
				for k in s.pers[d.p].mano:
					r.append({"t": "dec", "q": d.p, "k": k})
			if not pieno(d.p):
				for k in s.pers[q].mano:
					r.append({"t": "dec", "q": q, "k": k})
		"indaga2":
			if d.n > 0:
				for c in d.l:
					r.append({"t": "dec", "c": c})
		"sacrifica":
			for b in in_gioco("S"):
				r.append({"t": "dec", "b": b, "c": pezzo(b).c})
		"deduzione":
			for i in nascosti():
				if segnalini(i).size() > 1:
					r.append({"t": "dec", "q": i})
		"spara":
			for b in _bersagli("P%d" % d.p):
				r.append({"t": "dec", "b": b, "c": pezzo(b).c})
		"spie":
			for k in s.pers[d.p].mano:
				if puo_entrare("A", k):
					for c in AREA_CITTA[area(k)]:
						r.append({"t": "dec", "k": k, "c": c})
		"acaso":
			for k in s.pers[d.p].mano:
				r.append({"t": "dec", "k": k, "c": k})
		"mongolfiera":
			for k in s.pers[d.p].mano:
				if k != s.pers[d.p].c:
					r.append({"t": "dec", "k": k, "c": k})
		"divisa", "brillante":
			for b in in_gioco("A"):
				r.append({"t": "dec", "b": b, "c": pezzo(b).c})
		"vai":
			for c in d.l:
				r.append({"t": "dec", "c": c})
		"corri":
			for c in arrivi("P%d" % d.p, d.modo == "auto", d.modo == "fumo"):
				r.append({"t": "dec", "c": c})
		"allarme":
			for c in NOMI:
				r.append({"t": "dec", "c": c})
		"quale":
			for i in nascosti():
				r.append({"t": "dec", "q": i})
		"dichiara":
			for c in VIC[s.pers[d.p].c]:
				r.append({"t": "dec", "c": c})
		"quarea":
			for a in Dati.AREE:
				r.append({"t": "dec", "a": a})
		"pantofola":
			for a in Dati.AREE:
				if a != area(s.pers[0].c):
					r.append({"t": "dec", "a": a})
		"trappola":
			for b in pedine("D"):
				r.append({"t": "dec", "b": b, "c": pezzo(b).c})
		"controspia":
			var a := in_gioco("A")
			var sc := in_gioco("S")
			if a.size() >= 2 and sc.size() >= 2:
				for i in a.size():
					for j in a.size():
						if i != j:
							r.append({"t": "dec", "l": [[a[i], sc[0]], [a[j], sc[1]]]})
			else:
				for x in a:
					for y in sc:
						r.append({"t": "dec", "l": [[x, y]]})
		"corrotti":
			for q in d.l:
				var b: String = q.b
				if pezzo(b).c == "" or q.us.size() >= 2:
					continue
				if not "muovi" in q.us:
					for c in arrivi(b):
						r.append({"t": "dec", "m": "muovi", "b": b, "c": c})
				if not "combatti" in q.us:
					for x in pedine("D"):
						if x != b and pezzo(x).c == pezzo(b).c:
							r.append({"t": "dec", "m": "combatti", "b": b, "x": x})
				if not "pianifica" in q.us:
					r.append({"t": "dec", "m": "pianifica", "b": b})
			if not r.is_empty():
				r.append(no)
	return r

func _esegui_dec(d: Dictionary, o: Dictionary) -> void:
	s.dec.pop_front()
	var no: bool = o.get("no", false)
	match d.k:
		"posiziona":
			_piazza(d.b, o.c)
		"agente":
			_agente(d)
		"ronda":
			var a: String = _mescola(Dati.AREE.keys())[0]
			var l := in_gioco("A").filter(func(b): return area(pezzo(b).c) == a)
			_scrivi("Ultima ronda nell'%s: %s." % [Dati.AREE[a], "nessun Agente da riattivare" if l.is_empty() else "si riattiva %s" % _lista(l.map(func(b): return nome(b)))])
			eventi.append({"t": "aree", "l": [a]})
			l.reverse()
			for b in l:
				_dec_prima({"k": "agente", "sq": "D", "i": int(b.substr(1))})
		"indizio":
			s.ind.map.append({"id": d.id, "c": o.c})
			_scrivi("C'è un Indizio a %s." % nome_citta(o.c))
			eventi.append({"t": "indizio", "c": o.c, "e": "nuovo"})
		"sblocca":
			s.blocchi.erase(o.x)
			_blocca(d.da, d.a)
		"via":
			if o.c != "":
				eventi.append({"t": "eliminato", "b": o.b, "c": o.c})
			pezzo(o.b).c = ""
			pezzo(o.b)["via"] = true
			_scrivi("%s esce dal gioco per il resto della partita." % _mai(nome(o.b)))
		"castello":
			s.colpo.visti.append(o.c)
			_scrivi("I Criminali spiano il castello di %s." % nome_citta(o.c))
			eventi.append({"t": "castello", "c": o.c})
		"guardia":
			s.colpo.gcast[o.c] = int(s.colpo.gcast.get(o.c, 0)) + 1
			_scrivi("I Detective mettono una Guardia al castello di %s." % nome_citta(o.c))
			eventi.append({"t": "guardia", "c": o.c})
		"treno":
			s.colpo.pos = int(o.pos)
			var t := treno()
			_scrivi("L'Orient Express %s." % (("arriva a " + nome_citta(t[0])) if t.size() == 1 else "viaggia fra %s e %s" % [nome_citta(t[0]), nome_citta(t[1])]))
			eventi.append({"t": "treno", "c": t[0]})
			if s.colpo.pos >= 2 * (ORIENT.size() - 1):
				_fine("D", "L'Orient Express è arrivato a Parigi con i suoi lingotti: i Criminali hanno perso!")
		"medico":
			if o.has("q"):
				var f := pesca(int(o.q), 2)
				_scrivi("%s cura %s: pesca %d carte." % [nomep(d.p), nomep(int(o.q)), f])
			else:
				_scrivi("%s fa pianificare gli Agenti." % nomep(d.p))
				_pianifica("D")
				_pianifica("D")
		"risorse":
			if not no:
				d.n -= 1
				s.dec.push_front(d)
				if o.m == "pianifica":
					_pianifica(d.sq)
				else:
					s.pian[d.sq].erase(o.k)
					s.pers[d.p].mano.append(o.k)
		"ritira":
			if not no:
				_scarta(d.p, o.k)
				_scrivi("%s scarta una carta e ritira il dado." % nomep(d.p))
				var e: Dictionary = {}
				while not s.dec.is_empty() and e.is_empty():
					var y: Dictionary = s.dec.pop_front()
					if y.k == "esito":
						e = y
				_tira(e.b, e.x, e.sq, true)
		"allerta":
			if not no:
				_scarta(d.p, o.k)
				_scrivi("%s è in allerta: l'attacco va a vuoto." % nomep(d.p))
				for y in s.dec:
					if y.k == "esito":
						y.f = "mancato"
						break
		"chiparte":
			_piazza("P%d" % int(o.q), o.c)
		"tesoro":
			s.tdisp.erase(o.id)
			s.tes.append({"id": o.id, "c": s.cdisp.pop_back(), "l": 3})
			_scrivi("I Criminali hanno un nuovo bersaglio: %s." % _min(Dati.TESORI[o.id][0]))
			eventi.append({"t": "tesoro", "id": o.id})
		"nascondi":
			var z: Dictionary = s.pers[d.p]
			z.c = o.c
			z.nas = true
			z.tac = [o.c]
			var cr := {}
			for c in NOMI:
				cr["|" + c] = 1.0 / NOMI.size()
			s.cred[str(d.p)] = cr
			_scrivi("%s parte nascost%s, da una Città segreta." % [nomep(d.p), _o(d.p)])
			eventi.append({"t": "segreta", "b": "P%d" % int(d.p), "da": "", "c": o.c, "v": []})
			_dopo_preparazione()
		"lucchetto":
			for t in s.tes:
				if t.id == o.id:
					_togli_lucchetto(t)
		"cambiatesoro":
			if not no:
				for t in s.tes:
					if t.id == o.id:
						var nuova: String = s.cdisp.pop_back()
						s.cdisp.push_front(t.c)
						s.cdisp = _mescola(s.cdisp)
						t.c = nuova
						_scrivi("I Criminali cambiano la Città segreta di un Tesoro: %s." % _min(Dati.TESORI[t.id][0]))
		"scarta":
			_scarta(d.p, o.k)
			d.n -= 1
			if d.n > 0:
				s.dec.push_front(d)
		"paga":
			_scarta(d.p, o.k)
			var col := colore_carta(o.k)
			if d.q[col] > 0:
				d.q[col] -= 1
			else:
				d.q.x -= 1
			s.dec.push_front(d)
		"minaccia", "spingi":
			_scrivi("%s deve spostarsi a %s." % [_mai(nome(d.b)), nome_citta(o.c)])
			_sposta(d.b, o.c)
		"scartapian":
			s.pian[d.sq].erase(o.k)
			s.scarti.append(o.k)
			d.n -= 1
			d.erase("ultima")
			if d.n > 0 or d.has("poi"):
				s.dec.push_front(d)
		"muovi1":
			if not no:
				_scrivi("%s si sposta a %s." % [_mai(nome(o.b)), nome_citta(o.c)])
				_sposta(o.b, o.c)
				if d.get("rete", false):
					pesca(0)
				d.l = d.l.filter(func(b): return b != o.b)
				d.n -= 1
				if d.n > 0:
					s.dec.push_front(d)
		"prendipian":
			s.pian[d.da].erase(o.k)
			s.pers[int(o.q)].mano.append(o.k)
			_scrivi("%s %s dalla Pianificazione%s." % [_con_mano(int(o.q), "prende", "prendono"), _carta(o.k), " avversaria" if d.da != d.sq else ""])
		"scambio":
			if not no:
				s.dec.push_front({"k": "scambio2", "sq": d.sq, "p": d.p, "chi": int(o.q), "dai": o.k, "pian": d.pian, "l": d.l, "n": d.n})
		"scambio2":
			var i: int = s.pian[o.pian].find(o.k)
			s.pian[o.pian][i] = d.dai
			s.pers[d.chi].mano.erase(d.dai)
			s.pers[d.chi].mano.append(o.k)
			_scrivi("%s %s con %s." % [_con_mano(d.chi, "scambia", "scambiano"), _carta(d.dai), _carta(o.k)])
			if d.n > 1:
				s.dec.push_front({"k": "scambio", "sq": d.sq, "p": d.p, "l": d.l, "pian": d.pian, "n": d.n - 1})
		"chipesca":
			var f := pesca(int(o.q), d.n)
			_scrivi("%s %s." % [_con_mano(int(o.q), "pesca", "pescano"), "una carta" if f == 1 else "%d carte" % f])
		"passa":
			if not no:
				s.pers[int(o.q)].mano.erase(o.k)
				s.pers[compagno(int(o.q))].mano.append(o.k)
				d["gia"] = d.get("gia", []) + [o.k]
				s.dec.push_front(d)
		"distribuisci":
			if not no:
				s.pian[d.sq].erase(o.k)
				s.pers[int(o.q)].mano.append(o.k)
				s.dec.push_front(d)
		"sgattaiola":
			if not no:
				if s.pers[0].nas:
					_scrivi("Moriarty è in un'Area in Tensione e cambia Città di nascosto.")
					_cred_filtra(0, func(_a, b): return area(b) in s.tens)
					_sposta("P0", o.c)
					_cred_passo(0)
				else:
					_scrivi("Moriarty si sposta a %s." % nome_citta(o.c))
					_sposta("P0", o.c)
		"posta":
			var a := int(o.q)
			s.pers[a].mano.erase(o.k)
			s.pers[compagno(a)].mano.append(o.k)
		"indaga2":
			_indaga(o.c, "un informatore di %s" % nomep(d.p))
			d.l = d.l.filter(func(c): return c != o.c)
			d.n -= 1
			if d.n > 0 and s.vince == "":
				s.dec.push_front(d)
		"sacrifica":
			pezzo(o.b).c = ""
			eventi.append({"t": "eliminato", "b": o.b, "c": o.c})
			pesca(d.p, 2)
		"deduzione":
			var i := int(o.q)
			var falsi := segnalini(i).filter(func(c): return c != s.pers[i].c)
			var via: String = falsi[rng.randi_range(0, falsi.size() - 1)]
			_scrivi("%s: «Non sono a %s»." % [nomep(i), nome_citta(via)])
			_cred_filtra(i, func(_a, b): return b != via)
		"spara":
			_colpisci(o.b)
		"spie":
			_scarta(d.p, o.k)
			_metti("A", o.c)
		"acaso":
			_scarta(d.p, o.k)
			_indaga(o.c, nomep(d.p))
		"mongolfiera":
			_scarta(d.p, o.k)
			_scrivi("%s vola a %s." % [nomep(d.p), nome_citta(o.c)])
			_sposta("P%d" % int(d.p), o.c)
		"divisa":
			var mia: String = s.pers[d.p].c
			_scrivi("%s e %s si scambiano di posto." % [nomep(d.p), nome(o.b)])
			_sposta("P%d" % int(d.p), o.c)
			_sposta(o.b, mia)
		"vai":
			_scrivi("%s va a %s." % [nomep(d.p), nome_citta(o.c)])
			_sposta("P%d" % int(d.p), o.c)
		"corri":
			_muovi("P%d" % int(d.p), o.c, d.modo == "", d.modo)
		"allarme":
			_scrivi("Falso allarme a %s: tutta la polizia corre lì!" % nome_citta(o.c))
			for b in pedine("D"):
				var meglio := ""
				for c in vicine(b):
					if dist(c, o.c) < dist(pezzo(b).c, o.c) and (meglio == "" or VIC[pezzo(b).c][c] < VIC[pezzo(b).c][meglio]):
						meglio = c
				if meglio != "":
					_sposta(b, meglio)
		"quale":
			if d.poi == "d46":
				s.dec.push_front({"k": "dichiara", "sq": "C", "p": int(o.q)})
			else:
				_dichiara(int(o.q), d.poi if d.poi != "mina" else "mina%d" % int(d.p))
		"dichiara":
			_scrivi("%s: «Sono in una Città collegata a %s»." % [nomep(d.p), nome_citta(o.c)])
			_cred_filtra(d.p, func(_a, b): return VIC[o.c].has(b))
		"quarea":
			_area_si_no(o.a)
		"brillante":
			for c in VIC[o.c].keys():
				if s.vince == "":
					_indaga(c, nome(o.b))
		"pantofola":
			var l := [area(s.pers[0].c), o.a]
			l.sort()
			_scrivi("Moriarty è nell'%s o nell'%s." % [Dati.AREE[l[0]], Dati.AREE[l[1]]])
			_cred_filtra(0, func(_a, b): return area(b) in l)
		"trappola":
			pezzo(o.b).sdr = true
			_scrivi("%s cade in trappola: salta il prossimo Turno." % _mai(nome(o.b)))
		"controspia":
			for q in o.l:
				var a := pezzo(q[0])
				var b := pezzo(q[1])
				var t: String = a.c
				_sposta(q[0], b.c)
				_sposta(q[1], t)
				_scrivi("%s e %s si scambiano di posto." % [_mai(nome(q[0])), nome(q[1])])
		"corrotti":
			if not no:
				for q in d.l:
					if q.b == o.b:
						q.us.append(o.m)
				s.dec.push_front(d)
				match o.m:
					"muovi":
						_scrivi("%s, corrotto, va a %s." % [_mai(nome(o.b)), nome_citta(o.c)])
						_sposta(o.b, o.c)
					"combatti":
						_combatti_corrotto(o.b, o.x)
					"pianifica":
						_pianifica("C")

func _combatti_corrotto(b: String, contro: String) -> void:
	_combatti(b, contro, "C")

func _piazza(b: String, c: String) -> void:
	var z := pezzo(b)
	z.c = c
	if b[0] == "P" and z.sq == "C":
		z.tac = [c]
		z.nas = false
		s.cred[b.substr(1)] = {"|" + c: 1.0}
	eventi.append({"t": "entra", "b": b, "c": c})
	_scrivi("%s parte da %s." % [_mai(nome(b)), nome_citta(c)])

func _dopo_preparazione() -> void:
	for p in mani("C") + mani("D"):   # una carta per giocatore
		pesca(p)
