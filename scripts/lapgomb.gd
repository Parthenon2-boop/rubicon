class_name LapGomb
extends Control
## Egy törvénylap (szenátusi határozat / néptörvény), vagy a hátoldala (tipus = -1).

signal valasztva

const MERET := Vector2(100, 140)

var tipus := -1:
	set(v):
		tipus = v
		queue_redraw()
var valaszthato := false:
	set(v):
		valaszthato = v
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if v else Control.CURSOR_ARROW
		queue_redraw()
var kicsi := false
var _folotte := false
var _emel := 0.0


func _init() -> void:
	custom_minimum_size = MERET
	size = MERET
	pivot_offset = MERET / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func(): _folotte = true)
	mouse_exited.connect(func(): _folotte = false)


func meretez(m: Vector2) -> void:
	custom_minimum_size = m
	size = m
	pivot_offset = m / 2
	kicsi = m.x < 80
	queue_redraw()


func _process(delta: float) -> void:
	var cel := 12.0 if valaszthato and _folotte else 0.0
	if absf(_emel - cel) > 0.1:
		_emel = lerpf(_emel, cel, minf(delta * 12.0, 1.0))
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if valaszthato and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		valasztva.emit()


## megfordítás (a lap közepén elkeskenyedik és a másik oldalával nyílik ki)
func fordit(uj_tipus: int, ido := 0.35) -> void:
	var tw := create_tween()
	tw.tween_property(self, "scale:x", 0.0, ido / 2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): tipus = uj_tipus)
	tw.tween_property(self, "scale:x", 1.0, ido / 2).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _draw() -> void:
	var r := Rect2(Vector2(0, -_emel), size)
	if valaszthato and _folotte:
		draw_rect(r.grow(5), Color(1, 0.85, 0.4, 0.3), true)
	if tipus < 0:
		Rajz.marvany(self, r, Color("3a1414"), Rajz.ARANY)
		var t := Rajz.kep("lap/hat")
		if t:
			Rajz.kep_rajzol(self, t, r.grow(-5), Color.WHITE, 0.5)
		else:
			Rajz.baber(self, r.get_center(), size.x * 0.3)
		return
	var sen := tipus == Szabaly.SEN
	var alap := Color("dfe6ee") if sen else Color("f0dcc8")
	Rajz.marvany(self, r, alap, Rajz.SEN_SZIN if sen else Rajz.NEP_SZIN)
	var kep_r := Rect2(r.position + Vector2(6, 6), Vector2(size.x - 12, size.y * 0.64))
	var t := Rajz.kep("lap/" + ("sen" if sen else "nep"))
	if t:
		Rajz.kep_rajzol(self, t, kep_r, Color.WHITE, 0.4)
	else:
		draw_rect(kep_r, Color(Rajz.SEN_SZIN if sen else Rajz.NEP_SZIN, 0.85))
		Rajz.baber(self, kep_r.get_center(), kep_r.size.x * 0.32, Rajz.ARANY)
		Rajz.szoveg(self, kep_r.get_center() + Vector2(-kep_r.size.x / 2, 6), "SPQR" if sen else "C", 16 if sen else 26,
			Color.WHITE, kep_r.size.x, HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	draw_rect(kep_r, Color(Rajz.SEN_SZIN if sen else Rajz.NEP_SZIN, 0.9), false, 2.0)
	Rajz.betuk()
	if kicsi:
		return
	var sorok := Nyelv.t("lap_sen" if sen else "lap_nep").split("\n")
	for k in sorok.size():
		Rajz.szoveg(self, r.position + Vector2(0, size.y * 0.66 + 17 + k * 17), sorok[k], 14,
			Rajz.SEN_SZIN.darkened(0.3) if sen else Rajz.NEP_SZIN.darkened(0.2), size.x, HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
