extends SceneTree
## Gépi meccsek: szabályhibák keresése és az egyensúly mérése.
##   godot --headless --path . -s res://tests/egyensuly.gd

func _initialize() -> void:
	var hibak := 0
	for n in range(Szabaly.MIN_JATEKOS, Szabaly.MAX_JATEKOS + 1):
		var gyoz := {"o": 0, "c": 0}
		var okok := {}
		var korok := 0
		var DB := 400
		for m in DB:
			var jk: Array = []
			for i in n:
				jk.append({"nev": "G%d" % i, "gep": true})
			var a := Szabaly.uj(jk, m * 7919 + n)
			var lepes := 0
			while a["nyertes"] == "" and lepes < 3000:
				var v := Szabaly.varunk(a)
				if v.is_empty():
					print("HIBA: senki nem lép, fázis=", a["fazis"])
					hibak += 1
					break
				var i: int = v[0]
				var mit := Szabaly.gep_lepes(a, i)
				var h := Szabaly.lep(a, i, mit)
				if h != "":
					print("HIBA: ", h, " ", mit, " fázis=", a["fazis"], " képesség=", a["kepesseg"])
					hibak += 1
					break
				lepes += 1
				if lepes % 7 == 0:   # mentés/online: JSON-on át is ugyanúgy megy tovább
					a = Szabaly.normalizal(JSON.parse_string(JSON.stringify(a)))
			if a["nyertes"] == "":
				print("HIBA: nem ért véget")
				hibak += 1
				continue
			var lapok: int = a["pakli"].size() + a["dobott"].size() + int(a["sen"]) + int(a["nep"])
			if lapok != 17:
				print("HIBA: lapszám ", lapok)
				hibak += 1
			gyoz[a["nyertes"]] += 1
			okok[a["ok"]] = int(okok.get(a["ok"], 0)) + 1
			korok += int(a["kor"])
		print("%d fő: optimaták %d%%, caesariánusok %d%%, átlag %.1f kör  %s" % [n, gyoz["o"] * 100 / DB,
			gyoz["c"] * 100 / DB, korok / float(DB), okok])
	print("hibák: ", hibak)
	quit(1 if hibak > 0 else 0)
