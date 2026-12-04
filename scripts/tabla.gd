class_name Tabla
extends Control
## A két törvénysáv (szenátus: 5 mező, néptörvények: 6 mező a hatalmakkal), a zavargás és a pakli.

const LAP := Vector2(84, 118)
const KOZ := 12.0
const BAL := 128.0

var n := 5                 # játékosszám (a hatalmak ehhez igazodnak)
var sen := 0
var nep := 0
var zavargas := 0
var pakli := 17
var dobott := 0


func beallit(jatekosok: int, s: int, p: int, z: int, pk: int, d: int) -> void:
	n = jatekosok
	sen = s
	nep = p
	zavargas = z
	pakli = pk
	dobott = d
	queue_redraw()


## a mező középpontja (globális), ide repül az elfogadott törvény
func mezo_hely(lap: int, db: int) -> Vector2:
	var y := 14.0 if lap == Szabaly.SEN else 172.0
	return global_position + Vector2(BAL + db * (LAP.x + KOZ), y)


func _sor(y: float, cim: String, szin: Color, db: int, mezok: int, lap: int) -> void:
	var hatter := Rect2(4, y - 8, size.x - 8, LAP.y + 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(szin.lightened(0.5).lerp(Color("c9b48e"), 0.45), 0.93)
	sb.border_color = Color(szin, 0.8)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	draw_style_box(sb, hatter)
	var sorok := cim.split(" ")
	for k in sorok.size():
		Rajz.szoveg(self, Vector2(10, y + 50 + k * 22 - (sorok.size() - 1) * 11), sorok[k], 17, Rajz.CIM, BAL - 20,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	var tabla := Szabaly.hatalom_tabla(n)
	for i in mezok:
		var r := Rect2(Vector2(BAL + i * (LAP.x + KOZ), y), LAP)
		if i < db:
			_lap(r, lap)
			continue
		draw_rect(r, Color(1, 0.96, 0.88, 0.32))
		draw_rect(r, Color(szin, 0.6), false, 2.0)
		if lap == Szabaly.NEP:
			if i < tabla.size() and str(tabla[i]) != "":
				Rajz.hatalom_ikon(self, str(tabla[i]), Rect2(r.position + Vector2(8, 10), Vector2(LAP.x - 16, 64)))
				_felirat(r, Nyelv.t("h_" + str(tabla[i])))
			if i == mezok - 1:
				Rajz.baber(self, r.get_center() - Vector2(0, 10), 24, Rajz.C_SOT)
				_felirat(r, Nyelv.t("szerep_caesar"))
			if i >= Szabaly.CAESAR_VESZELY:
				draw_rect(Rect2(r.position.x, r.end.y - 6, r.size.x, 6), Color(Rajz.NEP_SZIN.lightened(0.2), 0.9))
			if i == Szabaly.VETO_NEP - 1:
				Rajz.szoveg(self, r.position + Vector2(0, 108), "VETO", 11, Rajz.CIM, r.size.x,
					HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
		elif i == mezok - 1:
			Rajz.baber(self, r.get_center() - Vector2(0, 10), 24, Rajz.O_SOT)
			Rajz.szoveg(self, r.get_center() + Vector2(-r.size.x / 2, -4), "SPQR", 13, Rajz.O_SOT, r.size.x,
				HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)


func _felirat(r: Rect2, s: String) -> void:
	var szavak := s.split(" ")
	for k in szavak.size():
		Rajz.szoveg(self, r.position + Vector2(0, 88 + k * 13), szavak[k], 11, Rajz.TINTA_V, r.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)


func _lap(r: Rect2, lap: int) -> void:
	var sen_lap := lap == Szabaly.SEN
	Rajz.marvany(self, r, Color("dfe6ee") if sen_lap else Color("f0dcc8"), Rajz.SEN_SZIN if sen_lap else Rajz.NEP_SZIN)
	var t := Rajz.kep("lap/" + ("sen" if sen_lap else "nep"))
	var kr := Rect2(r.position + Vector2(5, 5), r.size - Vector2(10, 10))
	if t:
		Rajz.kep_rajzol(self, t, kr, Color.WHITE, 0.4)
	else:
		draw_rect(kr, Rajz.SEN_SZIN if sen_lap else Rajz.NEP_SZIN)
		Rajz.baber(self, kr.get_center(), kr.size.x * 0.32)


func _draw() -> void:
	Rajz.betuk()
	_sor(14, Nyelv.t("sav_sen"), Rajz.SEN_SZIN.lightened(0.3), sen, Szabaly.SEN_GYOZ, Szabaly.SEN)
	_sor(172, Nyelv.t("sav_nep"), Rajz.NEP_SZIN.lightened(0.3), nep, Szabaly.NEP_GYOZ, Szabaly.NEP)
	# zavargás és pakli a szenátusi sor jobb oldalán (ott marad egy mezőnyi hely)
	var x0 := BAL + Szabaly.SEN_GYOZ * (LAP.x + KOZ) + 8
	Rajz.szoveg(self, Vector2(x0, 40), Nyelv.t("zavargas"), 15, Rajz.CIM, size.x - x0 - 12,
		HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	var w := size.x - x0 - 12
	for k in 3:
		var c := Vector2(x0 + w / 2 + (k - 1) * 34, 66)
		draw_circle(c, 12, Color(1, 1, 1, 0.6))
		draw_arc(c, 12, 0, TAU, 24, Rajz.ARANY_SOT, 2.0, true)
		if k < zavargas:
			draw_circle(c, 9, Color("e0532f"))
	Rajz.szoveg(self, Vector2(x0, 108), Nyelv.t("pakli_n") % [pakli, dobott], 13, Rajz.TINTA_V, w)
