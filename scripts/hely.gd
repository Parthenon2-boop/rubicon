class_name Hely
extends Control
## Egy szenátor helye: portré, név, tisztség, szavazótábla, amit a néző tud róla.

signal valasztva(index: int)

const MERET := Vector2(118, 172)

var index := 0
var nev := ""
var princeps := false
var konzul := false           # megválasztott vagy jelölt konzul
var jelolt := false
var szavazat := -1            # -1 nincs, 0 nem, 1 igen, 2 szavazott (rejtett)
var kint := false
var szerep := ""              # amit a néző tud: "o", "c", "caesar" vagy ""
var nem_caesar := false
var korlat := false           # az előző kormány tagja (nem jelölhető)
var kijelolheto := false
var en := false
var gep := false
var soron := false
var _t := 0.0
var _folotte := false


func _init() -> void:
	custom_minimum_size = MERET
	size = MERET
	pivot_offset = MERET / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(func(): _folotte = true; queue_redraw())
	mouse_exited.connect(func(): _folotte = false; queue_redraw())


func _process(delta: float) -> void:
	if soron or kijelolheto:
		_t += delta
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if kijelolheto and e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		valasztva.emit(index)


func frissit() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if kijelolheto else Control.CURSOR_ARROW
	queue_redraw()


func _draw() -> void:
	Rajz.betuk()
	var r := Rect2(Vector2.ZERO, size)
	var keret := Rajz.ARANY_SOT
	if princeps:
		keret = Rajz.ARANY
	if konzul:
		keret = Color("7a1f1a")
	if kijelolheto:
		keret = Color("ffe08a") if _folotte else Color(1, 0.88, 0.55, 0.55 + 0.35 * sin(_t * 4.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.82, 0.74, 0.6, 0.96)
	sb.border_color = keret
	sb.set_border_width_all(3 if (princeps or konzul or kijelolheto) else 2)
	sb.set_corner_radius_all(9)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	if soron:
		sb.shadow_color = Color(1, 0.8, 0.3, 0.35 + 0.25 * sin(_t * 4.0))
		sb.shadow_size = 12
	if kijelolheto and _folotte:
		sb.bg_color = Color(0.92, 0.84, 0.66, 1.0)
	draw_style_box(sb, r)
	var kep_r := Rect2(7, 7, size.x - 14, 104)
	var t := Rajz.kep("portre/%d" % (index % 10))
	var modul := Color(0.3, 0.3, 0.3) if kint else (Color(0.75, 0.75, 0.75) if korlat else Color.WHITE)
	if t:
		Rajz.kep_rajzol(self, t, kep_r, modul, 0.15)
	else:
		draw_rect(kep_r, Color.from_hsv(fmod(index * 0.13, 1.0), 0.3, 0.32).lerp(Color.BLACK, 0.5 if kint else 0.0))
		Rajz.szoveg(self, kep_r.position + Vector2(0, 72), nev.left(1), 56, Color(1, 1, 1, 0.45), kep_r.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	draw_rect(kep_r, Color(Rajz.ARANY_SOT, 0.9), false, 1.5)
	var nev_szin := Rajz.CIM if en else Rajz.TINTA_V
	Rajz.szoveg(self, Vector2(3, 130), nev, 16 if nev.length() < 11 else 13, nev_szin, size.x - 6,
		HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	# tisztség
	var tiszt := ""
	if princeps:
		tiszt = Nyelv.t("princeps")
	elif konzul:
		tiszt = Nyelv.t("konzul") if not jelolt else Nyelv.t("konzul") + "?"
	if tiszt != "":
		var tr := Rect2(10, 138, size.x - 20, 18)
		draw_rect(tr, Color(Rajz.ARANY if princeps else Color("c9bfae"), 0.95))
		Rajz.szoveg(self, tr.position + Vector2(0, 14), tiszt, 12, Rajz.TINTA, tr.size.x, HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	elif gep:
		Rajz.szoveg(self, Vector2(3, 153), Nyelv.t("gep_rov"), 12, Color(0.4, 0.33, 0.26, 0.8), size.x - 6)
	if nem_caesar and not kint:
		Rajz.szoveg(self, Vector2(3, 168), Nyelv.t("nem_caesar_cim"), 11, Rajz.O_SOT, size.x - 6,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.dolt_betu)
	# amit a néző tud
	if szerep != "":
		var szin := Rajz.O_SZIN.darkened(0.45) if szerep == "o" else (Color("b8352c") if szerep == "c" else Color("c99a2a"))
		var cr := Rect2(7, 87, kep_r.size.x, 22)
		draw_rect(cr, Color(szin, 0.92))
		Rajz.szoveg(self, cr.position + Vector2(0, 16), Nyelv.t("szerep_" + szerep).to_upper(), 12, Color.WHITE, cr.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
	if szavazat == 2:
		draw_circle(Vector2(size.x - 22, 22), 11, Color(0.3, 0.25, 0.2))
		Rajz.szoveg(self, Vector2(size.x - 33, 28), "?", 16, Color.WHITE, 22)
	elif szavazat >= 0:
		Rajz.tabla(self, Vector2(size.x - 26, 24), 17, szavazat == 1)
	if kint:
		Rajz.tor(self, kep_r.get_center(), 34, Color("bdbdbd"))
		var hr := Rect2(7, 87, kep_r.size.x, 22)
		draw_rect(hr, Color(0.35, 0.05, 0.05, 0.9))
		Rajz.szoveg(self, hr.position + Vector2(0, 16), Nyelv.t("halott"), 11, Color.WHITE, hr.size.x,
			HORIZONTAL_ALIGNMENT_CENTER, Rajz.cim_betu)
