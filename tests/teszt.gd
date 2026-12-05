extends SceneTree
## Szabályteszt: godot --headless --path . -s res://tests/teszt.gd

var hibak := 0


func ell(felt: bool, mi: String) -> void:
	if not felt:
		hibak += 1
		print("HIBA: ", mi)


func _uj(n: int, mag := 1) -> Dictionary:
	var jk: Array = []
	for i in n:
		jk.append({"nev": "J%d" % i, "gep": true})
	return Szabaly.uj(jk, mag)


func _initialize() -> void:
	# szerepek és tudás
	for n in range(5, 11):
		for mag in 20:
			var a := _uj(n, mag)
			var o := 0
			var c := 0
			var caesar := 0
			for j in a["jatekosok"]:
				if j["caesar"]:
					caesar += 1
					ell(j["part"] == "c", "Caesar caesariánus")
				elif j["part"] == "o":
					o += 1
					ell(j["tud"].is_empty(), "optimata nem tud semmit")
				else:
					c += 1
					ell(j["tud"].size() == n - Szabaly.OPTIMATAK[n] - 1, "caesariánus ismeri a társait")
			ell(o == Szabaly.OPTIMATAK[n] and caesar == 1 and c == n - o - 1, "létszám %d" % n)
			var ci := Szabaly.caesar_index(a)
			ell(a["jatekosok"][ci]["tud"].size() == (n - Szabaly.OPTIMATAK[n] - 1 if n <= 6 else 0), "Caesar tudása %d" % n)
			ell(a["pakli"].count(Szabaly.SEN) == 6 and a["pakli"].count(Szabaly.NEP) == 11, "pakli")
	# jelölhetőség
	var a := _uj(7)
	a["elnok"] = 0
	a["elozo_elnok"] = 1
	a["elozo_konzul"] = 2
	ell(not Szabaly.jelolheto(a, 0), "a princeps nem jelölheti magát")
	ell(not Szabaly.jelolheto(a, 1), "előző princeps 7 főnél nem jelölhető")
	ell(not Szabaly.jelolheto(a, 2), "előző konzul nem jelölhető")
	ell(Szabaly.jelolheto(a, 3), "más jelölhető")
	a["jatekosok"][5]["kint"] = true
	a["jatekosok"][6]["kint"] = true
	ell(Szabaly.jelolheto(a, 1), "5 élőnél az előző princeps jelölhető")
	ell(not Szabaly.jelolheto(a, 5), "halott nem jelölhető")
	# három bukott szavazás: a nép hoz törvényt, a korlátok törlődnek
	a = _uj(5, 3)
	for kor in 3:
		var e := int(a["elnok"])
		var cel := -1
		for x in 5:
			if Szabaly.jelolheto(a, x):
				cel = x
				break
		ell(Szabaly.lep(a, e, {"t": "jelol", "cel": cel}) == "", "jelölés")
		for x in 5:
			Szabaly.lep(a, x, {"t": "szavaz", "igen": false})
	ell(int(a["sen"]) + int(a["nep"]) == 1, "káosz-törvény")
	ell(int(a["zavargas"]) == 0 and int(a["elozo_konzul"]) == -1, "káosz után törlés")
	ell(str(a["fazis"]) == "jelol", "káosz után új ülés")
	# törvényhozás + bemondás + hatalom
	a = _uj(9, 5)
	a["nep"] = 0
	var e := int(a["elnok"])
	var k := (e + 1) % 9
	Szabaly.lep(a, e, {"t": "jelol", "cel": k})
	for x in 9:
		Szabaly.lep(a, x, {"t": "szavaz", "igen": true})
	ell(str(a["fazis"]) == "elnok_lap" and a["jatekosok"][e]["kez"].size() == 3, "a princeps 3 lapot kap")
	a["jatekosok"][e]["kez"] = [Szabaly.NEP, Szabaly.NEP, Szabaly.SEN]
	ell(Szabaly.lep(a, e, {"t": "eldob", "k": 2}) == "", "eldobás")
	ell(a["jatekosok"][k]["kez"] == [Szabaly.NEP, Szabaly.NEP], "a konzul a maradék kettőt kapja")
	ell(Szabaly.lep(a, k, {"t": "veto"}) != "", "vétó csak 5 néptörvény után")
	ell(Szabaly.lep(a, k, {"t": "elfogad", "k": 0}) == "", "elfogadás")
	ell(int(a["nep"]) == 1 and str(a["fazis"]) == "bemond", "bemondás jön")
	Szabaly.lep(a, e, {"t": "bemond", "db": 1})
	Szabaly.lep(a, k, {"t": "bemond", "db": 0})
	ell(str(a["fazis"]) == "kepesseg" and str(a["kepesseg"]) == "vizsgal", "9 főnél az 1. néptörvény: levelek")
	var cel := (k + 1) % 9
	ell(Szabaly.lep(a, e, {"t": "vizsgal", "cel": cel}) == "", "vizsgálat")
	ell(str(a["jatekosok"][e]["tud"][str(cel)]) == str(a["jatekosok"][cel]["part"]), "a vizsgálat a pártot mutatja")
	Szabaly.lep(a, e, {"t": "vizsgal_bemond", "part": "o"})
	ell(str(a["fazis"]) == "jelol", "vizsgálat után új ülés")
	# Caesar konzul 3 néptörvény után
	a = _uj(6, 8)
	a["nep"] = 3
	var ci := Szabaly.caesar_index(a)
	a["elnok"] = (ci + 1) % 6
	Szabaly.lep(a, int(a["elnok"]), {"t": "jelol", "cel": ci})
	for x in 6:
		Szabaly.lep(a, x, {"t": "szavaz", "igen": true})
	ell(a["nyertes"] == "c" and a["ok"] == "rubicon", "Rubicon-győzelem")
	# proskripció: Caesar
	a = _uj(5, 9)
	ci = Szabaly.caesar_index(a)
	a["elnok"] = (ci + 1) % 5
	a["fazis"] = "kepesseg"
	a["kepesseg"] = "proskripcio"
	ell(Szabaly.lep(a, int(a["elnok"]), {"t": "proskripcio", "cel": ci}) == "", "proskripció")
	ell(a["nyertes"] == "o" and a["ok"] == "idus", "márciusi idus")
	# interrex: utána a sor ott folytatódik
	a = _uj(8, 10)
	a["elnok"] = 2
	a["sor"] = 2
	a["fazis"] = "kepesseg"
	a["kepesseg"] = "interrex"
	Szabaly.lep(a, 2, {"t": "interrex", "cel": 6})
	ell(int(a["elnok"]) == 6, "interrex elnököl")
	Szabaly.lep(a, 6, {"t": "jelol", "cel": 0})
	for x in 8:
		Szabaly.lep(a, x, {"t": "szavaz", "igen": false})
	ell(int(a["elnok"]) == 3, "interrex után a sor a 3.-nál folytatódik")
	# vétó
	a = _uj(7, 11)
	a["nep"] = 5
	e = int(a["elnok"])
	k = (e + 3) % 7
	Szabaly.lep(a, e, {"t": "jelol", "cel": k})
	for x in 7:
		Szabaly.lep(a, x, {"t": "szavaz", "igen": true})
	if a["nyertes"] == "":
		Szabaly.lep(a, e, {"t": "eldob", "k": 0})
		ell(Szabaly.lep(a, k, {"t": "veto"}) == "", "vétó kérhető")
		ell(Szabaly.lep(a, e, {"t": "veto_valasz", "igen": true}) == "", "vétó elfogadva")
		ell(int(a["zavargas"]) == 1 and str(a["fazis"]) == "jelol", "vétó után zavargás és új ülés")
	# a titkos történet (a vége képernyő „Mi történt valójában?” listája): teljes gépi meccsek
	for mag in 30:
		a = _uj(5 + mag % 6, 100 + mag)
		var lepes := 0
		while a["nyertes"] == "" and lepes < 3000:
			for x in Szabaly.varunk(a):
				Szabaly.lep(a, x, Szabaly.gep_lepes(a, x))
			lepes += 1
		var tort: Array = a["tortenet"]
		var torvenyek := 0
		for t in tort:
			match str(t["t"]):
				"ules":
					var huzott: Array = t["huzott"]
					ell(huzott.size() == 3, "ülés: 3 húzott lap")
					if int(t["dobott"]) >= 0:
						var maradt := huzott.duplicate()
						maradt.erase(int(t["dobott"]))
						ell(maradt == t["kapott"], "a konzul a maradék kettőt kapta")
						if int(t["torveny"]) >= 0:
							ell(int(t["torveny"]) in t["kapott"], "az elfogadott lap a konzulé volt")
							ell(int(t["eb"]) >= 0 or a["nyertes"] != "", "a bemondás feljegyezve")
					if int(t["torveny"]) >= 0:
						torvenyek += 1
					ell(not (bool(t["veto"]) and int(t["torveny"]) >= 0), "vétónál nincs törvény")
				"kaosz":
					torvenyek += 1
				"vizsgal":
					ell(str(t["valos"]) == str(a["jatekosok"][int(t["cel"])]["part"]), "a vizsgálat igazsága")
		ell(torvenyek == int(a["sen"]) + int(a["nep"]), "minden törvény szerepel a történetben (%d)" % mag)
		ell(not tort.is_empty(), "van történet")
	ell(Szabaly.normalizal({"jatekosok": [], "bemond": {}}).get("tortenet") is Array, "régi mentés: üres történet")
	print("hibák: ", hibak)
	quit(1 if hibak > 0 else 0)
