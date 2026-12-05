class_name Szabaly
extends RefCounted
## RUBICON – a teljes játékszabály és a gépi játékos (felület nélkül, tesztelhető).
##
## Rejtett szerepes politikai játék 5–10 főnek, Kr. e. 49, Róma. A szenátorok többsége optimata
## (a Szenátus és a köztársaság híve), de köztük rejtőznek a caesariánusok, és egyikük maga Caesar.
## Egy kör:
##   1. Jelölés: a Princeps Senatus (elnöklő szenátor) konzult jelöl.
##   2. Szavazás: mindenki nyíltan szavaz (V.R. = igen, A = nem). Bukás: nő a zavargás; 3 bukás után a
##      fórum népe maga fogad el egy törvényt (a pakli felső lapja).
##   3. Törvényhozás: a princeps 3 lapot húz, egyet titokban eldob; a konzul a maradék 2-ből egyet
##      elfogad. 5 néptörvény után a konzul vétót kérhet (néptribunusi vétó), ha a princeps is akarja.
##   4. Bemondás: a princeps és a konzul elmondja, mit kapott (hazudhat).
##   5. Végrehajtás: néptörvény után a soron lévő hatalom (elfogott levelek, interrex, madárjóslat,
##      proskripció).
## Az optimaták nyernek 5 szenátusi határozattal, vagy ha Caesart proskribálják (márciusi idus).
## A caesariánusok nyernek 6 néptörvénnyel, vagy ha 3 néptörvény után Caesart konzullá választják.
##
## Az állapot egyetlen JSON-ba írható szótár (mentés, online küldés); a véletlen is benne van.

const SEN := 0              # szenátusi határozat (optimata törvény)
const NEP := 1              # néptörvény (caesariánus törvény)
const SEN_DB := 6
const NEP_DB := 11
const SEN_GYOZ := 5
const NEP_GYOZ := 6
const MIN_JATEKOS := 5
const MAX_JATEKOS := 10
const VETO_NEP := 5         # ennyi néptörvény után van vétójog
const CAESAR_VESZELY := 3   # ennyi néptörvény után győz a caesariánus párt, ha Caesar konzul lesz

## játékosszám -> optimaták száma (a többi caesariánus, egyikük Caesar)
const OPTIMATAK := {5: 3, 6: 4, 7: 4, 8: 5, 9: 5, 10: 6}

## a néptörvény-sáv mezőinek hatalmai (1–5. néptörvény), létszám szerint
const HATALMAK := {
	"kicsi": ["", "", "joslat", "proskripcio", "proskripcio"],
	"kozep": ["", "vizsgal", "interrex", "proskripcio", "proskripcio"],
	"nagy": ["vizsgal", "vizsgal", "interrex", "proskripcio", "proskripcio"],
}


# ── Véletlen (a szótárban tárolva, hogy mentés és online után is ugyanúgy folytatódjon) ──

static func _rnd(a: Dictionary, n: int) -> int:
	var s := (int(a["rng"]) * 1103515245 + 12345) % 2147483648
	a["rng"] = s
	return (s >> 8) % maxi(n, 1)


static func _kever(a: Dictionary, t: Array) -> void:
	for i in range(t.size() - 1, 0, -1):
		var j := _rnd(a, i + 1)
		var x = t[i]
		t[i] = t[j]
		t[j] = x


# ── Új játék ────────────────────────────────────────────────

## jatekosok: [{nev, gep}], 5–10 fő
static func uj(jatekosok: Array, mag: int) -> Dictionary:
	var n := jatekosok.size()
	var a := {"rng": posmod(mag, 2147483647) + 1, "sen": 0, "nep": 0, "zavargas": 0, "kor": 1,
		"fazis": "jelol", "elnok": 0, "sor": 0, "interrex": -1, "konzul": -1,
		"elozo_elnok": -1, "elozo_konzul": -1, "szavazat": {}, "bemond": {}, "veto_kerve": false,
		"kepesseg": "", "torveny": -1, "nem_caesar": [], "vizsgalt": [], "pakli": [], "dobott": [],
		"nyertes": "", "ok": "", "naplo": [], "lepes": 0, "ido": 0.0, "gyanu": [], "jatekosok": [], "tortenet": []}
	var szerepek: Array = []
	for x in OPTIMATAK[n]:
		szerepek.append("o")
	for x in n - OPTIMATAK[n] - 1:
		szerepek.append("c")
	szerepek.append("caesar")
	_kever(a, szerepek)
	for i in n:
		a["jatekosok"].append({"nev": str(jatekosok[i].get("nev", "?")), "gep": bool(jatekosok[i].get("gep", false)),
			"part": "o" if szerepek[i] == "o" else "c", "caesar": szerepek[i] == "caesar", "kint": false,
			"tud": {}, "kez": [], "joslat": [], "latott": -1})
		a["gyanu"].append(0.0)
	# a caesariánusok ismerik egymást és Caesart; Caesar csak kis létszámnál (5–6) ismeri a társát
	for i in n:
		var j: Dictionary = a["jatekosok"][i]
		if j["part"] != "c":
			continue
		for k in n:
			if k == i or a["jatekosok"][k]["part"] != "c":
				continue
			if not j["caesar"] or n <= 6:
				j["tud"][str(k)] = "caesar" if a["jatekosok"][k]["caesar"] else "c"
	for x in SEN_DB:
		a["pakli"].append(SEN)
	for x in NEP_DB:
		a["pakli"].append(NEP)
	_kever(a, a["pakli"])
	a["elnok"] = _rnd(a, n)
	a["sor"] = a["elnok"]
	_naplo(a, {"t": "kezdet", "elnok": a["elnok"]})
	return a


static func hatalom_tabla(n: int) -> Array:
	return HATALMAK["kicsi" if n <= 6 else ("kozep" if n <= 8 else "nagy")]


static func caesarianusok_szama(n: int) -> int:
	return n - OPTIMATAK[n]


static func _naplo(a: Dictionary, e: Dictionary) -> void:
	e["n"] = a["naplo"].size()
	a["naplo"].append(e)


## A titkos történet (mi történt valójában): ülésenként a húzott, eldobott, átadott és elfogadott
## lapok, a bemondások, a vizsgálatok és jóslatok igazsága. A gazda gyűjti; csak a játék végén
## kerül nyilvánosságra (a vége képernyő „Mi történt valójában?” listája).
static func _tortenet(a: Dictionary, e: Dictionary) -> void:
	e["kor"] = int(a["kor"])
	a["tortenet"].append(e)


static func _utolso_ules(a: Dictionary) -> Dictionary:
	var t: Array = a["tortenet"]
	for k in range(t.size() - 1, -1, -1):
		if str(t[k].get("t", "")) == "ules":
			return t[k]
	return {}


## JSON után (mentés, online) a számok lebegőpontosak lesznek: visszaalakítjuk egésszé.
static func normalizal(a: Dictionary) -> Dictionary:
	for k in ["rng", "sen", "nep", "zavargas", "kor", "elnok", "sor", "interrex", "konzul", "elozo_elnok",
			"elozo_konzul", "torveny", "lepes"]:
		a[k] = int(a.get(k, 0))
	for k in ["pakli", "dobott", "nem_caesar", "vizsgalt"]:
		a[k] = Array(a.get(k, [])).map(func(x): return int(x))
	for j in a["jatekosok"]:
		j["kez"] = Array(j.get("kez", [])).map(func(x): return int(x))
		j["joslat"] = Array(j.get("joslat", [])).map(func(x): return int(x))
		j["latott"] = int(j.get("latott", -1))
	for k in a["bemond"]:
		a["bemond"][k] = int(a["bemond"][k])
	a["gyanu"] = Array(a.get("gyanu", [])).map(func(x): return float(x))
	if not a.get("tortenet") is Array:
		a["tortenet"] = []
	return a


# ── Lekérdezések ────────────────────────────────────────────

static func elok(a: Dictionary) -> Array:
	var r: Array = []
	for i in a["jatekosok"].size():
		if not a["jatekosok"][i]["kint"]:
			r.append(i)
	return r


static func jelolheto(a: Dictionary, i: int) -> bool:
	if i < 0 or i >= a["jatekosok"].size() or a["jatekosok"][i]["kint"] or i == int(a["elnok"]):
		return false
	if i == int(a["elozo_konzul"]):
		return false
	# 5 vagy kevesebb élő szenátornál csak az előző konzul nem jelölhető
	return not (i == int(a["elozo_elnok"]) and elok(a).size() > 5)


static func veto_lehet(a: Dictionary) -> bool:
	return int(a["nep"]) >= VETO_NEP and not a["veto_kerve"]


## kiknek kell most lépniük
static func varunk(a: Dictionary) -> Array:
	match str(a["fazis"]):
		"jelol", "elnok_lap", "veto", "kepesseg", "vizsgal_bemond":
			return [int(a["elnok"])]
		"szavaz":
			return elok(a).filter(func(i): return not a["szavazat"].has(str(i)))
		"konzul_lap":
			return [int(a["konzul"])]
		"bemond":
			return [int(a["elnok"]), int(a["konzul"])].filter(func(i): return not a["bemond"].has(str(i)))
	return []


static func caesar_index(a: Dictionary) -> int:
	for i in a["jatekosok"].size():
		if a["jatekosok"][i]["caesar"]:
			return i
	return -1


# ── Lépések ─────────────────────────────────────────────────

## Egy játékos lépése. Visszaad: "" ha rendben, különben a hiba kulcsa.
##  {"t":"jelol","cel":i}  {"t":"szavaz","igen":bool}  {"t":"eldob","k":kézindex}  {"t":"elfogad","k":kézindex}
##  {"t":"veto"}  {"t":"veto_valasz","igen":bool}  {"t":"bemond","db":szenátusi lapok száma}
##  {"t":"vizsgal","cel":i}  {"t":"vizsgal_bemond","part":"o"/"c"}  {"t":"interrex","cel":i}
##  {"t":"joslat"}  {"t":"proskripcio","cel":i}
static func lep(a: Dictionary, i: int, m: Dictionary) -> String:
	if a["nyertes"] != "":
		return "vege"
	if i < 0 or i >= a["jatekosok"].size() or a["jatekosok"][i]["kint"] or not i in varunk(a):
		return "nem_te"
	var j: Dictionary = a["jatekosok"][i]
	var fazis := str(a["fazis"])
	var t := str(m.get("t", ""))
	match t:
		"jelol":
			if fazis != "jelol":
				return "nem_te"
			var cel := int(m.get("cel", -1))
			if not jelolheto(a, cel):
				return "nem_lehet"
			a["konzul"] = cel
			a["szavazat"] = {}
			a["fazis"] = "szavaz"
			_naplo(a, {"t": "jelol", "ki": i, "cel": cel})
		"szavaz":
			if fazis != "szavaz":
				return "nem_te"
			a["szavazat"][str(i)] = bool(m.get("igen", true))
			if varunk(a).is_empty():
				_szavazas_vege(a)
		"eldob":
			if fazis != "elnok_lap":
				return "nem_te"
			var k := int(m.get("k", -1))
			if k < 0 or k >= j["kez"].size():
				return "nem_lehet"
			a["dobott"].append(j["kez"][k])
			j["kez"].remove_at(k)
			var kz: Dictionary = a["jatekosok"][int(a["konzul"])]
			kz["kez"] = j["kez"].duplicate()
			kz["latott"] = kz["kez"].count(SEN)
			j["atadott"] = kz["kez"].count(SEN)
			j["kez"] = []
			a["fazis"] = "konzul_lap"
			var u := _utolso_ules(a)
			if not u.is_empty():
				u["dobott"] = int(a["dobott"][-1])
				u["kapott"] = kz["kez"].duplicate()
			_naplo(a, {"t": "eldob", "ki": i})
		"elfogad":
			if fazis != "konzul_lap":
				return "nem_te"
			var k := int(m.get("k", -1))
			if k < 0 or k >= j["kez"].size():
				return "nem_lehet"
			var lap := int(j["kez"][k])
			j["kez"].remove_at(k)
			for x in j["kez"]:
				a["dobott"].append(x)
			j["kez"] = []
			_utolso_ules(a)["torveny"] = lap
			_torveny(a, lap, false)
		"veto":
			if fazis != "konzul_lap" or not veto_lehet(a):
				return "nem_lehet"
			a["veto_kerve"] = true
			a["fazis"] = "veto"
			_naplo(a, {"t": "veto_ker", "ki": i})
		"veto_valasz":
			if fazis != "veto":
				return "nem_te"
			var igen := bool(m.get("igen", false))
			_naplo(a, {"t": "veto_valasz", "ki": i, "igen": igen})
			if igen:
				_utolso_ules(a)["veto"] = true
				var kz: Dictionary = a["jatekosok"][int(a["konzul"])]
				for x in kz["kez"]:
					a["dobott"].append(x)
				kz["kez"] = []
				_pakli_ellenoriz(a)
				_zavargas(a)
				if a["nyertes"] == "" and str(a["fazis"]) == "veto":
					_kov_kor(a)
			else:
				a["fazis"] = "konzul_lap"
		"bemond":
			if fazis != "bemond":
				return "nem_te"
			var mx := 3 if i == int(a["elnok"]) else 2
			a["bemond"][str(i)] = clampi(int(m.get("db", 0)), 0, mx)
			if varunk(a).is_empty():
				_bemondas_vege(a)
		"vizsgal":
			if fazis != "kepesseg" or str(a["kepesseg"]) != "vizsgal":
				return "nem_te"
			var cel := int(m.get("cel", -1))
			if cel < 0 or cel >= a["jatekosok"].size() or cel == i or a["jatekosok"][cel]["kint"] or cel in a["vizsgalt"]:
				return "nem_lehet"
			a["vizsgalt"].append(cel)
			j["tud"][str(cel)] = a["jatekosok"][cel]["part"]
			a["vizsgal_cel"] = cel
			a["fazis"] = "vizsgal_bemond"
			_naplo(a, {"t": "vizsgal", "ki": i, "cel": cel})
		"vizsgal_bemond":
			if fazis != "vizsgal_bemond":
				return "nem_te"
			var part := "c" if str(m.get("part", "o")) == "c" else "o"
			var cel := int(a.get("vizsgal_cel", -1))
			_naplo(a, {"t": "vizsgal_bemond", "ki": i, "cel": cel, "part": part})
			_tortenet(a, {"t": "vizsgal", "ki": i, "cel": cel, "valos": str(a["jatekosok"][cel]["part"]), "mondta": part})
			_gyanu_vizsgalat(a, i, cel, part)
			_kov_kor(a)
		"interrex":
			if fazis != "kepesseg" or str(a["kepesseg"]) != "interrex":
				return "nem_te"
			var cel := int(m.get("cel", -1))
			if cel < 0 or cel >= a["jatekosok"].size() or cel == i or a["jatekosok"][cel]["kint"]:
				return "nem_lehet"
			a["interrex"] = cel
			_naplo(a, {"t": "interrex", "ki": i, "cel": cel})
			_kov_kor(a)
		"joslat":
			if fazis != "kepesseg" or str(a["kepesseg"]) != "joslat":
				return "nem_te"
			var p: Array = a["pakli"]
			j["joslat"] = p.slice(maxi(p.size() - 3, 0)).duplicate()
			j["joslat"].reverse()   # a pakli teteje a tömb vége: az első elem a legfelső lap
			_tortenet(a, {"t": "joslat", "ki": i, "lapok": j["joslat"].duplicate()})
			_naplo(a, {"t": "joslat", "ki": i})
			_kov_kor(a)
		"proskripcio":
			if fazis != "kepesseg" or str(a["kepesseg"]) != "proskripcio":
				return "nem_te"
			var cel := int(m.get("cel", -1))
			if cel < 0 or cel >= a["jatekosok"].size() or cel == i or a["jatekosok"][cel]["kint"]:
				return "nem_lehet"
			a["jatekosok"][cel]["kint"] = true
			var caesar: bool = a["jatekosok"][cel]["caesar"]
			_naplo(a, {"t": "proskripcio", "ki": i, "cel": cel, "caesar": caesar})
			if caesar:
				_vege(a, "o", "idus")
			else:
				_kov_kor(a)
		_:
			return "ismeretlen"
	a["lepes"] = int(a["lepes"]) + 1
	return ""


static func _szavazas_vege(a: Dictionary) -> void:
	var igen := 0
	var nem := 0
	for k in a["szavazat"]:
		if a["szavazat"][k]:
			igen += 1
		else:
			nem += 1
	var ok := igen > nem
	_naplo(a, {"t": "szavazas", "szav": a["szavazat"].duplicate(), "elfogadva": ok,
		"elnok": int(a["elnok"]), "konzul": int(a["konzul"])})
	if not ok:
		_zavargas(a)
		if a["nyertes"] == "" and str(a["fazis"]) == "szavaz":
			_kov_kor(a)
		return
	a["elozo_elnok"] = a["elnok"]
	a["elozo_konzul"] = a["konzul"]
	var kz: Dictionary = a["jatekosok"][int(a["konzul"])]
	if int(a["nep"]) >= CAESAR_VESZELY:
		if kz["caesar"]:
			_vege(a, "c", "rubicon")
			return
		if not int(a["konzul"]) in a["nem_caesar"]:
			a["nem_caesar"].append(int(a["konzul"]))
		_naplo(a, {"t": "nem_caesar", "ki": int(a["konzul"])})
	_pakli_ellenoriz(a)
	var e: Dictionary = a["jatekosok"][int(a["elnok"])]
	e["kez"] = []
	for x in 3:
		e["kez"].append(a["pakli"].pop_back())
	e["latott"] = e["kez"].count(SEN)
	_tortenet(a, {"t": "ules", "elnok": int(a["elnok"]), "konzul": int(a["konzul"]), "huzott": e["kez"].duplicate(),
		"dobott": -1, "kapott": [], "torveny": -1, "veto": false, "eb": -1, "kb": -1})
	a["veto_kerve"] = false
	a["fazis"] = "elnok_lap"


## egy elbukott jelölés vagy elfogadott vétó: nő a zavargás; a harmadiknál a nép maga hoz törvényt
static func _zavargas(a: Dictionary) -> void:
	a["zavargas"] = int(a["zavargas"]) + 1
	_naplo(a, {"t": "zavargas", "db": a["zavargas"]})
	if int(a["zavargas"]) >= 3:
		_pakli_ellenoriz(a)
		var lap := int(a["pakli"].pop_back())
		_tortenet(a, {"t": "kaosz", "torveny": lap})
		a["elozo_elnok"] = -1     # a káosz után bárki jelölhető
		a["elozo_konzul"] = -1
		_torveny(a, lap, true)


static func _pakli_ellenoriz(a: Dictionary) -> void:
	if a["pakli"].size() < 3:
		a["pakli"].append_array(a["dobott"])
		a["dobott"] = []
		_kever(a, a["pakli"])
		_naplo(a, {"t": "kever", "db": a["pakli"].size()})


static func _torveny(a: Dictionary, lap: int, nep_hozta: bool) -> void:
	a["zavargas"] = 0
	a["torveny"] = lap
	if lap == SEN:
		a["sen"] = int(a["sen"]) + 1
	else:
		a["nep"] = int(a["nep"]) + 1
	_naplo(a, {"t": "torveny", "lap": lap, "kaosz": nep_hozta, "elnok": -1 if nep_hozta else int(a["elnok"]),
		"konzul": -1 if nep_hozta else int(a["konzul"]), "sen": a["sen"], "nep": a["nep"]})
	if int(a["sen"]) >= SEN_GYOZ:
		_vege(a, "o", "szenatus")
		return
	if int(a["nep"]) >= NEP_GYOZ:
		_vege(a, "c", "nep")
		return
	_pakli_ellenoriz(a)
	if nep_hozta:
		_gyanu_kaosz(a)
		_kov_kor(a)
		return
	a["bemond"] = {}
	a["fazis"] = "bemond"


static func _bemondas_vege(a: Dictionary) -> void:
	var e := int(a["elnok"])
	var k := int(a["konzul"])
	_naplo(a, {"t": "bemondas", "elnok": e, "konzul": k, "e": int(a["bemond"][str(e)]),
		"k": int(a["bemond"][str(k)]), "lap": int(a["torveny"])})
	var u := _utolso_ules(a)
	if not u.is_empty():
		u["eb"] = int(a["bemond"][str(e)])
		u["kb"] = int(a["bemond"][str(k)])
	_gyanu_torveny(a, e, k, int(a["bemond"][str(e)]), int(a["bemond"][str(k)]), int(a["torveny"]))
	var h := ""
	if int(a["torveny"]) == NEP:
		h = str(hatalom_tabla(a["jatekosok"].size())[int(a["nep"]) - 1])
	if h != "":
		a["kepesseg"] = h
		a["fazis"] = "kepesseg"
		_naplo(a, {"t": "kepesseg", "ki": e, "h": h})
	else:
		_kov_kor(a)


static func _kov_kor(a: Dictionary) -> void:
	var n: int = a["jatekosok"].size()
	for j in a["jatekosok"]:
		j["kez"] = []
		j["latott"] = -1
		j.erase("atadott")
	a["kor"] = int(a["kor"]) + 1
	a["konzul"] = -1
	a["szavazat"] = {}
	a["bemond"] = {}
	a["kepesseg"] = ""
	a["veto_kerve"] = false
	if int(a["interrex"]) >= 0 and not a["jatekosok"][int(a["interrex"])]["kint"]:
		a["elnok"] = a["interrex"]
		a["interrex"] = -1
	else:
		a["interrex"] = -1
		var v := int(a["sor"])
		for _x in n:
			v = (v + 1) % n
			if not a["jatekosok"][v]["kint"]:
				break
		a["sor"] = v
		a["elnok"] = v
	a["fazis"] = "jelol"
	_naplo(a, {"t": "kor", "elnok": a["elnok"], "kor": a["kor"]})


static func _vege(a: Dictionary, ki: String, ok: String) -> void:
	a["nyertes"] = ki
	a["ok"] = ok
	a["fazis"] = "vege"
	_naplo(a, {"t": "vege", "nyertes": ki, "ok": ok})


# ── Nyilvános gyanú (amit bárki levonhat; a gépi játékosok ebből indulnak ki) ──

static func _gy(a: Dictionary, i: int, d: float) -> void:
	if i >= 0 and i < a["gyanu"].size():
		a["gyanu"][i] = clampf(float(a["gyanu"][i]) + d, -3.0, 5.0)


static func _gyanu_torveny(a: Dictionary, e: int, k: int, eb: int, kb: int, lap: int) -> void:
	var vart := mini(eb, 2)   # ha a princeps igazat mond és optimata, ennyi szenátusi lapot adott át
	if lap == NEP and kb >= 1:
		_gy(a, k, 2.0)                   # a konzul maga mondja, hogy volt szenátusi lapja, mégis néptörvényt hozott
	elif lap == SEN and kb == 0:
		_gy(a, k, 1.0)                   # nyilvánvaló hazugság
	elif kb != vart:
		_gy(a, e, 0.7)                   # ellentmondás: valamelyikük hazudik
		_gy(a, k, 0.7)
	elif lap == NEP:
		_gy(a, e, 0.2)                   # „csak néptörvényt húztam” – lehet balszerencse is
		_gy(a, k, 0.2)
	if lap == SEN:
		_gy(a, e, -0.35)
		_gy(a, k, -0.35)
	# akik ezt a kormányt megszavazták / leszavazták
	for x in a["szavazat"]:
		var i := int(x)
		if i == e or i == k:
			continue
		if a["szavazat"][x] and lap == NEP:
			_gy(a, i, 0.08)
		elif not a["szavazat"][x] and lap == SEN:
			_gy(a, i, 0.05)


static func _gyanu_kaosz(_a: Dictionary) -> void:
	pass


static func _gyanu_vizsgalat(a: Dictionary, ki: int, cel: int, part: String) -> void:
	var bizalom := clampf(0.6 - float(a["gyanu"][ki]) * 0.4, 0.1, 1.0)
	if part == "c":
		_gy(a, cel, 1.6 * bizalom)
		_gy(a, ki, 0.15)
	else:
		_gy(a, cel, -0.6 * bizalom)


# ── Gépi játékos ────────────────────────────────────────────

## Mit tud i a j játékosról: "caesar", "c", "o", vagy "" (nem tudja)
static func ismeri(a: Dictionary, i: int, j: int) -> String:
	var jj: Dictionary = a["jatekosok"][j]
	if i == j:
		return "caesar" if jj["caesar"] else str(jj["part"])
	var tud: Dictionary = a["jatekosok"][i]["tud"]
	if tud.has(str(j)):
		return str(tud[str(j)])
	return ""


## i szemszögéből mennyire gyanús j (nagy = caesariánus)
static func gyanu_szerint(a: Dictionary, i: int, j: int) -> float:
	if i == j:
		return -99.0 if str(a["jatekosok"][i]["part"]) == "o" else 99.0
	match ismeri(a, i, j):
		"c", "caesar": return 50.0 + float(a["gyanu"][j])
		"o": return -50.0
	return float(a["gyanu"][j])


## a caesariánusok csapata: i szerint j az ő oldalán áll-e (biztosan)
static func _tars(a: Dictionary, i: int, j: int) -> bool:
	return i != j and ismeri(a, i, j) in ["c", "caesar"]


static func gep_lepes(a: Dictionary, i: int) -> Dictionary:
	var j: Dictionary = a["jatekosok"][i]
	var gonosz: bool = j["part"] == "c"
	match str(a["fazis"]):
		"jelol":
			return {"t": "jelol", "cel": _gep_jelol(a, i, gonosz)}
		"szavaz":
			return {"t": "szavaz", "igen": _gep_szavaz(a, i, gonosz)}
		"elnok_lap":
			return {"t": "eldob", "k": _gep_elnok_dob(a, i, gonosz)}
		"konzul_lap":
			return _gep_konzul(a, i, gonosz)
		"veto":
			return {"t": "veto_valasz", "igen": _gep_veto_valasz(a, i, gonosz)}
		"bemond":
			return {"t": "bemond", "db": _gep_bemond(a, i, gonosz)}
		"kepesseg":
			match str(a["kepesseg"]):
				"vizsgal":
					return {"t": "vizsgal", "cel": _gep_vizsgal(a, i)}
				"interrex":
					return {"t": "interrex", "cel": _gep_interrex(a, i, gonosz)}
				"joslat":
					return {"t": "joslat"}
				"proskripcio":
					return {"t": "proskripcio", "cel": _gep_proskripcio(a, i, gonosz)}
		"vizsgal_bemond":
			return {"t": "vizsgal_bemond", "part": _gep_vizsgal_bemond(a, i, gonosz)}
	return {}


static func _zaj(a: Dictionary, m: float) -> float:
	return (_rnd(a, 1000) / 1000.0 - 0.5) * m


static func _gep_jelol(a: Dictionary, i: int, gonosz: bool) -> int:
	var jeloltek: Array = elok(a).filter(func(x): return jelolheto(a, x))
	var caesar := caesar_index(a)
	if gonosz and int(a["nep"]) >= CAESAR_VESZELY and caesar in jeloltek and _tars(a, i, caesar):
		return caesar   # Caesar konzul lesz: átlépjük a Rubicont
	var kulcs := {}
	for x in jeloltek:
		var g: float
		if gonosz:
			g = float(a["gyanu"][x])          # ártatlannak látszó jelölt…
			if _tars(a, i, x):
				g -= 0.4 if _rnd(a, 10) < 6 else -0.6   # …gyakran a társa
		else:
			g = gyanu_szerint(a, i, x)
			if int(a["nep"]) >= CAESAR_VESZELY and not x in a["nem_caesar"]:
				g += 0.35
		kulcs[x] = g + _zaj(a, 0.3)
	jeloltek.sort_custom(func(p, q): return kulcs[p] < kulcs[q])
	return int(jeloltek[0]) if not jeloltek.is_empty() else -1


static func _gep_szavaz(a: Dictionary, i: int, gonosz: bool) -> bool:
	var e := int(a["elnok"])
	var k := int(a["konzul"])
	var caesar_veszely := int(a["nep"]) >= CAESAR_VESZELY
	if gonosz:
		if caesar_veszely and a["jatekosok"][k]["caesar"] and _tars(a, i, k):
			return true
		if _tars(a, i, e) or _tars(a, i, k) or i == e or i == k:
			return true
		if int(a["sen"]) >= SEN_GYOZ - 1:
			return _rnd(a, 100) < 20      # egy szenátusi határozat, és vége: inkább ne legyen kormány
		if int(a["zavargas"]) >= 2:
			return _rnd(a, 100) < 35      # a zavargás a néptörvényeknek kedvez (11 a 17-ből)
		var g := maxf(float(a["gyanu"][e]), float(a["gyanu"][k]))
		return g + _zaj(a, 0.6) < 0.4     # kifelé optimatának látszik
	if i == e or i == k:
		return true
	var g := maxf(gyanu_szerint(a, i, e), gyanu_szerint(a, i, k))
	if g >= 40.0:
		return false
	if caesar_veszely and not k in a["nem_caesar"] and ismeri(a, i, k) != "o":
		g += 0.35 + float(a["nep"] - CAESAR_VESZELY) * 0.15
	var hatar := 0.55
	if int(a["zavargas"]) >= 2:
		hatar = 1.1                       # a véletlen törvény többnyire néptörvény: inkább legyen kormány
	return g + _zaj(a, 0.25) < hatar


static func _gep_elnok_dob(a: Dictionary, i: int, gonosz: bool) -> int:
	var kez: Array = a["jatekosok"][i]["kez"]
	var van_sen := SEN in kez
	var van_nep := NEP in kez
	if not (van_sen and van_nep):
		return 0
	var caesar: bool = a["jatekosok"][i]["caesar"]
	var szabotal := false
	if gonosz:
		var esely := 25 if caesar else 55
		if int(a["sen"]) >= SEN_GYOZ - 1:
			esely = 100
		elif int(a["nep"]) >= 2 and not caesar:
			esely = 70
		if _tars(a, i, int(a["konzul"])):
			esely = 15     # a társ úgyis tudja, mit kell tennie; így a princeps tiszta marad
		szabotal = _rnd(a, 100) < esely
	return kez.find(SEN) if szabotal else kez.find(NEP)


static func _gep_konzul(a: Dictionary, i: int, gonosz: bool) -> Dictionary:
	var kez: Array = a["jatekosok"][i]["kez"]
	var van_sen := SEN in kez
	var van_nep := NEP in kez
	if veto_lehet(a):
		if not gonosz and not van_sen:
			return {"t": "veto"}
		if gonosz and not van_nep:
			return {"t": "veto"}
	if not (van_sen and van_nep):
		return {"t": "elfogad", "k": 0}
	if not gonosz:
		return {"t": "elfogad", "k": kez.find(SEN)}
	var caesar: bool = a["jatekosok"][i]["caesar"]
	var esely := 15 if caesar else 55
	if int(a["sen"]) >= SEN_GYOZ - 1 or int(a["nep"]) >= NEP_GYOZ - 1:
		esely = 100
	elif _tars(a, i, int(a["elnok"])):
		esely = 85      # a princeps a társa: rá lehet fogni a balszerencsére
	return {"t": "elfogad", "k": kez.find(NEP) if _rnd(a, 100) < esely else kez.find(SEN)}


static func _gep_veto_valasz(a: Dictionary, i: int, gonosz: bool) -> bool:
	var atadott := int(a["jatekosok"][i].get("atadott", 0))
	if gonosz:
		return atadott > 0      # a szenátusi határozatot nem engedi át
	return atadott == 0


static func _gep_bemond(a: Dictionary, i: int, gonosz: bool) -> int:
	var j: Dictionary = a["jatekosok"][i]
	var latott := int(j["latott"])
	if not gonosz:
		return latott
	var elnok := i == int(a["elnok"])
	if elnok:
		var atadott := int(j.get("atadott", mini(latott, 2)))
		# ha szenátusi lapot dobott el, úgy tesz, mintha nem lett volna több, mint amennyit átadott
		if atadott < mini(latott, 2):
			if _tars(a, i, int(a["konzul"])):
				return atadott
			# optimata konzulnál: néha a konzulra fogja (több szenátusi lapot állít)
			return mini(atadott + 1, 3) if _rnd(a, 100) < 40 else atadott
		return latott
	# konzul: ha néptörvényt hozott, pedig volt szenátusi lapja, letagadja
	if int(a["torveny"]) == NEP and latott >= 1:
		return 0
	return latott


static func _gep_vizsgal(a: Dictionary, i: int) -> int:
	var best := -1
	var bg := -999.0
	for x in elok(a):
		if x == i or x in a["vizsgalt"]:
			continue
		var g := gyanu_szerint(a, i, x)
		if g <= -40.0 or g >= 40.0:
			g = -10.0 + _zaj(a, 1.0)    # akiről már tud, azt nem érdemes
		g += _zaj(a, 0.3)
		if g > bg:
			bg = g
			best = x
	return best


static func _gep_vizsgal_bemond(a: Dictionary, i: int, gonosz: bool) -> String:
	var cel := int(a.get("vizsgal_cel", -1))
	if cel < 0:
		return "o"
	var igazi := str(a["jatekosok"][cel]["part"])
	if not gonosz:
		return igazi
	if igazi == "c":
		return "o"                      # a társat fedezi
	return "c" if _rnd(a, 100) < 45 else "o"   # néha megrágalmaz egy optimatát


static func _gep_interrex(a: Dictionary, i: int, gonosz: bool) -> int:
	var best := -1
	var bg := 999.0
	for x in elok(a):
		if x == i:
			continue
		var g := gyanu_szerint(a, i, x)
		if gonosz:
			g = float(a["gyanu"][x]) - (1.0 if _tars(a, i, x) else 0.0)
		g += _zaj(a, 0.2)
		if g < bg:
			bg = g
			best = x
	return best


static func _gep_proskripcio(a: Dictionary, i: int, gonosz: bool) -> int:
	var best := -1
	var bg := -999.0
	for x in elok(a):
		if x == i:
			continue
		var g: float
		if gonosz:
			if _tars(a, i, x):
				continue
			g = -float(a["gyanu"][x])      # a legmegbízhatóbb optimatát teszi el láb alól
		else:
			g = gyanu_szerint(a, i, x)
			if ismeri(a, i, x) == "caesar":
				g += 100.0
		g += _zaj(a, 0.2)
		if g > bg:
			bg = g
			best = x
	if best < 0:
		for x in elok(a):
			if x != i:
				return x
	return best
