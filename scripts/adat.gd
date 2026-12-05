extends Node
## Beállítások, statisztika és mentés (user://).
## Az írás atomi: előbb .tmp-be, aztán átnevezés; az előző változat .bak-ként megmarad, és ha a fő
## fájl sérült (pl. áramszünet írás közben), onnan töltünk vissza.

var mappa := "user://"
var beall := {"nev": "", "nyelv": "", "zene": 0.45, "hang": 0.8, "teljes": false,
	"azon": "", "tempo": 1.0, "segit": true, "szoveg": 1.0}
var stat := {}
const STAT_ALAP := {"jatszott": 0, "nyert": 0, "o": 0, "o_nyert": 0, "c": 0, "c_nyert": 0,
	"caesar": 0, "rubicon": 0, "idus": 0, "ido": 0.0}


func _ready() -> void:
	betolt()


func betolt() -> void:
	var b := _olvas("beallitas.json")
	for k in beall:
		if b.has(k) and (typeof(b[k]) == typeof(beall[k]) or (typeof(beall[k]) != TYPE_STRING and typeof(b[k]) == TYPE_FLOAT)):
			beall[k] = type_convert(b[k], typeof(beall[k]))
	if not float(beall["szoveg"]) in [1.0, 1.25, 1.5]:
		beall["szoveg"] = 1.0
	if beall["nyelv"] == "":
		var n := OS.get_locale_language()
		beall["nyelv"] = n if n in Nyelv.NYELVEK else "en"
	if beall["azon"] == "":
		beall["azon"] = "%08x%08x" % [randi(), randi()]
		ment_beall()
	Nyelv.aktualis = beall["nyelv"]
	stat = STAT_ALAP.duplicate()
	var s := _olvas("statisztika.json")
	for k in stat:
		if s.has(k) and (s[k] is float or s[k] is int):
			stat[k] = float(s[k])


## a játékos neve: amit beírt (átírható a Beállításokban és az Új játék menüben); ha nem írt semmit,
## a fiókja neve (a launcher vagy a honlap belépése adja); végső esetben „Játékos”
func nev() -> String:
	var n: String = str(beall["nev"]).strip_edges()
	if n != "":
		return n
	if Fiok.nev.strip_edges() != "":
		return Fiok.nev.strip_edges().left(16)
	return Nyelv.t("jatekos")


## a fájl, vagy ha az hiányzik/sérült (vagy az ellenőrzésen elbukik), a .bak; ha egyik sem jó: üres szótár
func _olvas(f: String, ep := Callable()) -> Dictionary:
	var p := mappa + f
	for x in [p, p + ".bak"]:
		if FileAccess.file_exists(x):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(x))
			if d is Dictionary and (not ep.is_valid() or ep.call(d)):
				return d
	return {}


func _ir(f: String, d: Dictionary) -> void:
	var p := mappa + f
	var fa := FileAccess.open(p + ".tmp", FileAccess.WRITE)
	if fa == null:
		return
	fa.store_string(JSON.stringify(d))
	fa.close()
	if FileAccess.file_exists(p):
		if FileAccess.file_exists(p + ".bak"):
			DirAccess.remove_absolute(p + ".bak")
		DirAccess.rename_absolute(p, p + ".bak")
	DirAccess.rename_absolute(p + ".tmp", p)


func ment_beall() -> void:
	_ir("beallitas.json", beall)


## a meccs végén, az „én” szemszögéből
func meccs_vege(a: Dictionary, en: int) -> void:
	if en < 0 or en >= a["jatekosok"].size():
		return
	var j: Dictionary = a["jatekosok"][en]
	var part: String = j["part"]
	var nyert: bool = a["nyertes"] == part
	stat["jatszott"] += 1
	stat["nyert"] += 1 if nyert else 0
	stat[part] += 1
	if nyert:
		stat[part + "_nyert"] += 1
	if j["caesar"]:
		stat["caesar"] += 1
		if a["ok"] == "rubicon":
			stat["rubicon"] += 1
	if a["ok"] == "idus":
		for e in a["naplo"]:
			if str(e.get("t", "")) == "proskripcio" and e.get("caesar", false) and int(e["ki"]) == en:
				stat["idus"] += 1
	stat["ido"] += float(a.get("ido", 0.0))
	_ir("statisztika.json", stat)


func stat_torol() -> void:
	stat = STAT_ALAP.duplicate()
	_ir("statisztika.json", stat)


func ment_jatek(mentes: Dictionary) -> void:
	_ir("mentes.json", mentes)


## a mentett (befejezetlen) játszma, ha ép: a hiányzó vagy rossz típusú részek miatt ne omoljon össze
func mentett_jatek() -> Dictionary:
	return _olvas("mentes.json", mentes_ep)


const MENTES_KULCSOK := {"jatekosok": TYPE_ARRAY, "naplo": TYPE_ARRAY, "pakli": TYPE_ARRAY, "dobott": TYPE_ARRAY,
	"bemond": TYPE_DICTIONARY, "szavazat": TYPE_DICTIONARY, "fazis": TYPE_STRING, "nyertes": TYPE_STRING}


static func mentes_ep(d: Dictionary) -> bool:
	if not d.get("a") is Dictionary or not d.get("helyek") is Array:
		return false
	var a: Dictionary = d["a"]
	for k in MENTES_KULCSOK:
		if typeof(a.get(k)) != MENTES_KULCSOK[k]:
			return false
	if a["nyertes"] != "" or a["jatekosok"].is_empty() or a["jatekosok"].size() != d["helyek"].size():
		return false
	for j in a["jatekosok"]:
		if not j is Dictionary or not j.get("kez") is Array or not j.get("tud") is Dictionary:
			return false
	for h in d["helyek"]:
		if not h is Dictionary or not h.get("tipus") is String or not h.has("nev"):
			return false
	if d.has("online") and not d["online"] is Dictionary:
		return false
	return true


func torol_mentes() -> void:
	for x in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(mappa + "mentes.json" + x):
			DirAccess.remove_absolute(mappa + "mentes.json" + x)
