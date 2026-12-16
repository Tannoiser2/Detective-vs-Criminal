class_name Vampiro
extends Motore
## Le regole di Darkness of Dracula: Dracula (più Servi e Briganti) contro quattro Cacciatori.
## Usa la mappa, i movimenti, gli Avvistamenti e le decisioni in sospeso del gioco base.
## Pedine: "P0" Dracula, "P1".."P4" Cacciatori, "S0".."S2" Servi, "B0".."B1" Briganti, "T:dracula" ecc. le Tane (solo bersagli).
## Squadre: "C" = Dracula, "D" = Cacciatori. s.mom: "N" Notte, "G" Giorno.
## La carta Risorse Dracula (rossa) nei dati è la «G» del gioco base: stesse Città, altro disegno.

const FACCE_V := ["morso", "morso", "artiglio", "artiglio", "minaccia", "minaccia"]

## cfg: {crim: ["dracula"], det: [4 id], notte: [2 id], castello: bool, ospedali: bool, seme}
func nuova(cfg: Dictionary) -> void:
	var cast := bool(cfg.get("castello", false))
	if castello != cast:
		_prepara_mappa(cast)
	if cfg.has("seme"):
		rng.seed = int(cfg.seme)
	s = {
		"var": "dracula", "meta": 3, "round": 0, "fase": "prep", "mom": "", "attivo": "", "fatti": [], "vince": "", "perche": "",
		"pers": [], "ag": [], "sc": [], "br": [], "pian": {"C": [], "D": []}, "mazzo": [], "scarti": [],
		"spec": {"C": {"m": [], "h": [], "s": []}, "D": {"m": [], "h": [], "s": []}},
		"ev": [], "evs": [], "evento": "", "avv": [], "per": 0, "tes": [], "rubati": [], "tdisp": [], "cdisp": [], "dec": [], "cred": {},
		"neve": false, "pioggia": "", "titanic": false, "diff": false, "sab": "", "due": false, "camb": false,
		"tens": [], "bomba": "", "bcred": {}, "luc": 0, "esplose": [], "diario": [], "n": 0, "tracce": [],
		"rf": {"esp": false, "sei": false, "fer": false, "ind": false, "colpo": "", "solo": 0}, "blocchi": [],
		"ind": {"disp": [], "map": [], "presi": []}, "seg": {}, "colpo": {},
		"cast": cast, "osp": bool(cfg.get("ospedali", false)), "osc": 0, "borsa": [], "rel": [], "val": [], "tane": {}, "prep": [],
		"ostia": "", "croce": "", "mare": false,
	}
	s.pers.append(_nuovo("dracula", "C", ""))
	var notte: Array = cfg.get("notte", cfg.det.slice(0, 2))
	for id in cfg.det:
		s.pers.append(_nuovo(id, "D", "N" if id in notte else "G"))
	for i in 3:
		s.sc.append({"c": "", "us": [], "un": 0, "sdr": false})
	for i in 2:
		s.br.append({"c": "", "us": [], "un": 0, "sdr": false})
	s.mazzo = _mescola(Dati.RISORSE.keys())
	for i in range(45, 61):
		s.spec["D" if i <= 52 else "C"].m.append("x%d" % i)
	s.spec.C.m = _mescola(s.spec.C.m)
	s.spec.D.m = _mescola(s.spec.D.m)
	for i in range(61, 86):
		s.ev.append("v%d" % i)
	s.ev = _mescola(s.ev).slice(0, 20)
	for r in Dati.RELIQUIE:
		s.borsa.append_array([r, r])
	s.borsa = _mescola(s.borsa)
	var aree := _mescola(Dati.AREE.keys())
	_scrivi("La partita comincia: Dracula arriva in Europa, i Cacciatori si preparano.")
	for p in s.pers.size():
		pesca(p)
	for p in range(1, s.pers.size()):
		var da: String = Dati.DPERS[s.pers[p].id][2]
		if CITTA.has(da):
			_piazza("P%d" % p, da)
		elif da == "caso":
			_dec({"k": "posiziona", "sq": "D", "b": "P%d" % p, "a": aree.pop_back()})
		else:
			_dec({"k": "posiziona", "sq": "D", "b": "P%d" % p, "a": ""})
	_dec({"k": "posiziona", "sq": "C", "b": "B0", "a": aree.pop_back()})
	_dec({"k": "posiziona", "sq": "C", "b": "P0", "a": aree.pop_back()})
	_avanza()

func _nuovo(id: String, sq: String, mom: String) -> Dictionary:
	return {"id": id, "sq": sq, "mom": mom, "c": "", "nas": false, "tac": [], "mano": [], "us": [], "un": 0, "sdr": false, "fer": 0, "morsi": 0}

func copia() -> Motore:
	var m: Motore = load("res://scripts/vampiro.gd").new()
	m.s = s.duplicate(true)
	return m

# ------------------------------------------------------------------ utilità
func nome(b: String) -> String:
	match b[0]:
		"S":
			return "il Servo %d" % (int(b.substr(1)) + 1)
		"B":
			return "il Brigante %d" % (int(b.substr(1)) + 1)
		"T":
			return "la Tana"
	return nomep(int(b.substr(1)))

func nomep(p: int) -> String:
	return Dati.DPERS[s.pers[p].id][0]

func pezzo(b: String) -> Dictionary:
	match b[0]:
		"B":
			return s.br[int(b.substr(1))]
		"T":
			return {"c": s.tane.get(b.substr(2), "")}
	return super(b)

func squadra(b: String) -> String:
	return s.pers[int(b.substr(1))].sq if b[0] == "P" else "C"

func pedine(sq: String) -> Array:
	var r := super(sq)
	if sq == "C":
		r.append_array(in_gioco("B"))
	return r

func in_gioco(t: String) -> Array:
	if t == "A":
		return []
	var r := []
	var l: Array = s.sc if t == "S" else s.br
	for i in l.size():
		if l[i].c != "":
			r.append("%s%d" % [t, i])
	return r

func _riserva(t: String) -> int:
	if t == "S":
		for i in 3:
			if s.sc[i].c == "" and not s.prep.any(func(x): return x.i == i):
				return i
		return -1
	for i in s.br.size():
		if s.br[i].c == "":
			return i
	return -1

func max_azioni(b: String) -> int:
	match b[0]:
		"S":
			return 2 if s.tane.has("servi") else 1
		"B":
			return 2
	if squadra(b) == "D":
		return 3
	return 2 if s.mom == "G" else (4 if s.tane.has("dracula") else 3)

func manette() -> int:
	return s.osc / 4

func puo_entrare(t: String, c: String) -> bool:
	if _riserva(t) < 0:
		return false
	return not pedine("D").any(func(b): return area(pezzo(b).c) == area(c) and area(c) != "")

func costo_speciale(_sq: String) -> int:
	return 3

func mete() -> Array:
	return []

func _rosse(p: int) -> Array:
	return s.pers[p].mano.filter(func(k): return colore_carta(k) == "G")

func morso(p: int) -> bool:
	return s.pers[p].morsi > 0 or s.pers[p].id == "mina"

## Tane e Servi in gioco, come Città
func _citta_di(t: String) -> Array:
	match t:
		"tane":
			return s.tane.values()
		"servi":
			return in_gioco("S").map(func(b): return pezzo(b).c)
		"reliquie":
			return s.rel.map(func(x): return x.c)
	return pedine("D").map(func(b): return pezzo(b).c)

# ------------------------------------------------------------------ Oscurità
func _oscura(n: int, perche: String) -> void:
	for i in n:
		if s.vince != "":
			return
		s.osc += 1
		_scrivi("L'Oscurità avanza: %s." % perche)
		eventi.append({"t": "oscurita", "n": s.osc})
		if s.osc % 4 == 0:
			_scrivi("Dracula aggiunge un pezzo alla Croce di sangue (%d su 3)!" % (s.osc / 4))
			eventi.append({"t": "manette"})
		if s.osc >= 12:
			_fine("C", "La Croce di sangue è completa: l'Europa sprofonda nell'Oscurità!")

func _controlla_tane() -> void:
	if s.vince == "" and s.tane.size() >= 3 and in_gioco("S").size() >= 3:
		_fine("C", "Tre Servi e tre Tane: l'Europa è in mano a Dracula!")

## scarta carte Evento senza leggerle: quando il mazzo è finito vincono i Cacciatori
func _scarta_eventi(n: int, perche: String) -> void:
	for i in n:
		if s.vince != "":
			return
		if s.ev.is_empty():
			_fine("D", "Il mazzo degli Eventi è finito: i Cacciatori hanno sconfitto Dracula!")
			return
		s.ev.pop_back()
	_scrivi("%s: si scarta%s. Ne restano %d." % [perche, " 1 carta Evento" if n == 1 else "no %d carte Evento" % n, s.ev.size()])
	eventi.append({"t": "scartaev", "n": n})

# ------------------------------------------------------------------ svolgimento
func elementi(sq: String) -> Array:
	if sq == "C":
		var r := ["P0"]
		if s.mom == "N" and not in_gioco("S").is_empty():
			r.append("SC")
		if s.mom == "G" and not in_gioco("B").is_empty():
			r.append("BR")
		return r
	var r := []
	for p in di_squadra("D"):
		if s.pers[p].mom == s.mom:
			r.append("P%d" % p)
	return r

func _unita() -> Array:
	return in_gioco("S" if s.attivo == "SC" else "B")

func _avanza() -> void:
	var giri := 0
	while s.vince == "" and giri < 300:
		giri += 1
		if not s.dec.is_empty():
			if _auto(s.dec[0]):
				continue
			return
		if s.fase == "prep":
			_momento("N")
			continue
		if s.attivo != "":
			if s.attivo[0] == "P":
				if fatte(s.attivo) >= max_azioni(s.attivo):
					_fine_turno()
					continue
			elif not _unita().any(func(b): return pezzo(b).un < max_azioni(b)):
				_fine_turno()
				continue
			return
		if da_attivare().is_empty():
			if s.fase == "C":
				s.fase = "D"
				s.fatti = []
				_azzera("D")
				_scrivi("Turno dei Cacciatori %s." % ("della Notte" if s.mom == "N" else "del Giorno"))
				eventi.append({"t": "fase", "f": "D"})
			else:
				s.avv = []
				s.tracce = []
				_momento("G" if s.mom == "N" else "N")
			continue
		return

func _azzera(sq: String) -> void:
	for p in di_squadra(sq):
		s.pers[p].us = []
		s.pers[p].un = 0
	if sq == "C":
		for z in s.sc + s.br:
			z.us = []
			z.un = 0

func _momento(q: String) -> void:
	s.mom = q
	s.fase = "C"
	s.fatti = []
	_azzera("C")
	if q == "N":
		s.round += 1
	_scrivi("Round %d: cala la Notte." % s.round if q == "N" else "Round %d: sorge il Giorno." % s.round)
	eventi.append({"t": "momento", "m": q})
	if s.mare:
		_dec({"k": "sbarca", "sq": "C", "p": 0})
	if q == "G":
		var n := 1 if s.pers[0].nas else 2
		for i in n:
			_dec({"k": "evento", "sq": "D"})

func _fine_turno() -> void:
	s.fatti.append(s.attivo)
	s.attivo = ""

func _evento() -> void:
	if s.ev.is_empty():
		_fine("D", "Il mazzo degli Eventi è finito: i Cacciatori hanno sconfitto Dracula!")
		return
	var k: String = s.ev.pop_back()
	s.evs.append(k)
	s.evento = k
	_scrivi("Evento: %s. %s" % [Dati.EVENTI[k][0], Dati.EVENTI[k][1]])
	eventi.append({"t": "evento", "k": k})
	var cac := di_squadra("D").map(func(p): return "P%d" % p)
	var l := []          # decisioni di questo Evento: vanno prima dell'eventuale secondo Evento
	match k:
		"v61":
			l = [{"k": "muovi1", "sq": "D", "l": cac, "n": 1}]
		"v62":
			l = [{"k": "muovi1", "sq": "D", "l": cac, "n": 1, "verso": "tane"}]
		"v63":
			l = [{"k": "muovi1", "sq": "C", "l": in_gioco("S"), "n": 1, "verso": "reliquie"}]
		"v64":
			l = [{"k": "muovi1", "sq": "C", "l": in_gioco("S"), "n": 1}]
		"v65":
			pesca(0, in_gioco("S").size())
		"v66":
			l = [{"k": "muovi1", "sq": "D", "l": cac, "n": 1, "verso": "servi"}]
		"v67":
			pesca(0, s.tane.size())
		"v68":
			var aree := (_citta_di("tane") + _citta_di("servi")).map(func(c): return area(c))
			l = [{"k": "muovi1", "sq": "C", "l": cac.filter(func(b): return area(pezzo(b).c) in aree), "n": 1}]
		"v69":
			l = [{"k": "muovi1", "sq": "D", "l": cac, "n": 1, "verso": "reliquie"}]
		"v70":
			l = [{"k": "muovi1", "sq": "C", "l": in_gioco("S"), "n": 1, "verso": "tane"}]
		"v71":
			for p in di_squadra("D"):
				if s.pers[p].morsi > 0 and not s.pers[p].mano.is_empty():
					if s.pers[p].mano.size() <= s.pers[p].morsi:
						for x in s.pers[p].mano.duplicate():
							_scarta(p, x)
					else:
						l.append({"k": "scarta", "sq": "D", "p": p, "n": s.pers[p].morsi})
		"v72":
			l = [{"k": "fede", "sq": "D"}]
		"v73":
			_metti_reliquia("amsterdam")
		"v74":
			_metti_reliquia("budapest")
		"v75":
			l = [{"k": "mosche", "sq": "C"}]
		"v76", "v81", "v82", "v83":
			pesca(0)
		"v77":
			l = [{"k": "sigilli", "sq": "D"}]
		"v78", "v85":
			if s.pian.D.size() < 6:
				_pianifica("D")
		"v79":
			l = [{"k": "scartapian", "sq": "D", "n": 1}]
		"v80":
			l = [{"k": "muovi1", "sq": "C", "l": in_gioco("S"), "n": 1, "verso": "cacciatori"}]
		"v84":
			_pesca_speciale("C")
			_pesca_speciale("D")
	l.reverse()
	for d in l:
		_dec_prima(d)

func _pianifica(sq: String) -> void:
	var k := _pesca_mazzo()
	if k == "":
		return
	s.pian[sq].append(k)
	eventi.append({"t": "pianifica", "sq": sq, "k": k})
	if s.pian[sq].size() > 6:
		_dec_prima({"k": "scartapian", "sq": sq, "n": 1, "ultima": true})

func _pesca_speciale(sq: String) -> void:
	var z: Dictionary = s.spec[sq]
	if z.m.is_empty():
		z.m = _mescola(z.s)
		z.s = []
	if not z.m.is_empty():
		z.h.append(z.m.pop_back())
		_scrivi("%s una carta Azione Speciale." % ("Dracula pesca" if sq == "C" else "I Cacciatori pescano"))
		eventi.append({"t": "speciale_pescata", "sq": sq})

func _metti_reliquia(c: String) -> void:
	if s.borsa.is_empty():
		return
	var r: String = s.borsa.pop_back()
	s.rel.append({"r": r, "c": c})
	_scrivi("Si dice che a %s ci sia %s." % [nome_citta(c), Dati.RELIQUIE[r]])
	eventi.append({"t": "reliquia", "c": c, "r": r})

# ------------------------------------------------------------------ opzioni del Turno
func opzioni() -> Array:
	if s.vince != "":
		return []
	if not s.dec.is_empty():
		return _opz_dec(s.dec[0])
	if s.attivo == "":
		return da_attivare().map(func(e): return {"t": "attiva", "e": e})
	var r := []
	if s.attivo == "P0":
		r = _opz_dracula()
	elif s.attivo[0] == "P":
		r = _opz_cacciatore(int(s.attivo.substr(1)))
	else:
		for b in _unita():
			r.append_array(_opz_unita(b))
	r.append({"t": "fine"})
	return r

## i Servi vanno solo in una Città collegata; gli altri come nel gioco base
func arrivi(b: String, auto := false, senza := false) -> Dictionary:
	if b[0] == "S":
		var r := {}
		for c in VIC[pezzo(b).c]:
			r[c] = {"v": [pezzo(b).c, c], "a": []}
		return r
	return super(b, auto, senza)

func _bersagli(b: String) -> Array:
	var r := super(b)
	if squadra(b) == "D":
		for t in s.tane:
			if s.tane[t] == pezzo(b).c:
				r.append("T:" + t)
	return r

func _opz_unita(b: String) -> Array:
	var z := pezzo(b)
	var r := []
	if z.un >= max_azioni(b):
		return r
	if not "muovi" in z.us:
		for d in arrivi(b):
			r.append({"t": "muovi", "b": b, "c": d})
	if not "combatti" in z.us:
		for x in _bersagli(b):
			r.append({"t": "combatti", "b": b, "x": x})
	if b[0] == "S" and not "terrore" in z.us:
		r.append({"t": "terrore", "b": b})
	return r

func _opz_dracula() -> Array:
	var z: Dictionary = s.pers[0]
	var r := []
	var terra: bool = z.c != ""
	if terra and s.mom == "N" and not "muovi" in z.us:
		for d in arrivi("P0"):
			r.append({"t": "muovi", "b": "P0", "c": d})
	if terra and not z.nas and not "combatti" in z.us:
		for x in _bersagli("P0"):
			r.append({"t": "combatti", "b": "P0", "x": x})
	if s.mom == "N" and not "servo" in z.us:
		if z.nas and z.c in z.mano and _riserva("S") >= 0 and not pedine("D").any(func(b): return pezzo(b).c == z.c) and (s.croce == "" or area(s.croce) != area(z.c)):
			r.append({"t": "servo", "m": "prepara", "c": z.c})
		for x in s.prep:
			if int(x.r) < s.round and (s.croce == "" or area(s.croce) != area(x.k)):
				r.append({"t": "servo", "m": "entra", "c": x.k})
	if not pieno(0) and not (s.mazzo.is_empty() and s.scarti.is_empty()):
		r.append({"t": "pesca"})
	for k in z.mano:
		match colore_carta(k):
			"V":
				if terra and not "carrozza" in z.us:
					for c in vicine("P0"):
						r.append({"t": "gioca", "k": k, "f": "carrozza", "c": c})
			"P":
				if not "supporto" in z.us:
					for x in in_gioco("S") + in_gioco("B"):
						for c in vicine(x):
							r.append({"t": "gioca", "k": k, "f": "supporto", "x": x, "c": c})
		if not "citta" in z.us:
			if puo_entrare("B", k):
				r.append({"t": "gioca", "k": k, "f": "citta", "c": k})
			if s.cast and _riserva("B") >= 0:
				r.append({"t": "gioca", "k": k, "f": "citta", "c": "castello"})
		if not "tana" in z.us and s.tane.size() < 3 and in_gioco("B").any(func(b): return pezzo(b).c == k) and not k in s.tane.values() and (s.ostia == "" or area(s.ostia) != area(k)):
			for t in Dati.TANE:
				if not s.tane.has(t):
					r.append({"t": "tana", "k": k, "q": t, "c": k})
	if not "pers" in z.us and _rosse(0).size() >= 2:
		r.append({"t": "pers"})
	if not "speciale" in z.us:
		for k in s.spec.C.h:
			if _giocabile(k, 0):
				r.append({"t": "speciale", "k": k})
	return r

func _opz_cacciatore(p: int) -> Array:
	var z: Dictionary = s.pers[p]
	var b := "P%d" % p
	var r := []
	# al Castello serve 1 carta per andarsene
	var bloccato: bool = z.c == "castello" and z.mano.is_empty()
	if not "muovi" in z.us and not bloccato:
		for d in arrivi(b):
			r.append({"t": "muovi", "b": b, "c": d})
	if not "combatti" in z.us:
		for x in _bersagli(b):
			r.append({"t": "combatti", "b": b, "x": x})
	if not "indaga" in z.us:
		r.append({"t": "indaga", "b": b, "c": z.c})
	r.append({"t": "pianifica", "b": b})
	if not pieno(p):
		if not morso(p) and not (s.mazzo.is_empty() and s.scarti.is_empty()):
			r.append({"t": "pesca"})
		for k in s.pian.D:
			r.append({"t": "prendi", "k": k})
	for k in z.mano:
		match colore_carta(k):
			"V":
				if not "carrozza" in z.us and not (z.c == "castello" and z.mano.size() < 2):
					for c in vicine(b):
						r.append({"t": "gioca", "k": k, "f": "carrozza", "c": c})
			"P":
				if not "supporto" in z.us:
					for c in VIC[z.c]:
						r.append({"t": "gioca", "k": k, "f": "supporto", "c": c})
		if not "citta" in z.us and not s.borsa.is_empty():
			r.append({"t": "gioca", "k": k, "f": "citta", "c": k})
	if not "trova" in z.us:
		for x in s.rel:
			if x.c == z.c and not r.any(func(y): return y.t == "trova" and y.r == x.r):
				r.append({"t": "trova", "r": x.r, "c": z.c})
	if not "trasfusione" in z.us:
		var qui := di_squadra("D").filter(func(q): return s.pers[q].c == z.c)
		if qui.size() > 1 or (s.osp and z.c in Dati.OSPEDALI):
			for q in qui:
				if s.pers[q].morsi > 0:
					r.append({"t": "trasfusione", "q": q})
	if not "spesca" in z.us and s.pian.D.size() >= 3:
		r.append({"t": "spesca"})
	if not "speciale" in z.us:
		for k in s.spec.D.h:
			if _giocabile(k, p):
				r.append({"t": "speciale", "k": k})
	if not "pers" in z.us and _puo_pers(p):
		r.append({"t": "pers"})
	return r

func _giocabile(k: String, p: int) -> bool:
	var z: Dictionary = s.pers[p]
	var d: Dictionary = s.pers[0]
	if d.c == "":   # in mare
		return k in ["x45", "x46", "x58"]
	match k:
		"x48", "x49", "x50", "x51", "x52":
			return d.nas
		"x53":
			return not s.tane.is_empty()
		"x56":
			return not d.nas and s.tane.values().any(func(c): return c != d.c)
		"x54", "x59":
			return not d.nas
		"x55":
			return z.c in Dati.PORTI
		"x57":
			return _nell_area(d.c).size() > 0
		"x58":
			return di_squadra("D").any(func(q): return morso(q))
	return true

func _nell_area(c: String) -> Array:
	return pedine("D").filter(func(b): return area(pezzo(b).c) == area(c))

func _puo_pers(p: int) -> bool:
	if _rosse(p).is_empty():
		return false
	match s.pers[p].id:
		"helsing", "holmwood":
			return true
		"mina":
			return s.pers[0].nas
		"seward":
			return di_squadra("D").any(func(q): return s.pers[q].c == s.pers[p].c and s.pers[q].morsi > 0)
	return false

# ------------------------------------------------------------------ esecuzione
func esegui(o: Dictionary) -> void:
	s.n += 1
	if not s.dec.is_empty():
		_esegui_dec(s.dec[0], o)
		_avanza()
		return
	if o.t == "attiva":
		s.attivo = o.e
		_avanza()
		return
	if o.t == "fine":
		_fine_turno()
		_avanza()
		return
	var b: String = o.get("b", s.attivo)
	var z := pezzo(b)
	var p := int(b.substr(1)) if b[0] == "P" else -1
	z.us.append(o.f if o.t == "gioca" else o.t)
	z.un += 1
	match o.t:
		"muovi":
			if z.c == "castello" and squadra(b) == "D":
				_scrivi("%s scarta 1 carta per lasciare il Castello." % nomep(p))
				_dec_prima({"k": "vado", "sq": "D", "p": p, "c": o.c})
				_paga(p, {"V": 0, "G": 0, "P": 0, "x": 1}, {"k": ""})
			else:
				_muovi(b, o.c)
		"combatti":
			_combatti(b, o.x)
		"indaga":
			_indaga(o.c, nome(b))
		"pianifica":
			_pianifica("D")
			_scrivi("%s pianifica." % nomep(p))
		"terrore":
			_scrivi("%s terrorizza %s." % [_mai(nome(b)), nome_citta(z.c)])
			eventi.append({"t": "terrore", "b": b, "c": z.c})
			_oscura(1, "un Servo terrorizza %s" % nome_citta(z.c))
		"pesca":
			if p == 0 and z.c == "castello":
				if z.nas:
					_scopri(0, "Dracula attinge al potere del suo Castello: è In Fuga!")
				pesca(0, 2)
				_scrivi("Dracula pesca 2 carte al Castello.")
			else:
				pesca(p)
				_scrivi("%s pesca una carta Risorse." % nomep(p))
		"prendi":
			s.pian.D.erase(o.k)
			z.mano.append(o.k)
			_scrivi("%s prende %s dalla Pianificazione." % [nomep(p), _carta(o.k)])
		"gioca":
			_gioca(p, o)
		"trova":
			for x in s.rel:
				if x.r == o.r and x.c == z.c:
					s.rel.erase(x)
					break
			s.val.append(o.r)
			_scrivi("%s trova %s e la mette nella Valigia." % [nomep(p), Dati.RELIQUIE[o.r]])
			eventi.append({"t": "trovata", "c": z.c, "r": o.r})
		"trasfusione":
			s.pers[int(o.q)].morsi -= 1
			_scrivi("Trasfusione: %s perde 1 segnalino Morso." % nomep(int(o.q)))
			eventi.append({"t": "cura", "b": "P%d" % int(o.q), "c": z.c})
		"servo":
			_servo(o)
		"tana":
			_scarta(0, o.k)
			s.tane[o.q] = o.k
			_scrivi("Un Brigante allestisce una Tana a %s. %s." % [nome_citta(o.k), Dati.TANE[o.q]])
			eventi.append({"t": "tana", "c": o.k, "q": o.q})
			_controlla_tane()
		"spesca":
			_dec_prima({"k": "scartapian", "sq": "D", "n": 3, "poi": "speciale"})
		"speciale":
			s.spec[z.sq].h.erase(o.k)
			s.spec[z.sq].s.append(o.k)
			_scrivi("%s gioca «%s»." % [nomep(p), Dati.SPECIALI[o.k][0]])
			eventi.append({"t": "speciale", "k": o.k})
			if p == 0:
				s.mazzo = _mescola(s.mazzo + s.scarti)
				s.scarti = []
			_speciale(p, o.k)
		"pers":
			_scrivi("%s usa «%s»." % [nomep(p), Dati.DPERS[z.id][3]])
			_azione_pers(p)
	_avanza()

func _carta(k: String) -> String:
	return "%s di %s" % [{"V": "Carrozza", "G": "Dracula", "P": "Supporto"}[colore_carta(k)], nome_citta(k)]

func _servo(o: Dictionary) -> void:
	var z: Dictionary = s.pers[0]
	if o.m == "prepara":
		var i := _riserva("S")
		# i Cacciatori sanno che Dracula è in una Città senza di loro
		var pres := presidi()
		_cred_filtra(0, func(_a, c): return not pres.has(c) and (s.croce == "" or area(c) != area(s.croce)))
		s.prep.append({"i": i, "k": z.c, "r": s.round, "dov": dove(0)})
		z.mano.erase(z.c)
		_scrivi("Dracula prepara un Servo in una Città segreta.")
		eventi.append({"t": "prepara"})
		return
	for x in s.prep.duplicate():
		if x.k == o.c:
			s.prep.erase(x)
			s.scarti.append(x.k)
			s.sc[int(x.i)].c = x.k
			s.sc[int(x.i)].us = []
			s.sc[int(x.i)].un = 0
			_scrivi("Un Servo di Dracula si rivela a %s!" % nome_citta(x.k))
			eventi.append({"t": "entra", "b": "S%d" % int(x.i), "c": x.k})
			break
	_controlla_tane()

func _gioca(p: int, o: Dictionary) -> void:
	var z: Dictionary = s.pers[p]
	if o.f == "supporto" and p > 0:
		_scarta(p, o.k)
		eventi.append({"t": "carta", "p": p, "k": o.k})
		_indaga(o.c, "%s, con una carta Supporto," % nomep(p))
		return
	if o.f == "citta":
		_scarta(p, o.k)
		eventi.append({"t": "carta", "p": p, "k": o.k})
		if p > 0:
			_metti_reliquia(o.c)
		else:
			_metti("B", o.c)
		return
	if o.f == "carrozza" and z.c == "castello" and p > 0:
		_scarta(p, o.k)
		_dec_prima({"k": "vado", "sq": "D", "p": p, "c": o.c})
		_paga(p, {"V": 0, "G": 0, "P": 0, "x": 1}, {"k": ""})
		return
	super(p, o)

func _metti(t: String, c: String, quale := -1) -> bool:
	var i := _riserva(t) if quale < 0 else quale
	if i < 0:
		return false
	pezzo("%s%d" % [t, i]).c = c
	eventi.append({"t": "entra", "b": "%s%d" % [t, i], "c": c})
	_scrivi("Un Brigante entra in gioco a %s." % nome_citta(c))
	return true

func _indaga(c: String, chi: String) -> bool:
	var trovato := false
	var passato := false
	var z: Dictionary = s.pers[0]
	if z.nas:
		if z.c == c:
			trovato = true
			_scopri(0, "%s cerca a %s e trova Dracula: è In Fuga!" % [_mai(chi), nome_citta(c)])
		elif z.tac.size() > 1 and z.tac[-2] == c:
			passato = true
			_cred_filtra(0, func(a, b): return a == c and b != c)
			s.tracce = s.tracce.filter(func(x): return x != c)
			s.tracce.append(c)
			_scrivi("%s cerca a %s: Dracula è passato di qui nel Turno scorso!" % [_mai(chi), nome_citta(c)])
		else:
			_cred_filtra(0, func(a, b): return a != c and b != c)
	for x in s.prep.duplicate():
		if x.k == c:
			s.prep.erase(x)
			s.scarti.append(c)
			_scrivi("%s scopre a %s un Servo in preparazione: eliminato!" % [_mai(chi), nome_citta(c)])
			eventi.append({"t": "eliminato", "b": "S%d" % int(x.i), "c": c})
			trovato = true
		else:
			x.dov.erase(c)
	if not trovato and not passato:
		_scrivi("%s cerca a %s: nessuna traccia." % [_mai(chi), nome_citta(c)])
	eventi.append({"t": "indaga", "c": c, "e": "trovato" if trovato else ("passato" if passato else "niente")})
	if not z.nas and trovato and z.c == c:
		_scarta_eventi(1, "Dracula è stato trovato")
	return trovato

# ------------------------------------------------------------------ combattimenti
## i dadi da tirare sono decisioni in sospeso: prima quello del Cacciatore, poi quello di Dracula o del Servo
func _combatti(b: String, contro: String, _sq := "") -> void:
	_scrivi("%s attacca %s a %s." % [_mai(nome(b)), nome(contro), nome_citta(pezzo(b).c)])
	if "B" in [b[0], contro[0]]:
		_dado_base(b, contro, false)
	elif squadra(b) == "D":
		var altri: int = di_squadra("D").filter(func(q): return s.pers[q].c == pezzo(b).c).size() - 1
		if contro[0] != "T":
			_dec_prima({"k": "tirav", "sq": "C", "b": contro, "x": b, "re": 1 if s.tane.has("tiro") else 0})
		_dado_cacciatore(b, contro, altri, false)
	else:
		_dado_dracula(b, contro, 1 if s.tane.has("tiro") else 0)

func _allerta(b: String, contro: String, f: String, dado: String) -> void:
	# In allerta: Harker annulla il dado di un avversario nella sua Città
	if squadra(b) != "C":
		return
	for p in di_squadra("D"):
		if s.pers[p].id == "harker" and s.pers[p].c == pezzo(contro).c and not _rosse(p).is_empty():
			_dec_prima({"k": "allerta", "sq": "D", "p": p, "f": f, "x": contro, "dado": dado})

func _dado_base(b: String, contro: String, ritiro: bool, f := "") -> void:
	if f == "":
		f = ["colpito", "colpito", "minaccia", "minaccia", "minaccia", "mancato"][rng.randi_range(0, 5)]
	eventi.append({"t": "dado", "b": b, "contro": contro, "f": f, "c": pezzo(contro).c})
	_dec_prima({"k": "esito", "sq": squadra(b), "b": b, "x": contro, "f": f})
	if f != "mancato":
		_allerta(b, contro, f, "base")
	if b[0] == "P" and not ritiro and s.pers[int(b.substr(1))].id == "quincey" and f != "colpito" and not _rosse(int(b.substr(1))).is_empty():
		_dec_prima({"k": "scegli", "sq": "D", "p": int(b.substr(1)), "b": b, "x": contro, "f": f})

func _dado_cacciatore(b: String, contro: String, re: int, _r: bool) -> void:
	var f: String = Dati.RELIQUIE.keys()[rng.randi_range(0, 5)]
	var ok: bool = f in s.val
	eventi.append({"t": "dado", "b": b, "contro": contro, "f": "r_" + f, "c": pezzo(contro).c, "ok": ok})
	_scrivi("%s tira %s: %s." % [nome(b), Dati.RELIQUIE[f], "colpo a segno" if ok else "non è nella Valigia"])
	if not ok and re > 0:
		_scrivi("Un altro Cacciatore nella Città lo aiuta: ritira il dado.")
		_dado_cacciatore(b, contro, re - 1, true)
		return
	var p := int(b.substr(1))
	_dec_prima({"k": "colpoc", "sq": "D", "b": b, "x": contro, "f": f, "ok": ok})
	if not ok and s.pers[p].id == "quincey" and not _rosse(p).is_empty():
		_dec_prima({"k": "ritira", "sq": "D", "p": p, "f": f, "x": contro})

func _dado_dracula(b: String, contro: String, re: int) -> void:
	var f: String = FACCE_V[rng.randi_range(0, 5)]
	eventi.append({"t": "dado", "b": b, "contro": contro, "f": "d" + f, "c": pezzo(contro).c})
	_scrivi("Dado di Dracula: %s." % f)
	_dec_prima({"k": "esitov", "sq": "C", "b": b, "x": contro, "f": f})
	_allerta(b, contro, f, "dracula")
	if re > 0:
		_dec_prima({"k": "riprova", "sq": "C", "b": b, "x": contro, "f": f})

func _colpo_cacciatore(d: Dictionary) -> void:
	if not d.ok:
		return
	s.val.erase(d.f)
	s.borsa = _mescola(s.borsa + [d.f])
	_scrivi("%s torna nella Borsa." % _mai(Dati.RELIQUIE[d.f]))
	if d.x == "P0":
		_scarta_eventi(3, "Dracula è ferito")
	elif d.x[0] == "T":
		var t: String = d.x.substr(2)
		eventi.append({"t": "distrutta", "c": s.tane.get(t, ""), "q": t})
		s.tane.erase(t)
		_scrivi("La Tana è distrutta!")
	elif pezzo(d.x).c != "":
		_elimina(d.x)

func _elimina(b: String) -> void:
	eventi.append({"t": "eliminato", "b": b, "c": pezzo(b).c})
	pezzo(b).c = ""
	_scrivi("%s è eliminato." % _mai(nome(b)))

func _esito(d: Dictionary) -> void:
	if pezzo(d.x).c == "":
		return
	match d.f:
		"colpito":
			if d.x[0] == "P":
				_artiglio(int(d.x.substr(1)), 1)
			else:
				_elimina(d.x)
		"minaccia":
			_dec_prima({"k": "minaccia", "sq": d.sq, "b": d.x})

func _artiglio(p: int, n: int) -> void:
	var z: Dictionary = s.pers[p]
	var manca := maxi(0, n - z.mano.size())
	_scrivi("%s è colpit%s: scarta %s." % [nomep(p), _o(p), "1 carta" if n == 1 else "%d carte" % n])
	if z.mano.size() <= n:
		for k in z.mano.duplicate():
			_scarta(p, k)
	else:
		_dec_prima({"k": "scarta", "sq": "D", "p": p, "n": n})
	if manca > 0:
		_oscura(manca, "%s non ha abbastanza carte" % nomep(p))

func _esito_dracula(d: Dictionary) -> void:
	var p := int(d.x.substr(1))
	match d.f:
		"minaccia":
			_dec_prima({"k": "minaccia", "sq": "C", "b": d.x})
		"artiglio":
			_artiglio(p, 2)
		"morso":
			if s.pers[p].id == "mina":
				_scrivi("Mina è già stata morsa: nessun effetto.")
				return
			var tot := 0
			for q in di_squadra("D"):
				tot += s.pers[q].morsi
			if tot >= 5:
				_oscura(1, "i segnalini Morso sono finiti")
				return
			s.pers[p].morsi += 1
			_scrivi("%s è stat%s mors%s: non può più Pescare finché non fa una Trasfusione." % [nomep(p), _o(p), _o(p)])
			eventi.append({"t": "morso", "b": d.x, "c": s.pers[p].c})

# ------------------------------------------------------------------ Abilità e carte Azione Speciale
func _azione_pers(p: int) -> void:
	var rosso := {"V": 0, "G": 1, "P": 0, "x": 0}
	match s.pers[p].id:
		"dracula":
			_dec_prima({"k": "poteri", "sq": "C", "p": 0})
			_paga(0, {"V": 0, "G": 2, "P": 0, "x": 0}, {"k": ""})
		"helsing":
			_dec_prima({"k": "muovi1", "sq": "D", "p": p, "l": di_squadra("D").map(func(q): return "P%d" % q), "n": 1})
			_paga(p, rosso, {"k": ""})
		"holmwood":
			_dec_prima({"k": "risorse", "sq": "D", "p": p, "n": 2})
			_paga(p, rosso, {"k": ""})
		"mina":
			_dec_prima({"k": "sente", "sq": "D", "p": p})
			_paga(p, rosso, {"k": ""})
		"seward":
			_dec_prima({"k": "cura", "sq": "D", "p": p})
			_paga(p, rosso, {"k": ""})

func _speciale(p: int, k: String) -> void:
	var z: Dictionary = s.pers[p]
	match k:
		"x45":
			s.ostia = z.c
			_scrivi("L'Ostia consacrata protegge l'%s: niente Tane." % Dati.AREE.get(area(z.c), "Area"))
			eventi.append({"t": "sacro", "c": z.c, "q": "ostia"})
			for t in s.tane.keys():
				if area(s.tane[t]) == area(z.c):
					eventi.append({"t": "distrutta", "c": s.tane[t], "q": t})
					s.tane.erase(t)
					_scrivi("Una Tana è distrutta.")
		"x46":
			s.croce = z.c
			_scrivi("La Croce santa protegge l'%s: niente Servi." % Dati.AREE.get(area(z.c), "Area"))
			eventi.append({"t": "sacro", "c": z.c, "q": "croce"})
			for b in in_gioco("S"):
				if area(pezzo(b).c) == area(z.c):
					_elimina(b)
		"x47":
			for c in VIC[z.c].keys():
				if s.vince == "":
					_indaga(c, "%s, con il Libro," % nomep(p))
		"x48":
			_dec_prima({"k": "dichiara", "sq": "C", "p": 0})
		"x49":
			_dec_prima({"k": "quarea", "sq": "D", "p": p})
		"x50":
			_dichiara(0, "d85")
		"x51":
			_area_si_no(area(z.c))
		"x52":
			_dichiara(0, "d48")
		"x53":
			_dec_prima({"k": "trasporto", "sq": "C", "p": 0})
		"x54", "x60":
			_dec_prima({"k": "corri", "sq": "C", "p": 0, "modo": "muovi"})
		"x55":
			_scrivi("Dracula prende il mare da %s: sbarcherà nel suo prossimo Turno." % nome_citta(z.c) if not z.nas else "Dracula ha preso il mare: sbarcherà nel suo prossimo Turno.")
			eventi.append({"t": "mare", "c": z.c if not z.nas else ""})
			s.mare = true
			z.c = ""
			z.nas = false
			z.tac = []
			s.cred["0"] = {}
		"x56":
			_dec_prima({"k": "vai", "sq": "C", "p": 0, "l": s.tane.values().filter(func(c): return c != z.c)})
		"x57":
			var l := _nell_area(z.c)
			if z.nas:
				var a := area(z.c)
				_cred_filtra(0, func(_a, c): return area(c) == a)
				_scrivi("I topi escono dalle fogne dell'%s: Dracula è lì." % Dati.AREE.get(a, "Area"))
			l.reverse()
			for b in l:
				_dec_prima({"k": "spingi", "sq": "C", "p": 0, "b": b})
		"x58":
			var l := di_squadra("D").filter(func(q): return morso(q))
			l.reverse()
			for q in l:
				_dec_prima({"k": "spingi", "sq": "C", "p": 0, "b": "P%d" % q})
		"x59":
			_dec_prima({"k": "lupo", "sq": "C", "p": 0})

func _area_si_no(a: String) -> void:
	var si := area(s.pers[0].c) == a
	_scrivi("«Sei nell'%s?» Dracula risponde: %s." % [Dati.AREE.get(a, "Area del Castello"), "sì" if si else "no"])
	eventi.append({"t": "risposta", "si": si, "a": a})
	_cred_filtra(0, func(_a, b): return (area(b) == a) == si)

# ------------------------------------------------------------------ decisioni in sospeso
func _auto(d: Dictionary) -> bool:
	match d.k:
		"evento":
			s.dec.pop_front()
			_evento()
			return true
		"esito":
			s.dec.pop_front()
			_esito(d)
			return true
		"colpoc":
			s.dec.pop_front()
			_colpo_cacciatore(d)
			return true
		"tirav":
			s.dec.pop_front()
			if s.vince == "":
				_dado_dracula(d.b, d.x, d.re)
			return true
		"esitov":
			s.dec.pop_front()
			_esito_dracula(d)
			return true
		"poteri":
			s.dec.pop_front()
			_pesca_speciale("C")
			return true
		"cura":
			s.dec.pop_front()
			for q in di_squadra("D"):
				if s.pers[q].c == s.pers[d.p].c and s.pers[q].morsi > 0:
					s.pers[q].morsi = 0
					_scrivi("%s è guarit%s dai Morsi." % [nomep(q), _o(q)])
					eventi.append({"t": "cura", "b": "P%d" % q, "c": s.pers[q].c})
			return true
		"sente":
			s.dec.pop_front()
			_area_si_no(area(s.pers[d.p].c))
			return true
		"vado":
			s.dec.pop_front()
			_scrivi("%s va a %s." % [nomep(d.p), nome_citta(d.c)])
			_sposta("P%d" % int(d.p), d.c)
			return true
		"inizio":
			s.dec.pop_front()
			return true
	return super(d)

func _opz_dec(d: Dictionary) -> Array:
	var r := []
	var no := {"t": "dec", "no": true}
	match d.k:
		"posiziona":
			for c in (AREA_CITTA[d.a] if d.a != "" else Dati.CITTA.keys()):
				r.append({"t": "dec", "c": c})
			return r
		"muovi1":
			if not d.has("verso"):
				return super(d)
			var mete := _citta_di(d.verso)
			for b in d.l:
				var c: String = pezzo(b).c
				if c == "":
					continue
				for x in VIC[c]:
					if mete.any(func(q): return dist(x, q) < dist(c, q)):
						r.append({"t": "dec", "b": b, "c": x})
			if not r.is_empty():
				r.append(no)
			return r
		"fede":
			if not s.borsa.is_empty():
				for k in s.pian.D:
					r.append({"t": "dec", "k": k, "c": k, "pian": "D"})
			return r
		"mosche":
			var aree := (_citta_di("tane") + _citta_di("servi")).map(func(c): return area(c))
			for x in s.rel:
				if area(x.c) in aree:
					r.append({"t": "dec", "r": x.r, "c": x.c})
			if not r.is_empty():
				r.append(no)
			return r
		"sigilli":
			for x in s.rel:
				for c in VIC[x.c]:
					r.append({"t": "dec", "r": x.r, "da": x.c, "c": c})
			if not r.is_empty():
				r.append(no)
			return r
		"sbarca":
			for c in Dati.PORTI:
				r.append({"t": "dec", "c": c})
			return r
		"trasporto":
			for c in s.tane.values():
				r.append({"t": "dec", "c": c})
			return r
		"lupo":
			var c0: String = s.pers[0].c
			var visti := {}
			for a in VIC[c0]:
				visti[a] = true
				for b in VIC[a]:
					if b != c0:
						visti[b] = true
			for c in visti:
				r.append({"t": "dec", "c": c})
			return r
		"ritira", "allerta":
			for k in _rosse(d.p):
				r.append({"t": "dec", "k": k})
			r.append(no)
			return r
		"scegli":
			for f in ["colpito", "minaccia"]:
				if f != d.f:
					for k in _rosse(d.p):
						r.append({"t": "dec", "k": k, "f": f})
			r.append(no)
			return r
		"riprova":
			return [{"t": "dec", "si": true}, no]
		"quarea":
			for a in Dati.AREE:
				r.append({"t": "dec", "a": a})
			return r
	return super(d)

func _esegui_dec(d: Dictionary, o: Dictionary) -> void:
	var no: bool = o.get("no", false)
	match d.k:
		"posiziona":
			s.dec.pop_front()
			_piazza(d.b, o.c)
		"fede":
			s.dec.pop_front()
			_metti_reliquia(o.c)
		"mosche":
			s.dec.pop_front()
			if not no:
				for x in s.rel:
					if x.r == o.r and x.c == o.c:
						s.rel.erase(x)
						s.borsa = _mescola(s.borsa + [x.r])
						_scrivi("Dracula fa sparire %s da %s." % [Dati.RELIQUIE[x.r], nome_citta(x.c)])
						eventi.append({"t": "reliquia", "c": x.c, "r": x.r, "via": true})
						break
		"sigilli":
			s.dec.pop_front()
			if not no:
				for x in s.rel:
					if x.r == o.r and x.c == o.da:
						x.c = o.c
						_scrivi("I Cacciatori portano %s a %s." % [Dati.RELIQUIE[x.r], nome_citta(x.c)])
						eventi.append({"t": "reliquia", "c": x.c, "r": x.r})
						break
		"sbarca":
			s.dec.pop_front()
			s.mare = false
			_piazza("P0", o.c)
			_scrivi("Dracula sbarca a %s: è In Fuga." % nome_citta(o.c))
		"trasporto":
			s.dec.pop_front()
			var tane: Array = s.tane.values()
			var z: Dictionary = s.pers[0]
			if not z.nas:
				eventi.append({"t": "nasconde", "b": "P0", "c": z.c})
			z.nas = true
			_sposta("P0", o.c)
			s.cred["0"] = {}
			for c in tane:
				s.cred["0"]["%s|%s" % [z.tac[-2] if z.tac.size() > 1 else "", c]] = 1.0 / tane.size()
			if z.tac.size() > 1:
				# la Città di prima non si sa, se era Nascosto
				z.tac = [o.c]
				s.cred["0"] = {}
				for c in tane:
					s.cred["0"]["|" + c] = 1.0 / tane.size()
			_scrivi("I Briganti portano Dracula, nascosto, in una delle sue Tane.")
		"lupo":
			s.dec.pop_front()
			_scrivi("Dracula, in forma di lupo, corre a %s." % nome_citta(o.c))
			_sposta("P0", o.c)
		"corri":
			s.dec.pop_front()
			_muovi("P0", o.c)
		"ritira":
			s.dec.pop_front()
			if not no:
				_scarta(d.p, o.k)
				_scrivi("%s scarta una carta e ritira il dado." % nomep(d.p))
				var e: Dictionary = s.dec.pop_front()   # il colpo mancato
				_dado_cacciatore(e.b, e.x, 0, true)
		"scegli":
			s.dec.pop_front()
			if not no:
				_scarta(d.p, o.k)
				_scrivi("%s ha una mira infallibile." % nomep(d.p))
				s.dec.pop_front()
				_dado_base(d.b, d.x, true, o.f)
		"riprova":
			s.dec.pop_front()
			if not no:
				while not s.dec.is_empty():
					if s.dec.pop_front().k == "esitov":
						break
				_dado_dracula(d.b, d.x, 0)
		"allerta":
			s.dec.pop_front()
			if not no:
				_scarta(d.p, o.k)
				_scrivi("%s è in allerta: l'attacco va a vuoto." % nomep(d.p))
				for i in s.dec.size():
					if s.dec[i].k in ["esito", "esitov"]:
						s.dec.remove_at(i)
						break
		"quarea":
			s.dec.pop_front()
			_area_si_no(o.a)
		_:
			super(d, o)

func _piazza(b: String, c: String) -> void:
	super(b, c)
	if b == "P0":
		s.pers[0].tac = [c]

func _o(p: int) -> String:
	return "a" if s.pers[p].id == "mina" else "o"
