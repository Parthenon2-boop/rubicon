extends SceneTree
## A felület néhány útjának próbája (vissza gomb, kilépés animáció közben, online szoba újranyitása):
##   godot --headless --audio-driver Dummy --path . -s res://tests/felulet.gd
## A „SCRIPT ERROR” sorok is hibát jeleznek a kimenetben.

var hibak := 0
var _m: Control


func ell(felt: bool, mi: String) -> void:
	if not felt:
		hibak += 1
		print("HIBA: ", mi)


func _initialize() -> void:
	_fut.call_deferred()


func _var(n: int) -> void:
	for x in n:
		await process_frame


func _fut() -> void:
	var adat: Node = root.get_node("Adat")
	adat.mappa = "user://teszt_felulet_"
	adat.torol_mentes()
	root.get_node("Halo").url = "ws://127.0.0.1:9/"   # nincs ott semmi: a kapcsolódás gyorsan elbukik
	_m = load("res://main.tscn").instantiate()
	root.add_child(_m)
	await _var(2)
	# vissza gomb a menükben
	_m._beall_menu()
	_m._vissza()
	ell(not _m._vissza_fv.is_valid(), "a beállításokból vissza a főmenübe")
	# játék: vissza → szünet, újra → bezárul
	_m.helyek = [{"tipus": "ember", "nev": "A", "azon": ""}]
	for n in 4:
		_m.helyek.append({"tipus": "gep", "nev": "G%d" % n, "azon": ""})
	_m.mod = "helyi"
	_m._indit_uj()
	await _var(2)
	_m._vissza()
	ell(is_instance_valid(_m._szunet), "a vissza gomb játék közben a szünet menüt nyitja")
	_m._vissza()
	await _var(1)
	ell(not is_instance_valid(_m._szunet), "másodszorra bezárja")
	# kilépés animáció közben: a félbemaradt esemény nem nyúlhat a régi csomópontokhoz
	var lepes := 0
	while _m.a["naplo"].size() < 12 and lepes < 200:
		for x in Szabaly.varunk(_m.a):
			Szabaly.lep(_m.a, x, Szabaly.gep_lepes(_m.a, x))
		lepes += 1
	_m._latott = 1
	for k in 6:
		await _var(5)
		if k == 2:
			_m._fomenu()
	await create_timer(3.0).timeout
	ell(not _m.jatek_fut, "a főmenüben vagyunk")
	# online mentés és újranyitás: ugyanaz a kulcs, ugyanaz a kód
	var halo: Node = root.get_node("Halo")
	var kod: String = halo.gazda_kulcs()
	var a: Dictionary = Szabaly.uj([{"nev": "G"}, {"nev": "V"}, {"nev": "c1", "gep": true}, {"nev": "c2", "gep": true}, {"nev": "c3", "gep": true}], 5)
	adat.ment_jatek({"a": a, "helyek": [{"tipus": "ember", "nev": "G", "azon": "x"}, {"tipus": "tavoli", "nev": "V", "azon": "y", "kulcs": true},
		{"tipus": "gep", "nev": "c1", "azon": ""}, {"tipus": "gep", "nev": "c2", "azon": ""}, {"tipus": "gep", "nev": "c3", "azon": ""}],
		"online": {"rsa": halo.gazda_titkos_pem()}})
	ell(adat.mentett_jatek().has("online"), "az online mentés ép")
	_m._szoba_ujranyit(adat.mentett_jatek())   # (a _folytat ugyanezt hívja, ha be van lépve a fiók)
	await _var(2)
	ell(halo.kod == kod, "újranyitás: ugyanaz a szobakód")
	ell(_m.helyek[1]["tipus"] == "kiesett" and not _m.helyek[1]["kulcs"], "a vendég helye kiesett, kulcsra vár")
	ell(_m.helyek[0]["azon"] == halo.azon, "a gazda helye a saját azonosítójával")
	await create_timer(1.0).timeout
	adat.torol_mentes()
	print("felület – hibák: ", hibak)
	quit(1 if hibak > 0 else 0)
