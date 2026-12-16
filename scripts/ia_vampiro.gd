class_name IAV
extends RefCounted
## IA di Darkness of Dracula. Come nel gioco base i Cacciatori non barano: conoscono solo la probabilità di ogni Città
## (Motore.dove()) e quella dei Servi in preparazione (s.prep[].dov), mai la posizione vera.

static var P := {"sbaglio": 3.0, "trova": 18.0, "paura": 5.0, "luogo": 1.3, "servo": 11.0, "tira": 0.7, "rel": 2.6, "vari": 4.0, "drac": 8.0, "tana": 2.5, "maxr": 2.0, "spar": 0.5, "spec": 4.0, "pian": 1.6, "info": 6.0}

static func scegli(m: Motore, o: Array, liv: String, rng: RandomNumberGenerator) -> Dictionary:
	var v: Array
	var rum: float = IA.RUMORE.get(liv, 0.7)
	if m.chi_tocca().sq == "C":
		rum *= P.sbaglio   # Dracula parte favorito: a parità di livello gioca un po' meno preciso
	if not m.s.dec.is_empty():
		var d: Dictionary = m.s.dec[0]
		var h := _caldo(m) if d.sq == "D" else {}
		v = o.map(func(x): return _dec(m, d, x, h, rng))
		rum *= 0.4
	elif m.s.attivo == "":
		v = o.map(func(x): return _ordine(m, x.e))
	elif m.s.attivo == "P0":
		v = _dracula(m, o)
	elif m.s.attivo[0] == "P":
		v = _cacciatore(m, o)
	else:
		v = o.map(func(x): return _servitore(m, x))
	var meglio := 0
	var mv := -1e9
	for i in o.size():
		var w: float = v[i] + rng.randf() * (rum + 0.05)
		if w > mv:
			mv = w
			meglio = i
	return o[meglio]

static func _ordine(m: Motore, e: String) -> float:
	if e in ["SC", "BR"]:
		return 5.0     # prima i Servi e i Briganti: liberano la strada e preparano le Tane
	if e == "P0":
		return 2.0
	var h := _caldo(m)
	return 1.0 + h.get(m.pezzo(e).c, 0.0) + 0.2 * m.pezzo(e).mano.size()

# ================================================================== CACCIATORI
static func _caldo(m: Motore) -> Dictionary:
	return m.dove(0) if m.s.pers[0].nas else {}

static func _freddo(m: Motore) -> Dictionary:
	var h := {}
	for x in m.s.prep:
		var tot := 0.0
		for c in x.dov:
			tot += x.dov[c]
		if tot > 0:
			for c in x.dov:
				h[c] = h.get(c, 0.0) + x.dov[c] / tot
	return h

## probabilità di colpire con il dado Cacciatori, contando gli aiuti
static func _mira(m: Motore, aiuti: int) -> float:
	var u := {}
	for r in m.s.val:
		u[r] = true
	return 1.0 - pow(1.0 - u.size() / 6.0, 1 + aiuti)

static func _bersaglio(m: Motore, x: String, aiuti: int) -> float:
	var p := _mira(m, aiuti)
	match x[0]:
		"P":
			return P.drac * p - 0.8
		"S":
			return P.servo * p - 0.8
		"T":
			return (P.tana + (3.0 if m.s.tane.size() >= 2 else 0.0)) * p - 0.5
	return 1.4

## quanto vale avvicinarsi a questo bersaglio, anche se la Valigia è ancora mezza vuota
static func _richiamo(m: Motore, x: String) -> float:
	match x[0]:
		"P":
			return 8.0
		"S":
			return 7.0
		"T":
			return 1.0 + (3.0 if m.s.tane.size() >= 2 else 0.0)
	return 0.4

static func _luogo(m: Motore, b: String, c: String, h: Dictionary, f: Dictionary, resta: int, memo: Dictionary) -> float:
	if memo.has(c):
		return memo[c]
	var z := m.pezzo(b)
	var w: float = P.luogo * (IA._intorno(h, c) + 0.6 * IA._intorno(f, c))
	if not "indaga" in z.us and resta > 0:
		w += P.trova * h.get(c, 0.0) + 5.0 * f.get(c, 0.0)
	var aiuti: int = m.pedine("D").filter(func(x): return x != b and m.pezzo(x).c == c).size()
	for x in m.pedine("C") + m.s.tane.keys().map(func(t): return "T:" + t):
		var dd := Motore.dist(c, m.pezzo(x).c)
		var t := _bersaglio(m, x, aiuti)
		if dd == 0 and resta > 0 and not "combatti" in z.us:
			w += maxf(t, 0.0)
		else:
			w += P.tira * _richiamo(m, x) / (1.0 + IA.MOSSE[c][m.pezzo(x).c])
	var vuole: float = P.rel if _diverse(m) < P["vari"] else 1.0
	for x in m.s.rel:
		var dd := Motore.dist(c, x.c)
		if dd == 0:
			w += vuole + (1.5 if resta > 0 else 0.0)
		else:
			w += 0.8 * vuole / (1.0 + IA.MOSSE[c][x.c])
	w -= P.spar * aiuti
	if not m.s.pers[0].nas and m.s.pers[0].c != "":
		w += 1.5 / (1.0 + Motore.dist(c, m.s.pers[0].c))
	if c == "castello":
		w -= 1.5
	memo[c] = w
	return w

static func _diverse(m: Motore) -> int:
	var u := {}
	for r in m.s.val:
		u[r] = true
	return u.size()

static func _cacciatore(m: Motore, o: Array) -> Array:
	var p := int(m.s.attivo.substr(1))
	var b: String = m.s.attivo
	var z: Dictionary = m.s.pers[p]
	var h := _caldo(m)
	var f := _freddo(m)
	var resta: int = m.max_azioni(b) - z.un - 1
	var memo := {}
	var fermo := {}
	var qui := _luogo(m, b, z.c, h, f, resta if resta > 0 else 0, fermo)
	var v := []
	for x in o:
		v.append(_voto_cac(m, x, p, z, h, f, resta, memo, qui))
	return v

static func _voto_cac(m: Motore, x: Dictionary, p: int, z: Dictionary, h: Dictionary, f: Dictionary, resta: int, memo: Dictionary, qui: float) -> float:
	var b := "P%d" % p
	var sp: int = z.mano.size()
	match x.t:
		"fine":
			return 0.0
		"indaga":
			return P.trova * h.get(x.c, 0.0) + 5.0 * f.get(x.c, 0.0) + 0.02
		"muovi":
			return _luogo(m, b, x.c, h, f, resta, memo) - qui + 0.15
		"combatti":
			var aiuti: int = m.pedine("D").filter(func(y): return y != b and m.pezzo(y).c == z.c).size()
			return _bersaglio(m, x.x, aiuti) + 0.3
		"trova":
			return 6.0
		"trasfusione":
			return 1.9
		"pianifica":
			return P.pian if m.s.pian.D.size() < 6 else 0.1
		"pesca":
			return 1.25 - 0.15 * sp
		"prendi":
			return 0.9 - 0.15 * sp + _carta_cac(m, p, x.k) * 0.4
		"spesca":
			return P.spec if m.s.spec.D.h.size() < 2 and m.s.pers[0].nas else 0.3
		"gioca":
			match x.f:
				"carrozza":
					return _luogo(m, b, x.c, h, f, resta, memo) - qui - 1.0
				"supporto":
					return P.trova * h.get(x.c, 0.0) + 5.0 * f.get(x.c, 0.0) - 0.7
				"citta":
					if m.s.rel.size() >= P.maxr:
						return 0.1
					var mn := 9
					for y in m.pedine("D"):
						mn = mini(mn, IA.MOSSE[m.pezzo(y).c][x.c])
					return (P.rel if _diverse(m) < P["vari"] else 1.3) - 0.7 * mn
		"speciale":
			return _speciale_cac(m, x.k, p, h, f)
		"pers":
			match z.id:
				"mina":
					var q := _massa(h, Motore.area(z.c))
					return 9.0 * q * (1.0 - q) - 0.6 if h.size() > 4 else -1.0
				"seward":
					return 2.2
				"holmwood":
					return 0.5 if m.s.pian.D.size() < 5 else 0.2
				"helsing":
					var mx := 0.0
					for q in m.di_squadra("D"):
						var zz: Dictionary = m.s.pers[q]
						for c in Motore.VIC[zz.c]:
							mx = maxf(mx, _utile_spinta(m, "P%d" % q, zz.c, c, h, f))
					return mx - 0.9
	return 0.0

static func _utile_spinta(m: Motore, b: String, da: String, c: String, h: Dictionary, f: Dictionary) -> float:
	return _luogo(m, b, c, h, f, 1, {}) - _luogo(m, b, da, h, f, 1, {})

static func _massa(h: Dictionary, a: String) -> float:
	var q := 0.0
	for c in h:
		if Motore.area(c) == a:
			q += h[c]
	return q

static func _carta_cac(m: Motore, p: int, k: String) -> float:
	var w: float = {"V": 0.6, "P": 0.9, "G": 0.7 if m.s.pers[p].id in ["helsing", "harker", "quincey", "mina", "seward", "holmwood"] else 0.3}[Motore.colore_carta(k)]
	return w + (0.5 if IA.MOSSE[m.s.pers[p].c].get(k, 9) <= 1 else 0.0)

static func _speciale_cac(m: Motore, k: String, p: int, h: Dictionary, f: Dictionary) -> float:
	var n := h.size()
	var c: String = m.s.pers[p].c
	match k:
		"x45":
			var t: int = m.s.tane.values().filter(func(x): return Motore.area(x) == Motore.area(c)).size()
			return 6.0 * t + (0.3 if m.s.ostia == "" else 0.0)
		"x46":
			var t: int = m.in_gioco("S").filter(func(b): return Motore.area(m.pezzo(b).c) == Motore.area(c)).size()
			return 7.0 * t + (0.3 if m.s.croce == "" else 0.0)
		"x47":
			var t := 0.0
			for x in Motore.VIC[c]:
				t += P.trova * h.get(x, 0.0) + 5.0 * f.get(x, 0.0)
			return t - 1.0
		"x48", "x50", "x52":
			return P.info if n >= 6 else 0.1
		"x49":
			var mx := 0.0
			for a in Dati.AREE:
				var q := _massa(h, a)
				mx = maxf(mx, q * (1.0 - q) * 4.0)
			return 3.0 * mx if n > 4 else 0.1
		"x51":
			var q := _massa(h, Motore.area(c))
			return 10.0 * q * (1.0 - q) if n > 4 else 0.1
	return 0.0

# ================================================================== DRACULA
static func _cacciatori_attivi(m: Motore) -> Array:
	# chi giocherà dopo il Turno di Dracula in questo Momento
	return m.di_squadra("D").filter(func(p): return m.s.pers[p].mom == m.s.mom).map(func(p): return "P%d" % p)

static func _portata(m: Motore) -> Dictionary:
	var r := {}
	for b in _cacciatori_attivi(m):
		var v := {m.pezzo(b).c: 1.0}
		for q in m.percorsi(m.pezzo(b).c):
			v[q.d] = 1.0
		for c in v.keys():
			for x in Motore.VIC[c]:
				if not v.has(x):
					v[x] = 0.35
		for c in v:
			r[c] = r.get(c, 0.0) + v[c]
	return r

static func _rischio(m: Motore, c: String, d: Dictionary, port: Dictionary) -> float:
	return P.paura * IA._trovato(c, d, port, 2.0) * (1.4 if _diverse(m) >= 3 else 1.0) * (1.5 if m.s.ev.size() <= 6 else 1.0)

## Città dove Dracula può creare un Servo: quelle delle carte che ha in mano
static func _culle(m: Motore) -> Array:
	if m.in_gioco("S").size() + m.s.prep.size() >= 3:
		return []
	var pres := m.presidi()
	return m.s.pers[0].mano.filter(func(k): return not pres.has(k) and (m.s.croce == "" or Motore.area(m.s.croce) != Motore.area(k)))

static func _posto(m: Motore, c: String, d: Dictionary, port: Dictionary) -> float:
	var w := -_rischio(m, c, d, port)
	var mx := -3.0
	var usato: bool = "servo" in m.s.pers[0].us
	for k in _culle(m):
		mx = maxf(mx, 4.0 - 1.5 * IA.MOSSE[c][k] + (3.0 if k == c and not usato else 0.0))
	w += mx
	for b in m.pedine("D"):
		if m.pezzo(b).c == c:
			w -= 2.5
		elif Motore.dist(m.pezzo(b).c, c) == 1:
			w -= 0.4
	if c == "castello":
		w -= 1.5
	return w

static func _valore_carta(m: Motore, k: String) -> float:
	var z: Dictionary = m.s.pers[0]
	var w: float = {"V": 0.5, "G": 0.6, "P": 0.3}[Motore.colore_carta(k)]
	if k in _culle(m) and z.c != "":
		w += maxf(0.0, 2.0 - 0.6 * IA.MOSSE[z.c][k])
	if m.s.tane.size() < 3 and not k in m.s.tane.values():
		for b in m.in_gioco("B"):
			w += maxf(0.0, 1.8 - 0.7 * IA.MOSSE[m.pezzo(b).c][k])
	return w

static func _dracula(m: Motore, o: Array) -> Array:
	var z: Dictionary = m.s.pers[0]
	var port := _portata(m)
	var ora := 0.0
	if z.c != "":
		ora = _posto(m, z.c, IA._marginale(m.s.cred["0"]), port) if z.nas else -6.5 - (2.0 if m.s.ev.size() <= 6 else 0.0)
	var memo := {}
	var arr := m.arrivi("P0") if z.c != "" else {}
	var v := []
	for x in o:
		v.append(_voto_dra(m, x, z, port, ora, arr, memo))
	return v

static func _voto_dra(m: Motore, x: Dictionary, z: Dictionary, port: Dictionary, ora: float, arr: Dictionary, memo: Dictionary) -> float:
	var sp: int = z.mano.size()
	match x.t:
		"fine":
			return 0.0
		"servo":
			return 12.0 if x.m == "entra" else 9.0
		"tana":
			var w: float = {"dracula": 0.6, "servi": 0.2 + 0.8 * m.in_gioco("S").size(), "tiro": 0.0}[x.q]
			return 6.0 + w - 0.3 * _vicini(m, x.c)
		"muovi":
			var a: Array = arr[x.c].a
			var ch := str(a)
			if not memo.has(ch):
				memo[ch] = IA._dopo_mossa(m, 0, a)
			return _posto(m, x.c, memo[ch], port) - 0.3 * a.size() - ora + 0.1
		"combatti":
			return 2.2
		"pesca":
			return 2.0 - 0.2 * sp + (1.0 if _culle(m).is_empty() else 0.0)
		"pers":
			return 1.0 + 0.4 * (sp - 3) if m.s.spec.C.h.size() < 2 else -0.5
		"gioca":
			var prezzo := _valore_carta(m, x.k) - 0.12 * sp
			match x.f:
				"carrozza":
					if z.nas:
						if not memo.has("passo"):
							memo["passo"] = IA._dopo_passo(m, 0)
						return _posto(m, x.c, memo["passo"], port) - ora - 0.6 - prezzo
					return 0.8 * (IA._lontananza(m, x.c) - IA._lontananza(m, z.c)) - prezzo if "muovi" in z.us or m.s.mom == "G" else -1.0
				"supporto":
					var da: String = m.pezzo(x.x).c
					if x.x[0] == "B":
						return (3.0 if _serve_tana(m, x.c) and not _serve_tana(m, da) else 0.0) - prezzo
					return 0.8 * (_vicini(m, da) - _vicini(m, x.c)) - prezzo
				"citta":
					return 2.2 - prezzo - 0.4 * _vicini(m, x.c) + (0.8 if _serve_tana(m, x.c) else 0.0) if m.s.tane.size() < 3 else 0.2 - prezzo
		"speciale":
			return _speciale_dra(m, x.k, z, port, ora)
	return 0.0

## quanti Cacciatori sono vicini (0-2 passi)
static func _vicini(m: Motore, c: String) -> float:
	var n := 0.0
	for b in m.pedine("D"):
		n += maxf(0.0, 1.5 - 0.5 * Motore.dist(m.pezzo(b).c, c))
	return n

## Dracula ha in mano la carta di questa Città e ci può fare una Tana
static func _serve_tana(m: Motore, c: String) -> bool:
	return m.s.tane.size() < 3 and c in m.s.pers[0].mano and not c in m.s.tane.values() and (m.s.ostia == "" or Motore.area(m.s.ostia) != Motore.area(c))

static func _speciale_dra(m: Motore, k: String, z: Dictionary, port: Dictionary, ora: float) -> float:
	match k:
		"x53":
			return 5.0 if not z.nas else 0.3
		"x54", "x60":
			var d := IA._dopo_mossa(m, 0, [])
			var arr := m.arrivi("P0")
			var mx := -1e9
			for c in arr:
				if arr[c].a.is_empty():
					mx = maxf(mx, _posto(m, c, d, port))
			if z.nas or ("muovi" not in z.us and m.s.mom == "N"):
				return mx - ora - 2.5
			return mx - ora - 0.4
		"x55":
			return 3.0 if not z.nas and ("muovi" in z.us or m.s.mom == "G") else -1.0
		"x56", "x59":
			return 1.5 if not z.nas and ("muovi" in z.us or m.s.mom == "G") else -0.5
		"x57":
			return 2.0 * m._nell_area(z.c).size() if not z.nas else 0.5 * m._nell_area(z.c).size() - 1.0
		"x58":
			return 1.0
	return 0.2

static func _servitore(m: Motore, x: Dictionary) -> float:
	match x.t:
		"fine":
			return 0.0
		"terrore":
			return 6.0
		"combatti":
			return 2.4
		"muovi":
			var da: String = m.pezzo(x.b).c
			if x.b[0] == "S":
				# lontano dai Cacciatori, se hanno le Reliquie per fargli male
				return (0.5 + _mira(m, 0)) * (_vicini(m, da) - _vicini(m, x.c))
			if m.s.tane.size() < 3:
				var mx := -9.0
				var qui := -9.0
				for k in m.s.pers[0].mano:
					if _serve_tana(m, k):
						mx = maxf(mx, 3.0 - 1.2 * IA.MOSSE[x.c][k])
						qui = maxf(qui, 3.0 - 1.2 * IA.MOSSE[da][k])
				if mx > -9.0:
					return mx - qui + 0.2 * (_vicini(m, da) - _vicini(m, x.c))
			return 0.6 if not "combatti" in m.pezzo(x.b).us and m.pedine("D").any(func(b): return m.pezzo(b).c == x.c) else 0.0
	return 0.0

# ================================================================== DECISIONI
static func _dec(m: Motore, d: Dictionary, x: Dictionary, h: Dictionary, rng: RandomNumberGenerator) -> float:
	var no: bool = x.get("no", false)
	match d.k:
		"posiziona":
			var w := 0.15 * IA._rami(x.c) + rng.randf() * 0.8
			if d.sq == "C":
				w -= 0.8 * _vicini(m, x.c)
				w += 2.0 if x.c in m.s.pers[0].mano else 0.0
			else:
				for b in m.pedine("D"):
					w += 0.3 * minf(4.0, Motore.dist(x.c, m.pezzo(b).c))
			return w
		"scarta", "paga", "spingi", "minaccia", "vai", "lupo", "sbarca", "corri", "trasporto":
			pass
		"muovi1":
			if no:
				return 0.0
			var da: String = m.pezzo(x.b).c
			if d.sq == "D":
				return _utile_spinta(m, x.b, da, x.c, h, _freddo(m))
			if x.b[0] == "P":
				return 0.6 * (_peggio(m, x.c) - _peggio(m, da))
			return 0.6 * (_vicini(m, da) - _vicini(m, x.c)) - 0.05
		"fede":
			var mn := 9
			for b in m.pedine("D"):
				mn = mini(mn, IA.MOSSE[m.pezzo(b).c][x.c])
			return -float(mn)
		"mosche":
			return 0.0 if no else 1.0
		"sigilli":
			if no:
				return 0.0
			var a := 9.0
			var q := 9.0
			for b in m.pedine("D"):
				a = minf(a, IA.MOSSE[m.pezzo(b).c][x.da])
				q = minf(q, IA.MOSSE[m.pezzo(b).c][x.c])
			return a - q - 0.1
		"scartapian":
			return -_carta_cac(m, 1, x.k)
		"dichiara":
			var n := 0.0
			var dv := m.dove(0)
			for c in Motore.VIC[x.c]:
				if dv.has(c):
					n += 1.0
			return n
		"quarea":
			var q := _massa(h, x.a)
			return q * (1.0 - q)
		"ritira":
			return 0.0 if no else 1.0 + 4.0 * _mira(m, 0) - 1.2
		"scegli":
			return 0.0 if no else (1.0 if x.f == "colpito" else -1.0)
		"allerta":
			return 0.0 if no else {"artiglio": 1.5, "morso": 1.0, "colpito": 0.8, "minaccia": -0.5}.get(d.f, 0.0)
		"riprova":
			return 0.0 if no else (1.0 if d.f == "minaccia" else -1.0)
		"risorse":
			if no:
				return 0.0
			return 0.8 if x.m == "pianifica" else 0.4 + 0.4 * _carta_cac(m, d.p, x.k)
	match d.k:
		"scarta", "paga":
			return -(_valore_carta(m, x.k) if int(d.p) == 0 else _carta_cac(m, d.p, x.k))
		"spingi", "minaccia":
			if m.squadra(d.b) == "D":
				return _peggio(m, x.c)
			return -IA._rami(x.c)
		"vai", "lupo", "sbarca":
			return IA._lontananza(m, x.c) + (0.8 if x.c in m.s.pers[0].mano else 0.0)
		"trasporto":
			return -_vicini(m, x.c) + (2.0 if x.c in _culle(m) else 0.0) + rng.randf()
		"corri":
			var arr := m.arrivi("P0")
			return _posto(m, x.c, IA._dopo_mossa(m, 0, arr[x.c].a), _portata(m))
	return 0.0

## quanto è scomoda una Città per un Cacciatore: lontana da Servi, Tane, Reliquie e da Dracula
static func _peggio(m: Motore, c: String) -> float:
	var w := 0.0
	for q in m._citta_di("servi") + m._citta_di("tane"):
		w += minf(3.0, Motore.dist(c, q))
	for q in m.s.rel:
		w += 0.7 * minf(3.0, Motore.dist(c, q.c))
	if m.s.pers[0].c != "":
		w += minf(3.0, Motore.dist(c, m.s.pers[0].c))
	return w
