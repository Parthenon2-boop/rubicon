extends SceneTree
## Az online szoba titkosításának és a mentésnek a próbája:
##   godot --headless --audio-driver Dummy --path . -s res://tests/biztonsag.gd

var HALO: GDScript   # futás közben töltjük be: a játék automatikus csomópontjaira (Fiok, Nyelv) hivatkoznak
var ADAT: GDScript
var hibak := 0
var _kesz := false


func ell(felt: bool, mi: String) -> void:
	if not felt:
		hibak += 1
		print("HIBA: ", mi)


func _halo(titok: String) -> Node:
	var h: Node = HALO.new()
	h.eszkoz_titok = titok.sha256_buffer()
	return h


func _process(_d: float) -> bool:
	if _kesz:
		return true
	_kesz = true
	HALO = load("res://scripts/halo.gd")
	ADAT = load("res://scripts/adat.gd")
	_halo_proba()
	_aes_proba()
	_mentes_proba()
	print("biztonság – hibák: ", hibak)
	quit(1 if hibak > 0 else 0)
	return false


func _halo_proba() -> void:
	# a gazda kulcsa adja a szobakódot
	var g := _halo("gazda")
	var kod: String = g.gazda_kulcs()
	g.szoba(kod, true)
	ell(kod.length() == 6 and HALO.kod_kulcsbol(g.rsa_nyilvanos) == kod, "a szobakód a kulcs lenyomata")
	var v := _halo("vendeg")
	v.szoba(kod, false)
	var t := _halo("tamado")
	t.szoba(kod, false)
	ell(v.azon != t.azon and v.azon.length() == 32, "eltérő azonosítók")

	# a gazda aláírt üzenete: a vendég elfogadja, a hamisítottat, a régit és az idegen kulcsút nem
	var lobbi: Dictionary = g.alair({"t": "lobbi", "helyek": []})
	ell(str(v.gazdatol(lobbi).get("t", "")) == "lobbi", "a gazda üzenete hiteles")
	ell(t.gazdatol(lobbi).size() > 0, "a támadó is látja a nyilvános üzenetet")
	ell(v.gazdatol(lobbi).is_empty(), "ugyanaz az üzenet másodszor (újrajátszás) nem jó")
	var hamis: Dictionary = g.alair({"t": "nem", "azon": v.azon, "ok": "h_tele"})
	hamis["g"] = str(hamis["g"]).replace("h_tele", "h_verz")
	ell(v.gazdatol(hamis).is_empty(), "átírt gazdaüzenet elutasítva")
	var mas := _halo("mas_gazda")
	mas.gazda_kulcs()
	mas.szoba(kod, true)
	ell(v.gazdatol(mas.alair({"t": "lobbi", "helyek": []})).is_empty(), "idegen kulccsal aláírt (álgazda) üzenet elutasítva")
	ell(v.gazda_pem == g.rsa_nyilvanos, "a vendég a valódi gazda kulcsát tartja meg")

	# kulcs bejegyzése: csak a saját azonosítóhoz
	var kv: String = v.vendeg_kulcs()
	ell(g.vendeg_kulcs_fogad(v.azon, kv), "a vendég kulcsa elfogadva")
	var eredeti: PackedByteArray = g.vendeg_aes[v.azon]
	ell(eredeti == v.sajat_aes, "a gazda a vendég kulcsát tárolja")
	var kt: String = t.vendeg_kulcs(g.rsa_nyilvanos)
	ell(not g.vendeg_kulcs_fogad(v.azon, kt), "más kulcsa nem jegyezhető be a vendég azonosítójára")
	ell(g.vendeg_aes[v.azon] == eredeti, "a vendég kulcsa megmaradt")
	ell(g.vendeg_kulcs_fogad(t.azon, kt), "a támadó a saját helyére bejegyezheti a magáét")
	ell(not g.vendeg_kulcs_fogad(v.azon, kv), "a régi kulcsküldés újrajátszása elutasítva")

	# lépések: csak a bejegyzett kulccsal, egyszer
	var z: String = v.vendeg_zar({"t": "szavaz", "igen": true})
	var lm: Dictionary = g.vendeg_nyit(v.azon, z)
	ell(str(lm.get("t", "")) == "szavaz" and bool(lm.get("igen", false)) and not lm.has("s"), "a vendég lépése kibontva")
	ell(g.vendeg_nyit(v.azon, z).is_empty(), "ugyanaz a lépés másodszor (újrajátszás) elutasítva")
	ell(g.vendeg_nyit(v.azon, t.vendeg_zar({"t": "szavaz", "igen": false})).is_empty(), "a támadó nem léphet a vendég nevében")
	ell(not g.vendeg_nyit(t.azon, t.vendeg_zar({"t": "el"})).is_empty(), "a támadó a saját nevében léphet")

	# visszatérés újraindítás után: ugyanaz a gép (eszköztitok), új AES-kulcs – elfogadva
	OS.delay_msec(3)
	var v2 := _halo("vendeg")
	v2.szoba(kod, false)
	ell(v2.azon == v.azon, "újraindítás után ugyanaz az azonosító")
	ell(not v2.gazdatol(g.alair({"t": "all"})).is_empty(), "az új példány is elfogadja a gazdát")
	ell(g.vendeg_kulcs_fogad(v2.azon, v2.vendeg_kulcs()), "a visszatérő vendég új kulcsa elfogadva")
	ell(g.vendeg_aes[v.azon] == v2.sajat_aes and v2.sajat_aes != eredeti, "a gazda az új kulcsot használja")
	ell(g.vendeg_nyit(v.azon, v.vendeg_zar({"t": "el"})).is_empty(), "a régi kulccsal már nem lehet lépni")
	ell(not g.vendeg_nyit(v2.azon, v2.vendeg_zar({"t": "el"})).is_empty(), "az újjal igen")
	ell(not g.vendeg_kulcs_fogad(v.azon, kv), "a legelső kulcsküldés újrajátszása sem írja vissza a régi kulcsot")

	# a szoba újranyitása a mentett kulccsal: ugyanaz a kód, és a vendég elfogadja az új üzeneteket
	var g2 := _halo("gazda")
	ell(g2.gazda_kulcs(g.gazda_titkos_pem()) == kod, "újranyitás: ugyanaz a szobakód")
	g2.szoba(kod, true)
	ell(not v2.gazdatol(g2.alair({"t": "lobbi"})).is_empty(), "az újranyitott szoba üzenete is hiteles")
	ell(g2.vendeg_kulcs_fogad(v2.azon, v2.vendeg_kulcs()), "az újranyitott szobában a vendég kulcsa újra bejegyezhető")
	for h in [g, v, t, mas, v2, g2]:
		h.free()


func _aes_proba() -> void:
	var c := Crypto.new()
	var k := c.generate_random_bytes(32)
	var d := {"kez": ["s", "n"], "szoveg": "titok – ékezettel"}
	var z: String = HALO.zar(k, d)
	ell(HALO.nyit(k, z) == d, "zár/nyit oda-vissza")
	var b := Marshalls.base64_to_raw(z)
	for hely in [0, 20, b.size() - 40, b.size() - 1]:   # iv, titkosított rész, utolsó blokk, címke
		var m := b.duplicate()
		m[hely] = m[hely] ^ 1
		ell(HALO.nyit(k, Marshalls.raw_to_base64(m)).is_empty(), "megváltoztatott bájt (%d) elutasítva" % hely)
	ell(HALO.nyit(k, Marshalls.raw_to_base64(b.slice(0, b.size() - 16))).is_empty(), "levágott üzenet elutasítva")
	ell(HALO.nyit(c.generate_random_bytes(32), z).is_empty(), "más kulccsal nem nyílik")
	ell(HALO.nyit(k, "nem base64 !!").is_empty(), "szemét elutasítva")


func _mentes_proba() -> void:
	var ad: Node = ADAT.new()
	ad.mappa = "user://teszt_adat_"
	ad.torol_mentes()
	var j := {"kez": [], "tud": {}, "nev": "A"}
	var jo := func(lepes: int) -> Dictionary:
		return {"a": {"jatekosok": [j, j], "naplo": [], "pakli": [], "dobott": [], "bemond": {}, "szavazat": {},
			"fazis": "jelol", "nyertes": "", "lepes": lepes}, "helyek": [{"tipus": "ember", "nev": "A"}, {"tipus": "gep", "nev": "B"}]}
	ad.ment_jatek(jo.call(1))
	ell(not FileAccess.file_exists(ad.mappa + "mentes.json.tmp"), "nem marad .tmp")
	ell(int(ad.mentett_jatek()["a"]["lepes"]) == 1, "mentés visszaolvasva")
	ad.ment_jatek(jo.call(2))
	ell(FileAccess.file_exists(ad.mappa + "mentes.json.bak"), "az előző változat .bak-ként megmarad")
	ell(int(ad.mentett_jatek()["a"]["lepes"]) == 2, "a legújabb mentés töltődik be")
	# félbemaradt írás: a fő fájl sérült → a .bak jön
	var f := FileAccess.open(ad.mappa + "mentes.json", FileAccess.WRITE)
	f.store_string("{\"a\": {\"jatekosok\": [")
	f.close()
	ell(int(ad.mentett_jatek().get("a", {}).get("lepes", -1)) == 1, "sérült mentés helyett a .bak")
	# rossz típusok: nem omlik össze, nincs mentés
	f = FileAccess.open(ad.mappa + "mentes.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"a": 5, "helyek": "x"}))
	f.close()
	f = FileAccess.open(ad.mappa + "mentes.json.bak", FileAccess.WRITE)
	f.store_string(JSON.stringify({"a": {"jatekosok": "x", "naplo": 3}, "helyek": []}))
	f.close()
	ell(ad.mentett_jatek().is_empty(), "rossz típusú mentés: üres, nem hiba")
	ad.ment_jatek(jo.call(3))
	ad.torol_mentes()
	ell(ad.mentett_jatek().is_empty() and not FileAccess.file_exists(ad.mappa + "mentes.json.bak"), "a törlés a .bak-ot is viszi")
	# beállítás: sérült fájl → alapértékek, a statisztika rossz típusú elemei kimaradnak
	f = FileAccess.open(ad.mappa + "beallitas.json", FileAccess.WRITE)
	f.store_string("{nem json")
	f.close()
	f = FileAccess.open(ad.mappa + "statisztika.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"jatszott": {"x": 1}, "nyert": "sok", "ido": 12.5}))
	f.close()
	ad.betolt()
	ell(float(ad.stat["jatszott"]) == 0.0 and float(ad.stat["ido"]) == 12.5, "statisztika típusellenőrzéssel")
	ell(float(ad.beall["szoveg"]) == 1.0, "alap szövegméret")
	for x in ["beallitas.json", "beallitas.json.bak", "statisztika.json"]:
		DirAccess.remove_absolute(ad.mappa + x)
	ad.free()
