class_name Rajz
extends RefCounted
## Képek betöltése (ha nincs kép, programból rajzolt helyettesítő) és a közös rajzoló segédek.

const ARANY := Color("e2c06b")
const ARANY_SOT := Color("8a6a2a")
const MARVANY := Color("ece6da")
const MARVANY_SOT := Color("b8ad9a")
const TINTA := Color("2a1d12")
const BIBOR := Color("8e1f22")
const SEN_SZIN := Color("3d5f86")      # szenátusi határozat: kékes márvány
const NEP_SZIN := Color("9a2a24")      # néptörvény: bíbor
const O_SZIN := Color("7fb0e0")
const C_SZIN := Color("ff7a6a")
## világos felülethez: sötét tinta és a pártok sötétebb színei
const TINTA_V := Color("3a2618")
const CIM := Color("7a1f1a")
const O_SOT := Color("2f5f9a")
const C_SOT := Color("b3352a")
const C_ARANY := Color("9a6a10")
const PANEL := Color(0.96, 0.92, 0.85, 0.94)

static var _tar := {}
static var cim_betu: Font = null
static var szoveg_betu: Font = null
static var dolt_betu: Font = null


static func betuk() -> void:
	if cim_betu != null:
		return
	cim_betu = load("res://fonts/Cinzel.ttf")
	szoveg_betu = load("res://fonts/EBGaramond.ttf")
	dolt_betu = load("res://fonts/EBGaramond-Italic.ttf")


## art/<ut>.webp vagy .jpg vagy .png; ha nincs, null
static func kep(ut: String) -> Texture2D:
	if _tar.has(ut):
		return _tar[ut]
	var t: Texture2D = null
	for kit in [".webp", ".jpg", ".png"]:
		var p: String = "res://art/" + ut + str(kit)
		if ResourceLoader.exists(p):
			t = load(p)
			break
	_tar[ut] = t
	return t


static func szerep_kulcs(j: Dictionary) -> String:
	return "caesar" if j["caesar"] else str(j["part"])


## márványlap kerettel
static func marvany(c: CanvasItem, r: Rect2, szin := MARVANY, keret := ARANY_SOT) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = szin
	sb.border_color = keret
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(2, 3)
	c.draw_style_box(sb, r)
	c.draw_rect(r.grow(-6), Color(keret, 0.6), false, 1.0)


## babérkoszorú (két ív levelekkel)
static func baber(c: CanvasItem, kozep: Vector2, r: float, szin := ARANY) -> void:
	for s in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for k in 13:
			var t := deg_to_rad(110.0 + k * 11.0)
			pts.append(kozep + Vector2(cos(t) * r * s, sin(t) * r))
		c.draw_polyline(pts, szin.darkened(0.2), maxf(r * 0.06, 1.2), true)
		for k in range(1, 12, 2):
			var t := deg_to_rad(110.0 + k * 11.0)
			var p := kozep + Vector2(cos(t) * r * s, sin(t) * r)
			var irany := Vector2(-sin(t) * s, cos(t)).normalized()
			var kifele := (p - kozep).normalized()
			for o in [-1.0, 1.0]:
				var lev: Vector2 = p + (kifele * o * 0.55 + irany * 0.4) * r * 0.32
				_level(c, p, lev, r * 0.11, szin)


static func _level(c: CanvasItem, a: Vector2, b: Vector2, sz: float, szin: Color) -> void:
	var m := (a + b) / 2
	var n := (b - a).normalized().orthogonal() * sz
	c.draw_colored_polygon(PackedVector2Array([a, m + n, b, m - n]), szin)


## tőr (a proskripció és a márciusi idus jele)
static func tor(c: CanvasItem, kozep: Vector2, r: float, szin := Color("d8d8d8")) -> void:
	var fel := Vector2(0.45, -1).normalized()
	var csucs := kozep + fel * r
	var ar := kozep - fel * r * 0.25
	var n := fel.orthogonal() * r * 0.13
	c.draw_colored_polygon(PackedVector2Array([csucs, ar + n, ar - n]), szin)
	c.draw_line(ar + n * 2.4, ar - n * 2.4, ARANY, maxf(r * 0.1, 2.0), true)
	c.draw_line(ar, kozep - fel * r * 0.75, Color("6b3a1e"), maxf(r * 0.14, 2.0), true)


## szavazótábla: V.R. (uti rogas, igen) vagy A (antiquo, nem)
static func tabla(c: CanvasItem, kozep: Vector2, r: float, igen: bool) -> void:
	betuk()
	var rr := Rect2(kozep - Vector2(r, r * 0.75), Vector2(r * 2, r * 1.5))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2f6b3a") if igen else Color("8e2320")
	sb.border_color = Color("e9dcb8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	c.draw_style_box(sb, rr)
	var s := "V·R" if igen else "A"
	var f := int(r * (0.9 if igen else 1.2))
	c.draw_string(cim_betu, Vector2(rr.position.x, kozep.y + f * 0.36), s, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, f, Color.WHITE)


static func szoveg(c: CanvasItem, hol: Vector2, s: String, meret: int, szin: Color, szel := -1.0,
		igazit := HORIZONTAL_ALIGNMENT_CENTER, betu: Font = null) -> void:
	betuk()
	var f: Font = betu if betu != null else szoveg_betu
	c.draw_string(f, hol, s, igazit, szel, meret, szin)


static func kep_rajzol(c: CanvasItem, t: Texture2D, r: Rect2, modul := Color.WHITE, fuggoleges := 0.12) -> void:
	# kitölti a téglalapot az arány megtartásával (a túllógó részt levágja), a kép teteje felé igazítva
	var ts := t.get_size()
	var ar := maxf(r.size.x / ts.x, r.size.y / ts.y)
	var meret := r.size / ar
	var forras := Rect2(Vector2((ts.x - meret.x) / 2.0, (ts.y - meret.y) * fuggoleges), meret)
	c.draw_texture_rect_region(t, r, forras, modul)


## egy hatalom ikonja (kép, ha van; különben rajzolt jel)
static func hatalom_ikon(c: CanvasItem, h: String, r: Rect2) -> void:
	var t := kep("hatalom/" + h)
	if t:
		kep_rajzol(c, t, r, Color.WHITE, 0.5)
		return
	var k := r.get_center()
	var m := minf(r.size.x, r.size.y) * 0.38
	match h:
		"vizsgal":   # pecsétes levél
			c.draw_rect(Rect2(k - Vector2(m, m * 0.65), Vector2(m * 2, m * 1.3)), Color("e9dcb8"))
			c.draw_polyline(PackedVector2Array([k - Vector2(m, m * 0.65), k + Vector2(0, m * 0.1), k + Vector2(m, -m * 0.65)]), TINTA, 2.0, true)
			c.draw_circle(k + Vector2(0, m * 0.15), m * 0.28, BIBOR)
		"interrex":  # babér
			baber(c, k, m, ARANY)
		"joslat":    # madár
			c.draw_polyline(PackedVector2Array([k + Vector2(-m, -m * 0.2), k + Vector2(-m * 0.4, -m * 0.6), k, k + Vector2(m * 0.4, -m * 0.6), k + Vector2(m, -m * 0.2)]), Color("e9dcb8"), maxf(m * 0.16, 2.0), true)
			c.draw_circle(k + Vector2(0, m * 0.1), m * 0.18, Color("e9dcb8"))
		"proskripcio":
			tor(c, k, m)
