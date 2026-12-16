class_name IA
extends RefCounted
## L'intelligenza artificiale delle due squadre. Sceglie fra le mosse permesse (Motore.opzioni()).
## Non bara: i Detective usano solo quello che hanno visto (Motore.dove(), cioè la probabilità di ogni Città
## calcolata da Avvistamenti, indagini e risposte) e non guardano mai la posizione dei Criminali nascosti,
## le Città dei Tesori o le mani avversarie. I Criminali ragionano su quello che la polizia sa di loro.

static var MOSSE := {}             # città -> {città: quante Azioni Muovere servono}
static var RUMORE := {"facile": 3.2, "normale": 0.7, "esperto": 0.0}

static var _con_castello := false
static func _prepara() -> void:
	if not MOSSE.is_empty() and _con_castello == Motore.castello:
		return
	MOSSE = {}
	_con_castello = Motore.castello
	var m := Motore.new()
	m.s = {"neve": false, "pioggia": "", "diff": false, "tens": []}
	var un := {}
	for c in Motore.NOMI:
		un[c] = {}
		for q in m.percorsi(c):
			un[c][q.d] = true
	for c in Motore.NOMI:
		var d := {c: 0}
		var coda := [c]
		while not coda.is_empty():
			var x = coda.pop_front()
			for y in un[x]:
				if not d.has(y):
					d[y] = d[x] + 1
					coda.append(y)
		MOSSE[c] = d

static func scegli(m: Motore, liv := "normale", rng: RandomNumberGenerator = null) -> Dictionary:
	_prepara()
	if rng == null:
		rng = m.rng
	var o := m.opzioni()
	if o.is_empty():
		return {}
	if o.size() == 1:
		return o[0]
	if m.vampiro():
		return IAV.scegli(m, o, liv, rng)
	var rum: float = RUMORE.get(liv, 0.7)
	var v: Array
	if not m.s.dec.is_empty():
		v = _voti_dec(m, m.s.dec[0], o, rng)
		rum *= 0.4
	elif m.s.attivo == "":
		v = o.map(func(x): return _ordine(m, x.e))
	elif m.in_due() and m.s.attivo[0] == "P":
		# Azioni in comune: si confrontano le mosse dei due personaggi e gioca chi ha la migliore
		o = o.filter(func(x): return x.t != "cambia")
		v = _voti_det(m, o, liv) if m.s.fase == "D" else _voti_crim(m, o, liv)
		if not m.s.camb:
			var io: String = m.s.attivo
			m.s.attivo = "P%d" % m.compagno(int(io.substr(1)))
			var o2 := m.opzioni().filter(func(x): return not x.t in ["cambia", "fine"])
			var v2 := _voti_det(m, o2, liv) if m.s.fase == "D" else _voti_crim(m, o2, liv)
			for x in o2:
				o.append({"t": "cambia", "e": m.s.attivo})
			v.append_array(v2)
			m.s.attivo = io
	elif m.s.fase == "D":
		v = _voti_det(m, o, liv)
	else:
		v = _voti_crim(m, o, liv)
		if m.solo() and liv != "facile":
			v = _prevedi(m, o, v, rng, 5 if liv == "normale" else 8)
	var meglio := 0
	var mv := -1e9
	for i in o.size():
		var w: float = v[i] + rng.randf() * (rum + 0.05)
		if w > mv:
			mv = w
			meglio = i
	return o[meglio]

## solitario: gli Agenti seguono uno schema, quindi si prova in anticipo la loro Fase dopo le mosse più promettenti
static var PREV := {"k": 0.9, "per": 1.5}
static func _prevedi(m: Motore, o: Array, v: Array, rng: RandomNumberGenerator, prove: int) -> Array:
	var idx := range(o.size())
	idx.sort_custom(func(a, b): return v[a] > v[b])
	var scelti := idx.slice(0, 9)
	for i in scelti:
		if o[i].t in ["colpo", "ruba"] and v[i] >= 90.0:
			return v
	var r := []
	r.resize(o.size())
	r.fill(-1e6)
	for i in scelti:
		var tot := 0.0
		for g in prove:
			var q := m.copia()
			q.s.diario = []
			q.rng.seed = rng.randi()
			q.esegui(o[i])
			var giri := 0
			var fase: int = q.s.round
			while q.s.vince == "" and q.s.round == fase and giri < 300:
				giri += 1
				q.eventi = []
				var l := q.opzioni()
				if q.s.dec.is_empty() and q.s.attivo != "":
					q.esegui({"t": "fine"})
				else:
					q.esegui(l[0] if l.size() < 2 else l[rng.randi() % l.size()])
			tot += _stato_solo(q)
		r[i] = PREV.k * clampf(v[i], -20.0, 20.0) + tot / prove
	return r

static func _stato_solo(m: Motore) -> float:
	if m.s.vince != "":
		return 60.0 if m.s.vince == "C" else -40.0
	var mancano: int = 4 * m.s.meta - m.s.per
	var w: float = 11.0 * m.s.rubati.size() - PREV.per * m.s.per - (10.0 / mancano)
	for p in m.di_squadra("C"):
		var z: Dictionary = m.s.pers[p]
		w += 0.5 * z.mano.size() - (2.5 if not z.nas else 0.0)
		var mn := 9.0
		for t in m.mete():
			mn = minf(mn, _quanto(m, p, t))
		w -= 1.1 * mn
	return w

static func _ordine(m: Motore, e: String) -> float:
	if e == "AG":
		return 5.0       # prima gli Agenti, che scoprono tracce per i Detective
	if e == "SC":
		return 5.0       # prima gli Scagnozzi, che liberano la strada
	var p := int(e.substr(1))
	if m.s.pers[p].sq == "C":
		for t in _mete(m):
			if t.c == m.s.pers[p].c and m.s.pers[p].nas and Motore.basta(m.s.pers[p].mano, m.costo(t)):
				return 8.0
		return 2.0
	return 3.0 + (0.0 if _caldo(m).is_empty() else _max(_caldo(m), m.s.pers[p].c))

## Tesori, Piani o Colpo a cui puntano i Criminali; la Regina si sposta: conta anche la sua prossima tappa
static func _mete(m: Motore) -> Array:
	var r := m.mete()
	if m.s.rf.colpo == "corona" and m.s.colpo.pf == 2 and m.s.colpo.pos + 1 < Motore.TOUR.size():
		r.append({"c": Motore.TOUR[m.s.colpo.pos + 1], "q": m.costo_colpo(), "id": "dopo", "l": 0})
	return r

static func _max(h: Dictionary, c: String) -> float:
	return h.get(c, 0.0)

# ================================================================== DETECTIVE
## probabilità di trovare qualcuno (o la Bomba) in ogni Città
static func _caldo(m: Motore) -> Dictionary:
	var h := {}
	for i in m.nascosti():
		var d := m.dove(i)
		for c in d:
			h[c] = h.get(c, 0.0) + d[c]
	if m.s.bomba != "":
		var tot := 0.0
		for c in m.s.bcred:
			tot += m.s.bcred[c]
		if tot > 0:
			for c in m.s.bcred:
				h[c] = h.get(c, 0.0) + 1.1 * m.s.bcred[c] / tot
	return h

static func _intorno(h: Dictionary, c: String) -> float:
	var r := 0.0
	for x in h:
		r += h[x] / (1.0 + Motore.dist(c, x))
	return r

static func _voti_det(m: Motore, o: Array, liv: String) -> Array:
	var h := _caldo(m)
	var v := []
	var presi := {}
	for b in m.pedine("D"):
		presi[m.pezzo(b).c] = presi.get(m.pezzo(b).c, 0) + 1
	var memo := {}
	for x in o:
		v.append(_voto_det(m, x, h, presi, memo, liv))
	return v

static func _voto_luogo(m: Motore, b: String, c: String, h: Dictionary, presi: Dictionary, memo: Dictionary, resta: int) -> float:
	var ch := "%s>%s" % [b, c]
	if memo.has(ch):
		return memo[ch]
	var z := m.pezzo(b)
	var w := 1.3 * _intorno(h, c)
	if not "indaga" in z.us and resta > 0:
		w += 10.0 * h.get(c, 0.0)
	if resta > 0 and not "combatti" in z.us:
		for x in m.pedine("C"):
			if m.pezzo(x).c == c:
				w += _voto_botta(m, x)
	if b[0] == "P" and resta > 1 and not "supporto" in z.us and z.mano.any(func(k): return Motore.colore_carta(k) == "P"):
		var mx := 0.0
		for y in Motore.VIC[c]:
			mx = maxf(mx, h.get(y, 0.0))
		w += 5.0 * mx
	# meglio spargersi, e stare vicino ai Criminali In Fuga per vederli ripartire
	var gia: int = presi.get(c, 0) - (1 if z.c == c else 0)
	w -= 0.7 * gia
	for i in m.di_squadra("C"):
		if not m.s.pers[i].nas and m.s.pers[i].c != "":
			w += 1.4 / (1.0 + Motore.dist(c, m.s.pers[i].c))
	w += 0.03 * Motore.VIC[c].size()
	if b[0] == "P":
		if not m.s.colpo.is_empty() and m.s.colpo.nf < 2:
			w += (3.0 if _mancano(z.mano, m.costo_piano("D")) == 0 else 1.4) / (1.0 + Motore.dist(c, m.s.colpo.info[m.s.colpo.nf]))
		for x in m.s.ind.map:
			w += (2.6 if _mancano(z.mano, m.costo_indizio(x)) == 0 else 1.2) / (1.0 + Motore.dist(c, x.c))
	memo[ch] = w
	return w

static func _voto_botta(m: Motore, x: String) -> float:
	if x[0] != "P":
		return 1.7
	if m.esperto(x):
		return 2.4
	var mano: int = m.s.pers[int(x.substr(1))].mano.size()
	return 2.6 + 1.1 * maxi(0, 2 - mano) + 0.2 * mano

static func _voto_det(m: Motore, x: Dictionary, h: Dictionary, presi: Dictionary, memo: Dictionary, _liv: String) -> float:
	if x.t == "fine":
		return 0.0
	var b: String = x.get("b", m.s.attivo)
	var z := m.pezzo(b)
	var resta: int = m.max_azioni(b) - m.fatte(b) - 1
	var pian: Array = m.s.pian.D
	match x.t:
		"indaga":
			var w: float = 10.0 * h.get(x.c, 0.0)
			return w + (0.15 if w > 0 else 0.02)
		"muovi":
			return _voto_luogo(m, b, x.c, h, presi, memo, resta) - _voto_luogo(m, b, z.c, h, presi, memo, 0) + 0.2
		"combatti":
			return _voto_botta(m, x.x) + 0.4
		"pianifica":
			return 0.95 if pian.size() < 3 else 0.12
		"pesca":
			return 1.15 - 0.15 * z.mano.size()
		"prendi":
			var w: float = 1.1 - 0.15 * z.mano.size()
			if Motore.colore_carta(x.k) == "P" and not h.is_empty():
				w += 0.5
			return w + 2.0 * h.get(x.k, 0.0) + 0.8 * _serve_det(m, z.mano, x.k)
		"info":
			return 7.0
		"piano":
			return 7.0
		"trova":
			return 6.0
		"indizio":
			return 1.3 if m.s.round <= 6 and m.s.ind.map.is_empty() else 0.05
		"cura":
			return 0.7 + 0.35 * m.ferite(int(b.substr(1)))
		"blocco":
			return 0.5 + 1.6 * _intorno(h, x.c) / (1.0 + m.s.blocchi.size())
		"promuovi":
			return 0.95
		"chiama":
			return 1.6 + 8.0 * h.get(x.c, 0.0) + 1.5 * _intorno(h, x.c)
		"spostaind":
			var mn := func(c: String) -> float: return m.di_squadra("D").map(func(p): return Motore.dist(m.s.pers[p].c, c)).min()
			return 0.7 * (mn.call(z.c) - mn.call(x.c))
		"gioca":
			match x.f:
				"carrozza":
					var g := _voto_luogo(m, b, x.c, h, presi, memo, resta) - _voto_luogo(m, b, z.c, h, presi, memo, resta)
					return g - 1.2
				"supporto":
					return 10.0 * h.get(x.c, 0.0) - 0.7
				"agenti":
					if "AG" in m.s.fatti:
						return -0.5 + 0.8 * (_intorno(h, x.c) - _intorno(h, m.pezzo(x.x).c))
					return -0.6 + 5.0 * (h.get(x.c, 0.0) - h.get(m.pezzo(x.x).c, 0.0))
				"recluta":
					return 0.9 - _serve_det(m, z.mano, "")
				"citta":
					var w := 0.9 + 1.5 * _intorno(h, x.c)
					if not "AG" in m.s.fatti:
						w += 8.0 * h.get(x.c, 0.0) + 0.6
					return w - 0.5 * presi.get(x.c, 0)
		"spesca":
			return 1.7 if m.s.spec.D.h.size() < 3 else 0.1
		"speciale":
			return _voto_speciale_det(m, x.k, int(b.substr(1)), h)
		"pers":
			return _voto_pers_det(m, int(b.substr(1)), h)
	return 0.0

## quanto manca ai Detective per l'Informazione del Colpo o per l'Indizio, e se questa carta aiuta
static func _serve_det(m: Motore, mano: Array, k: String) -> float:
	var l := []
	if not m.s.colpo.is_empty() and m.s.colpo.nf < 2:
		l.append(m.costo_piano("D"))
	for x in m.s.ind.map:
		l.append(m.costo_indizio(x))
	for q in l:
		if k == "" and _mancano(mano, q) > 0 or k != "" and _mancano(mano + [k], q) < _mancano(mano, q):
			return 1.0
	return 0.0

static func _incertezza(m: Motore) -> int:
	var n := 0
	for i in m.nascosti():
		n = maxi(n, m.dove(i).size())
	return n

static func _massa_area(m: Motore, a: String) -> float:
	var no := 1.0
	for i in m.nascosti():
		var q := 0.0
		var d := m.dove(i)
		for c in d:
			if Motore.area(c) == a:
				q += d[c]
		no *= 1.0 - q
	return 1.0 - no

static func _voto_speciale_det(m: Motore, k: String, p: int, h: Dictionary) -> float:
	var inc := _incertezza(m)
	match k:
		"d45", "s26":
			return 3.2 if inc >= 4 else 0.3
		"d46":
			return 3.6 if inc >= 7 else 0.2
		"d47":
			var mx := 0.0
			for a in Dati.AREE:
				var q := _massa_area(m, a)
				mx = maxf(mx, q * (1.0 - q) * 4.0)
			return 2.6 * mx if inc > 4 else 0.1
		"d48", "d85", "s28", "s29", "s30":
			return 3.0 if inc >= 6 else 0.2
		"d49":
			var q := _massa_area(m, Motore.area(m.s.pers[p].c))
			return 10.0 * q * (1.0 - q) if inc > 4 else 0.1
		"d84":
			var mx := 0.0
			for b in m.in_gioco("A"):
				var t := 0.0
				for c in Motore.VIC[m.pezzo(b).c]:
					t += h.get(c, 0.0)
				mx = maxf(mx, t)
			return 10.0 * mx - 1.0
		"s27":
			var t := 0.0
			for c in Motore.AREA_CITTA[Motore.area(m.s.pers[p].c)]:
				t += h.get(c, 0.0)
			return 10.0 * t - 1.0
		"s31":
			return 4.0 if inc >= 10 else 0.1
		"s32":
			return 3.6 if inc >= 8 else 0.1
	return 0.5

static func _voto_pers_det(m: Motore, p: int, h: Dictionary) -> float:
	var z: Dictionary = m.s.pers[p]
	match z.id:
		"zack":
			return 1.4 if not "AG" in m.s.fatti and m.in_gioco("A").size() > 1 and not h.is_empty() else 0.1
		"sofia":
			return 1.25 - 0.15 * z.mano.size()
		"eva":
			var l := []
			for c in Motore.VIC[z.c]:
				l.append(h.get(c, 0.0))
			l.sort()
			l.reverse()
			return 10.0 * (l[0] + (l[1] if l.size() > 1 else 0.0)) - 0.8
		"sherlock":
			var n := 99
			for i in m.nascosti():
				if m.segnalini(i).size() > 1:
					n = mini(n, m.segnalini(i).size())
			return 8.0 / n - 0.9
		"watson":
			var mx := 0.0
			for x in m._bersagli("P%d" % p):
				mx = maxf(mx, _voto_botta(m, x) * (1.8 if x[0] == "P" else 1.3))
			return mx
		"mycroft":
			var mx := 0.0
			for k in z.mano:
				if m.puo_entrare("A", k):
					for c in Motore.AREA_CITTA[Motore.area(k)]:
						mx = maxf(mx, 1.6 + 8.0 * h.get(c, 0.0) if not "AG" in m.s.fatti else 1.2)
			return mx
		"lestrade":
			var mx := 0.0
			for k in z.mano:
				mx = maxf(mx, h.get(k, 0.0))
			return 10.0 * mx - 0.8
		"irene":
			return 1.5 - 0.15 * z.mano.size()
		"helsing":
			var q: String = m.s.pers[m.compagno(p)].c
			var mx := 0.0
			for c in Motore.VIC[q]:
				mx = maxf(mx, h.get(c, 0.0) - h.get(q, 0.0))
			return 6.0 * mx - 0.6
		"seward":
			return 1.4
		"mina":
			var q := _massa_area(m, Motore.area(z.c))
			return 8.0 * q * (1.0 - q) - 0.8 if _incertezza(m) > 4 else -1.0
		"holmwood":
			return 0.5
		"naira", "zoltan":
			return -0.2
	return 0.0

# ================================================================== CRIMINALI
## obiettivo di un Criminale: {c: Città, q: carte che servono}; i due si dividono i Tesori
static func _obiettivi(m: Motore, p: int) -> Array:
	var r := []
	if m.sherlock():
		# Moriarty: le Città delle carte che ha in mano, in Aree non ancora in Tensione
		var luc: int = 3 if m.s.bomba != "" else m.s.luc
		var ab := Motore.area(m.s.bomba) if m.s.bomba != "" else ""
		for k in m.s.pers[p].mano:
			if not Motore.area(k) in m.s.tens and Motore.area(k) != ab:
				r.append({"c": k, "q": {"V": 0, "G": 0, "P": 0, "x": mini(4, luc) + 1}})
		return r
	r = _mete(m)
	var q := m.compagno(p)
	if q >= 0 and r.size() == 2 and m.s.pers[q].c != "":
		# chi è più vicino (contando anche le carte) prende il suo
		var a0 := _quanto(m, p, r[0]) + _quanto(m, q, r[1])
		var a1 := _quanto(m, p, r[1]) + _quanto(m, q, r[0])
		return [r[0]] if a0 <= a1 else [r[1]]
	return r

## in due la mano è una sola: le carte si raccolgono per il furto più vicino a riuscire, chiunque dei due lo faccia
static func _ob_carte(m: Motore, p: int) -> Array:
	if not m.in_due():
		return _obiettivi(m, p)
	var r := []
	var mn := 1e9
	for q in m.di_squadra("C"):
		if m.s.pers[q].c == "":
			continue
		for ob in _mete(m):
			var w := _quanto(m, q, ob)
			if w < mn:
				mn = w
				r = [ob]
	return r

static func _quanto(m: Motore, p: int, ob: Dictionary) -> float:
	var z: Dictionary = m.s.pers[p]
	return MOSSE[z.c][ob.c] + 0.45 * _mancano(z.mano, ob.q)

static func _mancano(mano: Array, q: Dictionary) -> int:
	var n := {"V": 0, "G": 0, "P": 0}
	for k in mano:
		n[Motore.colore_carta(k)] += 1
	var col := 0
	for c in ["V", "G", "P"]:
		col += maxi(0, q[c] - n[c])
	return maxi(col, Motore.totale(q) - mano.size())

## dove può arrivare e indagare la polizia nella prossima Fase: {città: numero di pedine}
static func _portata(m: Motore) -> Dictionary:
	var r := {}
	for b in m.pedine("D"):
		var v := {m.pezzo(b).c: true}
		for q in m.percorsi(m.pezzo(b).c):
			v[q.d] = true
		if b[0] == "P":
			for c in v.keys():
				for x in Motore.VIC[c]:
					if not v.has(x):
						v[x] = false
		for c in v:
			r[c] = r.get(c, 0.0) + (1.0 if v[c] else 0.35)
	return r

## probabilità di essere trovati in c, se la polizia conosce la distribuzione d
static func _trovato(c: String, d: Dictionary, port: Dictionary, n_pol: float) -> float:
	if not port.has(c):
		return 0.0
	var mio: float = d.get(c, 0.0)
	var prima := 0.0
	for x in d:
		if x != c and port.has(x) and d[x] >= mio:
			prima += 1.0 if d[x] > mio else 0.5
	return clampf((n_pol - prima) / n_pol, 0.0, 1.0) * minf(1.0, 0.45 + 0.25 * port[c])

static func _marginale(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		var b: String = k.get_slice("|", 1)
		r[b] = r.get(b, 0.0) + d[k]
	return r

static func _dopo_mossa(m: Motore, p: int, dich, modo := "") -> Dictionary:
	var vecchio: Dictionary = m.s.cred[str(p)]
	m._cred_muovi(p, dich, modo == "auto")
	var r := _marginale(m.s.cred[str(p)])
	m.s.cred[str(p)] = vecchio
	return r

static func _dopo_passo(m: Motore, p: int) -> Dictionary:
	var vecchio: Dictionary = m.s.cred[str(p)]
	m._cred_passo(p)
	var r := _marginale(m.s.cred[str(p)])
	m.s.cred[str(p)] = vecchio
	return r

static func _paura(m: Motore) -> float:
	# quanto costa essere scoperti: di più quando le manette sono quasi complete
	var mancano: int = 4 * m.s.meta - m.s.per
	return 4.5 + (4.0 if mancano <= 3 else 0.0) + (2.0 if mancano <= 6 else 0.0)

static func _valore_posto(m: Motore, p: int, c: String, ob: Array, d: Dictionary, port: Dictionary) -> float:
	var z: Dictionary = m.s.pers[p]
	var w := 0.0
	if not ob.is_empty():
		var mx := -1e9
		for t in ob:
			mx = maxf(mx, 5.0 - 1.7 * MOSSE[c][t.c] - 0.5 * _mancano(z.mano, t.q))
		w += mx
	var n_pol := maxf(1.0, m.pedine("D").size())
	w -= _paura(m) * _trovato(c, d, port, n_pol)
	for b in m.pedine("D"):
		if m.pezzo(b).c == c:
			w -= 2.5
		elif Motore.dist(m.pezzo(b).c, c) == 1:
			w -= 0.5
	return w

static func _voti_crim(m: Motore, o: Array, _liv: String) -> Array:
	var v := []
	if m.s.attivo == "SC":
		for x in o:
			v.append(_voto_scagnozzo(m, x))
		return v
	var p := int(m.s.attivo.substr(1))
	var z: Dictionary = m.s.pers[p]
	var ob := _obiettivi(m, p)
	var port := _portata(m)
	var d_ora := _marginale(m.s.cred[str(p)])
	var ora: float = _valore_posto(m, p, z.c, ob, d_ora, port) if z.nas else -5.0 + (0.0 if ob.is_empty() else -1.7 * MOSSE[z.c][ob[0].c])
	var arr := m.arrivi("P%d" % p) if not "muovi" in z.us else {}
	var memo := {}
	var passo := {}
	var serve := 0
	for t in _ob_carte(m, p):
		serve = maxi(serve, _mancano(z.mano, t.q))
	if ob.is_empty():
		serve = 5 - z.mano.size()
	for x in o:
		v.append(_voto_crim(m, x, p, z, ob, port, ora, arr, memo, passo, serve))
	return v

static func _utile(m: Motore, p: int, k: String, ob: Array) -> float:
	# quanto serve questa carta per gli obiettivi
	if m.sherlock():
		return 1.0 if not Motore.area(k) in m.s.tens else 0.0
	var z: Dictionary = m.s.pers[p]
	for t in (_ob_carte(m, p) if m.in_due() else ob):
		var con: Array = z.mano + [k]
		var col := Motore.colore_carta(k)
		var n: int = z.mano.filter(func(y): return Motore.colore_carta(y) == col).size()
		if n < t.q[col] or _mancano(con, t.q) < _mancano(z.mano, t.q):
			return 1.0 if n < t.q[col] else 0.5
	return 0.0

static func _voto_crim(m: Motore, x: Dictionary, p: int, z: Dictionary, ob: Array, port: Dictionary, ora: float, arr: Dictionary, memo: Dictionary, passo: Dictionary, serve: int) -> float:
	var b := "P%d" % p
	var sp: int = z.mano.size()
	match x.t:
		"fine":
			return 0.0
		"ruba":
			if m.s.rubati.size() + 1 >= m.s.meta:
				return 100.0
			if not "muovi" in z.us:
				return 25.0
			# senza più il Muovere si resta scoperti: conviene solo se aspettare è rischioso
			var rischio := _trovato(z.c, _marginale(m.s.cred[str(p)]), port, maxf(1.0, m.pedine("D").size()))
			return 3.0 + 12.0 * rischio + (6.0 if 4 * m.s.meta - m.s.per <= 4 and 4 * m.s.meta - m.s.per > 2 else 0.0)
		"colpo":
			return 100.0
		"piano":
			return 30.0 if not "muovi" in z.us or not z.nas else 12.0
		"cura":
			return 0.6 + 0.5 * m.ferite(p) + (1.5 if serve > 0 and m.pieno(p) else 0.0)
		"bomba":
			if x.m == "esplodi":
				return 40.0 if not Motore.area(x.c) in m.s.tens else 0.5
			return 30.0 if not Motore.area(x.c) in m.s.tens else -5.0
		"muovi":
			var a: Array = arr[x.c].a
			var ch := str(a)
			if not memo.has(ch):
				memo[ch] = _dopo_mossa(m, p, a)
			var w := _valore_posto(m, p, x.c, ob, memo[ch], port) - 0.3 * a.size()
			# la mossa vale anche se domani si può tornare: ma non muoversi quando si è pronti a rubare
			return w - ora + 0.1
		"gioca":
			match x.f:
				"carrozza":
					var prezzo: float = 1.6 - 0.2 * sp + (1.2 if serve > 0 else 0.0)
					if z.nas:
						if passo.is_empty():
							passo.merge(_dopo_passo(m, p))
						return _valore_posto(m, p, x.c, ob, passo, port) - ora - prezzo
					if "muovi" in z.us:
						return 0.8 * (_lontananza(m, x.c) - _lontananza(m, z.c)) - prezzo
					return -1.0
				"supporto":
					return (0.5 if _nemico_a(m, x.c) else -0.3) - (1.0 if serve > 0 else 0.2) + 0.1 * sp
				"agenti":
					var w := -0.9 - (0.6 if serve > 0 else 0.0)
					for t in ob:
						var da := Motore.dist(m.pezzo(x.x).c, t.c)
						var dopo := Motore.dist(x.c, t.c)
						if da <= 1 and dopo > 1:
							w += 2.2 + (2.0 if Motore.totale(t.q) > 5 else 0.0)
						elif da > 1 and dopo <= 1:
							w -= 2.0
					return w
				"recluta":
					return 0.8 - (1.0 if serve > 0 else 0.0)
				"citta":
					var w := 1.1 - (1.3 if serve > 0 or _utile(m, p, x.k, ob) > 0.6 else 0.0)
					for y in m.pedine("D"):
						if MOSSE[x.k][m.pezzo(y).c] == 1 and not "SC" in m.s.fatti:
							w += 0.5
							break
					return w + 0.15 * sp
		"pesca":
			return (2.1 if serve > 0 else 0.7) - 0.05 * sp
		"prendi":
			return (1.7 if serve > 0 else 0.6) + 1.2 * _utile(m, p, x.k, ob)
		"pianifica":
			return 0.9 if m.s.pian.C.size() < 3 else 0.1
		"combatti":
			return 1.9 if x.x[0] == "A" else 1.5
		"spesca":
			return 1.35 if m.s.spec.C.h.size() < 2 else 0.1
		"speciale":
			return _voto_speciale_crim(m, x.k, p, ob, port, ora)
		"pers":
			return _voto_pers_crim(m, p, ob, serve)
	return 0.0

static func _nemico_a(m: Motore, c: String) -> bool:
	return m.pedine("D").any(func(b): return m.pezzo(b).c == c)

static func _lontananza(m: Motore, c: String) -> float:
	var r := 0.0
	var mn := 9
	for b in m.pedine("D"):
		mn = mini(mn, MOSSE[m.pezzo(b).c][c])
	r += mini(mn, 3)
	return r + 0.12 * _rami(c)

static func _rami(c: String) -> int:
	var n := 0
	for x in MOSSE[c]:
		if MOSSE[c][x] == 1:
			n += 1
	return n

static func _voto_speciale_crim(m: Motore, k: String, p: int, ob: Array, port: Dictionary, ora: float) -> float:
	var z: Dictionary = m.s.pers[p]
	match k:
		"c86", "s35":
			# fumogeno e automobile: nascondersi meglio
			var modo := "fumo" if k == "c86" else "auto"
			var arr := m.arrivi("P%d" % p, modo == "auto", modo == "fumo")
			var d := _dopo_mossa(m, p, null, modo)
			var mx := -1e9
			for c in arr:
				mx = maxf(mx, _valore_posto(m, p, c, ob, d, port))
			return mx - ora - 0.4
		"c50", "s34", "c52":
			if "muovi" in z.us:
				return 1.6 if _lontananza(m, z.c) < 2.5 + 0.12 * _rami(z.c) else 0.1
			return 0.2
		"c53":
			return 1.8 if "muovi" in z.us else 1.0
		"c51":
			return 0.5
		"c54", "s37":
			return 1.2 if not z.nas else 0.6
		"c87":
			return -2.0
		"s33":
			return 1.6
		"s36":
			var n := m.pedine("D").filter(func(b): return Motore.area(m.pezzo(b).c) == Motore.area(z.c)).size()
			return 1.5 * n if not "muovi" in z.us else 0.4 * n
		"s38":
			return 0.7
		"s39":
			return 2.0
	return 0.3

static func _voto_pers_crim(m: Motore, p: int, ob: Array, serve: int) -> float:
	var z: Dictionary = m.s.pers[p]
	match z.id:
		"sofia":
			return (1.8 if serve > 0 else 0.5) + 1.2 * _utile(m, p, m.s.scarti[-1], ob)
		"irene":
			var mx := 0.0
			for k in m.s.pian.D:
				mx = maxf(mx, _utile(m, p, k, ob))
			return (1.9 if serve > 0 else 0.6) + 1.2 * mx
		"dimitriy":
			return 2.6 if z.mano.size() <= 3 and serve > 1 else -0.5
		"zoltan":
			for k in m.s.pian.C + m.s.pian.D:
				if _utile(m, p, k, ob) >= 1.0 and not m.sherlock():
					return 2.0
			return -0.3
		"naira":
			var q := m.compagno(p)
			if serve > 0 and z.mano.size() < 5 and not m.s.pers[q].mano.is_empty():
				var oq := _obiettivi(m, q)
				if oq.is_empty() or _mancano(m.s.pers[q].mano, oq[0].q) > serve:
					return 1.6
			return -0.2
		"zack":
			return -0.5
		"holmwood":
			return 0.6 if serve > 1 else 0.0
		"dracula":
			var arr := m.arrivi("P%d" % p, false, true)
			var d := _dopo_mossa(m, p, null)
			var mx := -1e9
			for c in arr:
				if not arr[c].a.is_empty() or not z.nas:
					mx = maxf(mx, _valore_posto(m, p, c, ob, d, _portata(m)))
			return mx - 3.0 if z.nas else 1.2 - (1.5 if serve > 0 else 0.0)
		"moriarty":
			return 0.4 if z.mano.size() >= 4 else -0.4
	return 0.0

static func _voto_scagnozzo(m: Motore, x: Dictionary) -> float:
	match x.t:
		"fine":
			return 0.0
		"chiama":
			return 1.2 if not m.s.pian.C.is_empty() and m.s.pian.C.size() >= 2 else 0.3
		"promuovi":
			return 0.7
		"spostaind":
			var mn := func(c: String) -> float: return m.di_squadra("D").map(func(p): return Motore.dist(m.s.pers[p].c, c)).min()
			return 0.9 * (mn.call(x.c) - mn.call(m.pezzo(x.b).c))
		"pianifica":
			return 0.9 if m.s.pian.C.size() < 3 else 0.1
		"combatti":
			return 2.0 + _fastidio(m, x.x)
		"muovi":
			var z := m.pezzo(x.b)
			var w := 0.0
			var qui := 0.0
			for b in m.pedine("D"):
				var f := _fastidio(m, b)
				if m.pezzo(b).c == x.c:
					w = maxf(w, (1.4 + f) if not "combatti" in z.us and z.un == 0 else -0.3)
				elif MOSSE[x.c][m.pezzo(b).c] == 1:
					w = maxf(w, 0.35 + 0.4 * f)
				if m.pezzo(b).c == z.c and not "combatti" in z.us:
					qui = 2.5
				elif MOSSE[z.c][m.pezzo(b).c] == 1:
					qui = maxf(qui, 0.35 + 0.4 * f)
			return w - qui * 0.8
	return 0.0

## quanto dà fastidio una pedina della polizia: vicina a un Tesoro o a un Criminale
static func _fastidio(m: Motore, b: String) -> float:
	var c: String = m.pezzo(b).c
	var w := 0.5 if b[0] == "A" else 0.1
	for t in m.mete():
		if Motore.dist(c, t.c) <= 1:
			w += 1.0
	for i in m.di_squadra("C"):
		if m.s.pers[i].c != "" and Motore.dist(c, m.s.pers[i].c) <= 1:
			w += 0.5
	return w

# ================================================================== DECISIONI
static func _valore_carta(m: Motore, p: int, k: String) -> float:
	var z: Dictionary = m.s.pers[p]
	if z.sq == "D":
		var h := _caldo(m)
		return {"V": 0.8, "G": 0.5, "P": 1.2}[Motore.colore_carta(k)] + 2.0 * _intorno(h, k) * 0.3
	if m.sherlock():
		if Motore.area(k) in m.s.tens or (m.s.bomba != "" and Motore.area(k) == Motore.area(m.s.bomba)):
			return 0.2
		return 3.0 - 0.6 * MOSSE[z.c][k]
	var w := 0.3 if Motore.colore_carta(k) == "V" else 0.0
	for t in _ob_carte(m, p):
		if t.q[Motore.colore_carta(k)] > 0:
			var n: int = z.mano.filter(func(y): return Motore.colore_carta(y) == Motore.colore_carta(k)).size()
			w += 2.0 if n <= t.q[Motore.colore_carta(k)] else 0.6
	return w

static func _voti_dec(m: Motore, d: Dictionary, o: Array, rng: RandomNumberGenerator) -> Array:
	var h := _caldo(m) if d.sq == "D" else {}
	return o.map(func(x): return _voto_dec(m, d, x, h, rng))

static func _voto_dec(m: Motore, d: Dictionary, x: Dictionary, h: Dictionary, rng: RandomNumberGenerator) -> float:
	var no: bool = x.get("no", false)
	match d.k:
		"posiziona", "chiparte":
			var w := 0.15 * _rami(x.c) + rng.randf() * 0.8
			var b: String = d.get("b", "P0")
			if b == "S0":
				for y in m.pedine("D"):
					if MOSSE[x.c][m.pezzo(y).c] == 1:
						w += 0.8
			elif d.sq == "C":
				for y in m.pedine("D"):
					w -= 0.8 if MOSSE[m.pezzo(y).c][x.c] <= 1 else 0.0
			return w
		"tesoro", "castello", "sblocca":
			return rng.randf()
		"guardia":
			return rng.randf() - float(m.s.colpo.gcast.get(x.c, 0))
		"indizio":
			return m.di_squadra("D").map(func(p): return Motore.dist(m.s.pers[p].c, x.c)).min() + rng.randf()
		"via":
			if x.c == "":
				return 0.0
			return 1.0 + _fastidio(m, x.b) + (0.5 if m.esperto(x.b) else 0.0)
		"treno":
			var prima: int = m.s.colpo.pos
			m.s.colpo.pos = int(x.pos)
			var mn := 9.0
			for t in m.mete():
				for p in m.di_squadra("C"):
					mn = minf(mn, _quanto(m, p, t))
			m.s.colpo.pos = prima
			# senza fretta: ogni passo avvicina Parigi; all'ultima fermata si perde
			return -mn - 0.5 * int(x.n) - (50.0 if int(x.pos) >= 10 else 0.0)
		"medico":
			return 2.0 - 0.3 * m.s.pers[int(x.q)].mano.size() if x.has("q") else 1.0
		"risorse":
			if no:
				return 0.0
			return 0.6 if x.m == "pianifica" else _valore_carta(m, d.p, x.k)
		"ritira":
			return 0.0 if no else 1.4 - _valore_carta(m, d.p, x.k)
		"allerta":
			return 0.0 if no else (2.5 if d.f == "colpito" else 0.6) - _valore_carta(m, d.p, x.k)
		"nascondi":
			var mn := 9
			for t in m.mete():
				mn = mini(mn, MOSSE[x.c][t.c])
			return -absf(mn - 2) + rng.randf() * 1.2
		"lucchetto":
			for t in m.s.tes:
				if t.id == x.id:
					var mn := 9.0
					for p in m.di_squadra("C"):
						if m.s.pers[p].c != "":
							mn = minf(mn, _quanto(m, p, {"c": t.c, "q": m.costo(t)}))
					return -mn
		"cambiatesoro":
			if no:
				return 0.0
			for t in m.s.tes:
				if t.id == x.id:
					var mn := 9
					for p in m.di_squadra("C"):
						mn = mini(mn, MOSSE[m.s.pers[p].c][t.c])
					return mn - 2.4
		"scarta", "paga", "acaso":
			if d.k == "acaso":
				return 10.0 * h.get(x.c, 0.0) - 0.2 * _valore_carta(m, d.p, x.k)
			return -_valore_carta(m, d.p, x.k)
		"mongolfiera":
			return _lontananza(m, x.c) - 0.4 * _valore_carta(m, d.p, x.k)
		"minaccia", "spingi":
			if Motore.VIC.has(x.c):
				if d.sq == "C" and m.squadra(d.b) == "D":
					var w := 0.0
					for t in m.mete():
						w += minf(3.0, Motore.dist(x.c, t.c))
					for p in m.di_squadra("C"):
						w += 0.7 * minf(4.0, MOSSE[x.c][m.s.pers[p].c])
					return w
				# i Detective spingono il Criminale dove ha meno strade e più polizia attorno
				var w := -0.25 * _rami(x.c)
				for b in m.pedine("D"):
					w += 1.0 / (1.0 + Motore.dist(x.c, m.pezzo(b).c))
				return w
		"scartapian":
			return -(0.5 if Motore.colore_carta(x.k) == "P" else 0.2) if d.sq == "D" else -_max_utile(m, x.k)
		"muovi1":
			if no:
				return 0.0
			var da: String = m.pezzo(x.b).c
			if m.squadra(x.b) == d.sq:
				if d.sq == "D":
					return 1.2 * (_intorno(h, x.c) - _intorno(h, da)) + 2.0 * (h.get(x.c, 0.0) - h.get(da, 0.0)) - 0.02
				return (0.8 if _nemico_a(m, x.c) else -0.1) - (0.8 if _nemico_a(m, da) else 0.0)
			if d.sq == "D":
				# allontanare uno Scagnozzo dai nostri
				return _vicino_pol(m, x.c) - _vicino_pol(m, da) - 0.1
			return 0.6 * (_lontano_da_noi(m, x.c) - _lontano_da_noi(m, da)) - 0.1
		"prendipian":
			return _valore_carta(m, int(x.q), x.k) - 0.3 * m.s.pers[int(x.q)].mano.size()
		"scambio":
			if no:
				return 0.0
			var mia := _valore_carta(m, int(x.q), x.k)
			var mx := 0.0
			for q in d.pian:
				for k in m.s.pian[q]:
					mx = maxf(mx, _valore_carta(m, int(x.q), k))
			return mx - mia - 0.4
		"scambio2":
			return _valore_carta(m, d.chi, x.k)
		"chipesca":
			return -m.s.pers[int(x.q)].mano.size()
		"passa":
			return 1.0 if no else (0.5 if m.s.pers[int(x.q)].mano.size() > m.s.pers[m.compagno(int(x.q))].mano.size() + 1 else -1.0) * 3.0
		"distribuisci":
			return 0.0 if no else 1.0 + _valore_carta(m, int(x.q), x.k) - 0.3 * m.s.pers[int(x.q)].mano.size()
		"sgattaiola":
			if no:
				return 0.5
			return -1.0 + (1.2 if not _nemico_a(m, x.c) and m.s.pers[0].nas == false else 0.0)
		"posta":
			var serve := _valore_carta(m, d.p, x.k)
			return serve if int(x.q) != d.p else -serve - 0.5
		"indaga2", "brillante":
			if d.k == "indaga2":
				return 10.0 * h.get(x.c, 0.0)
			var t := 0.0
			for c in Motore.VIC[x.c]:
				t += h.get(c, 0.0)
			return 10.0 * t
		"sacrifica":
			return 0.0 if _nemico_a(m, x.c) else 1.0
		"deduzione", "quale":
			return float(m.dove(int(x.q)).size())
		"spara":
			return _voto_botta(m, x.b)
		"spie":
			return 3.0 * h.get(x.c, 0.0) + _intorno(h, x.c) - 0.3 * _valore_carta(m, d.p, x.k)
		"divisa", "vai":
			return _lontananza(m, x.c)
		"corri":
			if d.modo == "":
				return _lontananza(m, x.c)
			var port := _portata(m)
			var arr := m.arrivi("P%d" % int(d.p), d.modo == "auto", d.modo == "fumo")
			return _valore_posto(m, d.p, x.c, _obiettivi(m, d.p), _dopo_mossa(m, d.p, null if d.modo == "fumo" else arr[x.c].a, d.modo), port)
		"allarme":
			var mn := 9.0
			for p in m.di_squadra("C"):
				mn = minf(mn, Motore.dist(x.c, m.s.pers[p].c))
			for t in m.mete():
				mn = minf(mn, Motore.dist(x.c, t.c) + 1.0)
			return mn
		"dichiara":
			# la Città che lascia più dubbi
			var n := 0.0
			var dv := m.dove(d.p)
			for c in Motore.VIC[x.c]:
				if dv.has(c):
					n += 1.0
			return n
		"quarea":
			var q := _massa_area(m, x.a)
			return q * (1.0 - q)
		"pantofola":
			var n := 0.0
			var dv := m.dove(0)
			for c in dv:
				if Motore.area(c) == x.a:
					n += 1.0
			return n + rng.randf()
		"trappola":
			return (1.5 if x.b[0] == "P" else 0.5) - 0.4 * Motore.dist(x.c, m.s.pers[0].c)
		"controspia":
			var w := 0.0
			for q in x.l:
				w += Motore.dist(m.pezzo(q[1]).c, m.s.pers[0].c) - Motore.dist(m.pezzo(q[0]).c, m.s.pers[0].c)
			return w
		"corrotti":
			if no:
				return 0.0
			match x.m:
				"combatti":
					return 3.0
				"pianifica":
					return 0.9
				"muovi":
					return (2.0 if m.pedine("D").any(func(b): return b != x.b and m.pezzo(b).c == x.c) else 0.5 * (_lontano_da_noi(m, x.c) - _lontano_da_noi(m, m.pezzo(x.b).c)))
	return 0.0

static func _max_utile(m: Motore, k: String) -> float:
	var mx := 0.0
	for p in m.di_squadra("C"):
		if m.s.pers[p].c != "":
			mx = maxf(mx, _valore_carta(m, p, k))
	return mx

static func _vicino_pol(m: Motore, c: String) -> float:
	var mn := 9.0
	for b in m.pedine("D"):
		mn = minf(mn, MOSSE[c][m.pezzo(b).c])
	return mn

static func _lontano_da_noi(m: Motore, c: String) -> float:
	var w := 0.0
	for p in m.di_squadra("C"):
		w += minf(3.0, MOSSE[c][m.s.pers[p].c])
	for t in m.mete():
		w += 1.5 * minf(2.0, Motore.dist(c, t.c))
	return w
