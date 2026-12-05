extends Control
## RUBICON – menük, asztal, ülések, animációk, online szoba.

var VERZIO: String = str(ProjectSettings.get_setting("application/config/version", "1.0.0"))  # a kiadáskor a címkéből (vX.Y.Z) íródik be
const GEP_NEVEK := ["Cicero", "Cato", "Brutus", "Cassius", "Crassus", "Lepidus", "Curio", "Bibulus", "Varro", "Hortensius"]
const CSET_DB := 8

var mod := ""                 # "helyi", "gazda", "vendeg"
var a: Dictionary = {}
var helyek: Array = []        # {tipus: ember/gep/tavoli/kiesett, nev, azon, kulcs}
var en := -1                  # online: az én helyem
var nezo := -1                # akinek a titkait mutatjuk (-1: senkiét)
var jatek_fut := false

var _kepernyo: Control
var _anim := false
var _latott := 0
var _gep_ido := 0.0
var _vege_mutatva := false
var _fedo: Control = null
var _gazda_csend := 0.0
var _latott_gazda := {}
var _el_t := 0.0
var _kuldott_lepes := -1
var _auto := false             # próbafuttatás: a saját lépéseimet is a gép teszi meg
var _ujra_frissit := false
var _fedo_gomb: Button = null
var _utolso_szav := {}         # a legutóbbi (felfedett) szavazás, a következő ülésig látszik
var _bemondas := {}            # a legutóbbi bemondás (a helyek alatt)
var _lat := {"sen": 0, "nep": 0, "zav": 0}   # amit a tábla éppen mutat (az animációkhoz)
var _vissza_fv := Callable()   # a „vissza” gomb (Android) célja a menükben; üres: a főmenüben kilépés
var _szunet: Control = null
var _gen := 0                  # nő, ha az asztal megszűnik vagy újraépül: a félbemaradt animációk ebből látják

# asztal elemei
var _hely_nodek: Array = []
var _tabla: Tabla
var _naplo: RichTextLabel
var _szerep_kep: TextureRect
var _szerep_nev: Label
var _szerep_szoveg: RichTextLabel
var _kez: HBoxContainer
var _kez_cim: Label
var _akcio: VBoxContainer
var _ido: Label
var _cset_kinek: OptionButton


func _ready() -> void:
	Rajz.betuk()
	theme = _tema()
	Halo.uzenet.connect(_halo_uzenet)
	Halo.allapot_valtozott.connect(_halo_allapot)
	get_tree().auto_accept_quit = true
	get_tree().quit_on_go_back = false   # az Android „vissza” gombját magunk kezeljük (_vissza)
	if bool(Adat.beall["teljes"]) and not OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	var args := OS.get_cmdline_user_args()
	for p in args:
		if p.begins_with("--kep="):
			_kepernyokep(p.trim_prefix("--kep="), args)
			return
		if p == "--proba-helyi":
			_helyi_proba()
			return
		if p.begins_with("--proba-gazda="):
			_halo_proba(p.trim_prefix("--proba-gazda="), true)
			return
		if p.begins_with("--proba-vendeg="):
			_halo_proba(p.trim_prefix("--proba-vendeg="), false)
			return
	_fomenu()


# ── Kinézet ────────────────────────────────────────────────

func _stilus(szin: Color, keret: Color, sarok := 8, vastag := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = szin
	s.border_color = keret
	s.set_border_width_all(vastag)
	s.set_corner_radius_all(sarok)
	s.set_content_margin_all(8)
	return s


## a görgethető, hosszú szövegek (szabály, napló, szerepleírás, a vége lista) betűmérete a beállított
## szövegméret szerint; a rögzített 1280×720-as asztal elrendezése nem nagyít (ott nem férne el)
func _sm(px: int) -> int:
	return roundi(px * float(Adat.beall["szoveg"]))


func _tema() -> Theme:
	var t := Theme.new()
	t.default_font = Rajz.szoveg_betu
	t.default_font_size = 20
	for o in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", o, _stilus(Color("8e2a22"), Color("c9a24a")))
		t.set_stylebox("hover", o, _stilus(Color("a8352b"), Color("f0d27a")))
		t.set_stylebox("pressed", o, _stilus(Color("6e1d17"), Color("f0d27a")))
		t.set_stylebox("disabled", o, _stilus(Color(0.62, 0.55, 0.5, 0.8), Color("b0a48e")))
		t.set_stylebox("focus", o, StyleBoxEmpty.new())
		t.set_color("font_color", o, Color("f1e2bd"))
		t.set_color("font_hover_color", o, Color("fff3d0"))
		t.set_color("font_disabled_color", o, Color("e8e0d0"))
		t.set_font("font", o, Rajz.cim_betu)
		t.set_font_size("font_size", o, 17)
	t.set_stylebox("panel", "PanelContainer", _stilus(Rajz.PANEL, Color("b08a3e"), 12))
	t.set_stylebox("normal", "LineEdit", _stilus(Color("efe3c8"), Color("b08a3e")))
	t.set_stylebox("focus", "LineEdit", _stilus(Color("efe3c8"), Color("8e2a22")))
	t.set_color("font_color", "LineEdit", Rajz.TINTA_V)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.4, 0.33, 0.26, 0.6))
	t.set_color("font_color", "Label", Rajz.TINTA_V)
	t.set_color("default_color", "RichTextLabel", Rajz.TINTA_V)
	for o in ["CheckBox"]:
		t.set_color("font_color", o, Rajz.TINTA_V)
		t.set_color("font_hover_color", o, Rajz.CIM)
		t.set_color("font_pressed_color", o, Rajz.TINTA_V)
	t.set_font("normal_font", "RichTextLabel", Rajz.szoveg_betu)
	t.set_font("italics_font", "RichTextLabel", Rajz.dolt_betu)
	t.set_font("bold_font", "RichTextLabel", Rajz.cim_betu)
	t.set_font_size("normal_font_size", "RichTextLabel", _sm(17))
	t.set_font_size("bold_font_size", "RichTextLabel", _sm(16))
	t.set_font_size("italics_font_size", "RichTextLabel", _sm(17))
	t.set_stylebox("panel", "PopupMenu", _stilus(Color("dccdb0"), Color("b08a3e")))
	t.set_color("font_color", "PopupMenu", Rajz.TINTA_V)
	t.set_color("font_hover_color", "PopupMenu", Rajz.CIM)
	t.set_stylebox("hover", "PopupMenu", _stilus(Color("ead9b8"), Color("ead9b8"), 4, 0))
	return t


func _uj_kepernyo(hatter := true) -> Control:
	if _kepernyo:
		_kepernyo.queue_free()
	_fedo = null
	_vissza_fv = _fomenu
	_gen += 1
	_kepernyo = Control.new()
	_kepernyo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_kepernyo)
	if hatter:
		var h := TextureRect.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		h.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		h.texture = Rajz.kep("hatter")
		h.modulate = Color(0.72, 0.66, 0.6)
		_kepernyo.add_child(h)
		if h.texture == null:
			var cr := ColorRect.new()
			cr.set_anchors_preset(Control.PRESET_FULL_RECT)
			cr.color = Color("6b5a44")
			_kepernyo.add_child(cr)
	return _kepernyo


func _panel(szulo: Control, szel := 480.0) -> VBoxContainer:
	var kozep := CenterContainer.new()
	kozep.set_anchors_preset(Control.PRESET_FULL_RECT)
	szulo.add_child(kozep)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = szel
	kozep.add_child(p)
	var m := MarginContainer.new()
	for o in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + o, 18)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	return v


func _cimke(szulo: Node, s: String, meret := 20, kozepre := true, cim := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", meret)
	if cim:
		l.add_theme_font_override("font", Rajz.cim_betu)
		l.add_theme_color_override("font_color", Rajz.CIM)
	if kozepre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	szulo.add_child(l)
	return l


func _gomb(szulo: Node, s: String, mit: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.pressed.connect(func():
		Hang.szol("kattint")
		mit.call())
	szulo.add_child(b)
	return b


func _sor(szulo: Node, felirat: String, elem: Control) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	szulo.add_child(h)
	var l := _cimke(h, felirat, 19, false)
	l.custom_minimum_size.x = 170
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	elem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(elem)


func _valaszto(elemek: Array, kiv: int) -> OptionButton:
	var o := OptionButton.new()
	for e in elemek:
		o.add_item(str(e))
	o.select(kiv)
	return o


func _csuszka(ertek: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = ertek
	s.custom_minimum_size.x = 200
	return s


static func _ido_szoveg(mp: float) -> String:
	var m := int(mp) / 60
	return "%d:%02d" % [m, int(mp) % 60]


# ── Menük ──────────────────────────────────────────────────

func _fomenu(hiba := "") -> void:
	Halo.bezar()
	jatek_fut = false
	mod = ""
	var k := _uj_kepernyo()
	_vissza_fv = Callable()
	var v := _panel(k, 460)
	var cim := _cimke(v, Nyelv.t("cim").to_upper(), 58, true, true)
	cim.add_theme_constant_override("outline_size", 3)
	cim.add_theme_color_override("font_outline_color", Color(0.9, 0.75, 0.4, 0.8))
	_cimke(v, Nyelv.t("alcim"), 18).add_theme_font_override("font", Rajz.dolt_betu)
	if hiba != "":
		_cimke(v, hiba, 18).add_theme_color_override("font_color", Rajz.C_SOT)
	var sz := _gomb(v, Nyelv.t("szabaly"), _szabaly_menu)
	sz.add_theme_stylebox_override("normal", _stilus(Color("a8781e"), Color("f0d27a")))
	var mentett := Adat.mentett_jatek()
	if not mentett.is_empty():
		_gomb(v, Nyelv.t("folytat_online" if mentett.has("online") else "folytat"), _folytat)
	_gomb(v, Nyelv.t("uj_jatek"), _uj_jatek_menu)
	_gomb(v, Nyelv.t("online"), _online_menu)
	_gomb(v, Nyelv.t("stat"), _stat_menu)
	_gomb(v, Nyelv.t("beall"), _beall_menu)
	if not OS.has_feature("web"):
		_gomb(v, Nyelv.t("kilep"), func(): get_tree().quit())
	_cimke(v, "v" + VERZIO, 13).modulate = Color(1, 1, 1, 0.5)


func _szabaly_menu(vissza := Callable()) -> void:
	var k := _uj_kepernyo()
	var v := _panel(k, 900)
	_cimke(v, Nyelv.t("szabaly"), 32, true, true)
	v.add_child(_szabaly_doboz(520))
	_gomb(v, Nyelv.t("vissza"), vissza if vissza.is_valid() else _fomenu)


func _szabaly_doboz(mag: float) -> ScrollContainer:
	var g := ScrollContainer.new()
	g.custom_minimum_size = Vector2(860, mag)
	g.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size.x = 840
	r.text = Nyelv.t("szabaly_szoveg")
	g.add_child(r)
	return g


func _uj_jatek_menu() -> void:
	var k := _uj_kepernyo()
	var v := _panel(k, 860)
	_cimke(v, Nyelv.t("uj_jatek"), 30, true, true)
	_cimke(v, Nyelv.t("uj_magyaraz"), 16)
	var racs := GridContainer.new()
	racs.columns = 2
	racs.add_theme_constant_override("h_separation", 24)
	racs.add_theme_constant_override("v_separation", 6)
	v.add_child(racs)
	var sorok: Array = []
	for i in Szabaly.MAX_JATEKOS:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		racs.add_child(h)
		_cimke(h, "%d." % (i + 1), 18, false).custom_minimum_size.x = 30
		var tip := _valaszto([Nyelv.t("ember"), Nyelv.t("gep"), Nyelv.t("ures")], 0 if i == 0 else (1 if i < 7 else 2))
		tip.custom_minimum_size.x = 140
		h.add_child(tip)
		var n := LineEdit.new()
		n.max_length = 14
		n.text = Adat.nev() if i == 0 else GEP_NEVEK[i]
		n.custom_minimum_size.x = 210
		h.add_child(n)
		sorok.append([tip, n])
	var info := _cimke(v, "", 16)
	var indit := Button.new()
	var ellenoriz := func():
		var db := 0
		var ember := 0
		for s in sorok:
			if s[0].selected != 2:
				db += 1
			if s[0].selected == 0:
				ember += 1
		indit.disabled = db < Szabaly.MIN_JATEKOS or ember == 0
		if db >= Szabaly.MIN_JATEKOS:
			info.text = Nyelv.t("letszam") % [db, Szabaly.OPTIMATAK[db], Szabaly.caesarianusok_szama(db)]
		else:
			info.text = Nyelv.t("keves")
	for s in sorok:
		s[0].item_selected.connect(func(_x): ellenoriz.call())
	ellenoriz.call()
	indit.text = Nyelv.t("indit")
	indit.pressed.connect(func():
		helyek = []
		for s in sorok:
			if s[0].selected == 2:
				continue
			var nev: String = s[1].text.strip_edges()
			if nev == "":
				nev = GEP_NEVEK[helyek.size()]
			helyek.append({"tipus": "ember" if s[0].selected == 0 else "gep", "nev": nev.left(14), "azon": ""})
		if helyek[0]["tipus"] == "ember" and str(helyek[0]["nev"]) != Adat.nev():
			Adat.beall["nev"] = helyek[0]["nev"]
			Adat.ment_beall()
		mod = "helyi"
		_indit_uj())
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	indit.custom_minimum_size.x = 220
	h.add_child(indit)
	_gomb(h, Nyelv.t("vissza"), _fomenu).custom_minimum_size.x = 220


func _beall_menu(vissza := Callable()) -> void:
	var k := _uj_kepernyo()
	var v := _panel(k, 560)
	_cimke(v, Nyelv.t("beall"), 32, true, true)
	var nev := LineEdit.new()
	nev.max_length = 14
	nev.text = Adat.nev() if str(Adat.beall["nev"]).strip_edges() != "" or Fiok.nev != "" else ""
	nev.placeholder_text = Nyelv.t("jatekos")
	_sor(v, Nyelv.t("nev"), nev)
	var ny := _valaszto(Nyelv.NYELVEK.map(func(x): return Nyelv.NEVEK[x]), maxi(Nyelv.NYELVEK.find(Adat.beall["nyelv"]), 0))
	_sor(v, Nyelv.t("nyelv"), ny)
	var z := _csuszka(float(Adat.beall["zene"]))
	_sor(v, Nyelv.t("zene"), z)
	z.value_changed.connect(func(x): Adat.beall["zene"] = x; Hang.hangero())
	var h := _csuszka(float(Adat.beall["hang"]))
	_sor(v, Nyelv.t("hangok"), h)
	h.value_changed.connect(func(x): Adat.beall["hang"] = x; Hang.szol("lap"))
	var tempok := [0.7, 1.0, 1.5]
	var te := _valaszto([Nyelv.t("lassu"), Nyelv.t("normal"), Nyelv.t("gyors")], maxi(tempok.find(float(Adat.beall["tempo"])), 1))
	_sor(v, Nyelv.t("tempo"), te)
	var meretek := [1.0, 1.25, 1.5]
	var sm := _valaszto(meretek.map(func(x): return "%d%%" % roundi(x * 100)), maxi(meretek.find(float(Adat.beall["szoveg"])), 0))
	_sor(v, Nyelv.t("szoveg_meret"), sm)
	var tk := CheckBox.new()
	tk.button_pressed = bool(Adat.beall["teljes"])
	tk.text = Nyelv.t("teljes")
	if not OS.has_feature("web"):
		v.add_child(tk)
	_gomb(v, Nyelv.t("ment"), func():
		Adat.beall["nev"] = nev.text.strip_edges().left(14)
		Adat.beall["nyelv"] = Nyelv.NYELVEK[ny.selected]
		Nyelv.aktualis = Adat.beall["nyelv"]
		Adat.beall["tempo"] = tempok[te.selected]
		Adat.beall["szoveg"] = meretek[sm.selected]
		theme = _tema()
		if not OS.has_feature("web") and tk.button_pressed != bool(Adat.beall["teljes"]):
			Adat.beall["teljes"] = tk.button_pressed
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if tk.button_pressed else DisplayServer.WINDOW_MODE_WINDOWED)
		Adat.ment_beall()
		if vissza.is_valid():
			vissza.call()
		else:
			_fomenu())


func _stat_menu() -> void:
	var k := _uj_kepernyo()
	var v := _panel(k, 520)
	_cimke(v, Nyelv.t("stat"), 32, true, true)
	var s := Adat.stat
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 30)
	v.add_child(g)
	var sorok := [["s_jatszott", int(s["jatszott"])],
		["s_nyert", "%d (%d%%)" % [int(s["nyert"]), int(100.0 * s["nyert"] / maxf(s["jatszott"], 1))]],
		["s_o", "%d / %d" % [int(s["o_nyert"]), int(s["o"])]],
		["s_c", "%d / %d" % [int(s["c_nyert"]), int(s["c"])]],
		["s_caesar", int(s["caesar"])],
		["s_rubicon", int(s["rubicon"])],
		["s_idus", int(s["idus"])],
		["s_ido", _ido_szoveg(float(s["ido"]))]]
	for sor in sorok:
		_cimke(g, Nyelv.t(sor[0]), 19, false)
		var l := _cimke(g, str(sor[1]), 19, false)
		l.add_theme_color_override("font_color", Rajz.CIM)
	var torol: Button
	torol = _gomb(v, Nyelv.t("stat_torol"), func():
		if torol.text != Nyelv.t("biztos"):
			torol.text = Nyelv.t("biztos")
		else:
			Adat.stat_torol()
			_stat_menu())
	_gomb(v, Nyelv.t("vissza"), _fomenu)


# ── Online szoba ───────────────────────────────────────────

func _online_menu() -> void:
	var v := _panel(_uj_kepernyo(), 500)
	_cimke(v, Nyelv.t("online"), 32, true, true)
	Fiok.beolvas()
	if not Fiok.belepve():
		_cimke(v, Nyelv.t("belepes_kell_web" if OS.has_feature("web") else "belepes_kell"), 17).custom_minimum_size.x = 460
		if OS.has_feature("web"):
			_gomb(v, Nyelv.t("belepes"), func(): JavaScriptBridge.eval("window.open('../../fiok.html', '_blank')", true))
		else:
			var fn := LineEdit.new()
			fn.placeholder_text = Nyelv.t("fioknev_email")
			v.add_child(fn)
			var jsz := LineEdit.new()
			jsz.placeholder_text = Nyelv.t("jelszo")
			jsz.secret = true
			v.add_child(jsz)
			var uz := _cimke(v, "", 15)
			var bg: Button
			bg = _gomb(v, Nyelv.t("belep_itt"), func():
				if fn.text.strip_edges() == "" or jsz.text == "":
					return
				bg.disabled = true
				uz.text = "…"
				Fiok.belep(fn.text.strip_edges(), jsz.text, func(hiba: String):
					if hiba == "":
						_online_menu()
					else:
						bg.disabled = false
						uz.text = Nyelv.t("belep_rossz" if hiba == "rossz" else "h_szerver")))
		_gomb(v, Nyelv.t("ujra_nez"), _online_menu)
		_gomb(v, Nyelv.t("vissza"), _fomenu)
		return
	if str(Adat.beall["nev"]).strip_edges() == "" and Fiok.nev != "":
		Adat.beall["nev"] = Fiok.nev.left(14)
		Adat.ment_beall()
	var nev := LineEdit.new()
	nev.max_length = 14
	nev.text = str(Adat.beall["nev"])
	nev.placeholder_text = Nyelv.t("jatekos")
	_sor(v, Nyelv.t("nev"), nev)
	var ment := func():
		Adat.beall["nev"] = nev.text.strip_edges()
		Adat.ment_beall()
	_gomb(v, Nyelv.t("szoba_uj"), func():
		ment.call()
		_szoba_nyit())
	var kod := LineEdit.new()
	kod.max_length = 7
	kod.placeholder_text = "ABC234"
	_sor(v, Nyelv.t("kod"), kod)
	_gomb(v, Nyelv.t("szoba_be"), func():
		ment.call()
		if kod.text.strip_edges().replace("-", "").length() >= 6:
			_csatlakozas(kod.text))
	_gomb(v, Nyelv.t("vissza"), _fomenu)


## a szobakód a gazda kulcsából jön (lásd Halo.kod_kulcsbol)
func _szoba_nyit() -> void:
	mod = "gazda"
	en = 0
	jatek_fut = false
	helyek = [{"tipus": "ember", "nev": Adat.nev(), "azon": "", "kulcs": true}]
	_latott_gazda = {}
	_varakozo()
	await get_tree().process_frame
	Halo.csatlakozik(Halo.gazda_kulcs(), true)
	helyek[0]["azon"] = Halo.azon


## a mentett online játszma szobájának újranyitása (a gazda gépe összeomlott vagy kilépett):
## ugyanaz a kulcs, ugyanaz a szobakód; a vendégek ugyanazzal a kóddal térhetnek vissza
func _szoba_ujranyit(m: Dictionary) -> void:
	mod = "gazda"
	en = 0
	nezo = 0
	jatek_fut = false
	a = Szabaly.normalizal(m["a"])
	helyek = m["helyek"]
	for h in helyek:
		if h["tipus"] in ["tavoli", "kiesett"]:
			h["tipus"] = "kiesett"   # amíg vissza nem jön, a gép lép helyette
			h["kulcs"] = false
	_latott_gazda = {}
	_varakozo()
	await get_tree().process_frame
	var kod := Halo.gazda_kulcs(str(m["online"].get("rsa", "")))
	Halo.csatlakozik(kod, true)
	helyek[0]["azon"] = Halo.azon
	_vege_mutatva = false
	_latott = a["naplo"].size()
	_asztal()
	_naplo_ir(Nyelv.t("n_ujranyitva") % (kod.substr(0, 3) + "-" + kod.substr(3)), Rajz.ARANY)


func _csatlakozas(kod: String) -> void:
	mod = "vendeg"
	helyek = []
	a = {}
	en = -1
	jatek_fut = false
	_gazda_csend = 0.0
	Halo.csatlakozik(kod)
	_varakozo()


func _varakozo() -> void:
	var v := _panel(_uj_kepernyo(), 420)
	_cimke(v, Nyelv.t("kapcsol"), 24)
	_gomb(v, Nyelv.t("vissza"), _fomenu)


func _lobbi() -> void:
	var v := _panel(_uj_kepernyo(), 700)
	_cimke(v, Nyelv.t("kod_kuld" if mod == "gazda" else "varunk"), 18)
	var kl := _cimke(v, Halo.kod.substr(0, 3) + "-" + Halo.kod.substr(3), 46, true, true)
	kl.add_theme_color_override("font_color", Rajz.CIM)
	if mod == "gazda":
		_gomb(v, Nyelv.t("masol"), func(): DisplayServer.clipboard_set(Halo.kod))
	var racs := GridContainer.new()
	racs.columns = 2
	racs.add_theme_constant_override("h_separation", 40)
	v.add_child(racs)
	for i in Szabaly.MAX_JATEKOS:
		var s: String = Nyelv.t("ures")
		if i < helyek.size():
			s = str(helyek[i]["nev"])
			if helyek[i]["tipus"] == "gep":
				s += "  (%s)" % Nyelv.t("gep")
			elif not bool(helyek[i].get("kulcs", true)):
				s += "  …"
		_cimke(racs, "%d.  %s" % [i + 1, s], 18, false)
	if mod == "gazda":
		var h := HBoxContainer.new()
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(h)
		_gomb(h, Nyelv.t("gep_be"), func():
			if helyek.size() < Szabaly.MAX_JATEKOS:
				helyek.append({"tipus": "gep", "nev": GEP_NEVEK[helyek.size()], "azon": "", "kulcs": true})
				_lobbi_kuld()
				_lobbi())
		_gomb(h, Nyelv.t("gep_ki"), func():
			for i in range(helyek.size() - 1, 0, -1):
				if helyek[i]["tipus"] == "gep":
					helyek.remove_at(i)
					break
			_lobbi_kuld()
			_lobbi())
		var kesz := true
		for x in helyek:
			if not bool(x.get("kulcs", true)):
				kesz = false
		var indit := _gomb(v, Nyelv.t("indit"), func():
			_indit_uj())
		indit.disabled = helyek.size() < Szabaly.MIN_JATEKOS or not kesz
		if helyek.size() < Szabaly.MIN_JATEKOS:
			_cimke(v, Nyelv.t("keves"), 15)
	_gomb(v, Nyelv.t("vissza"), _fomenu)


func _helyek_lista() -> Array:
	return helyek.map(func(h): return {"nev": h["nev"], "tipus": h["tipus"], "azon": h["azon"], "kulcs": bool(h.get("kulcs", true))})


func _lobbi_kuld() -> void:
	Halo.kuld({"t": "lobbi", "helyek": _helyek_lista(), "pem": Halo.rsa_nyilvanos})


func _halo_allapot(s: String) -> void:
	if s == "kesz":
		if mod == "gazda":
			if jatek_fut:
				_allapot_kuld()
			else:
				_lobbi_kuld()
				_lobbi()
		elif mod == "vendeg":
			Halo.kuld({"t": "be", "azon": Halo.azon, "nev": Adat.nev(), "v": Halo.PROTOKOLL})
	else:
		_fomenu(Nyelv.t("h_bontva" if s == "bontva" else "h_szerver"))


func _hely_azon(azon: String) -> int:
	for i in helyek.size():
		if azon != "" and str(helyek[i]["azon"]) == azon:
			return i
	return -1


const TITKOK := ["part", "caesar", "tud", "kez", "joslat", "latott", "atadott"]


## A gazdához a vendégek nyers üzenetei jönnek: a „be” csak helyet kér, a „kulcs” a vendég saját
## szobatitkával igazolt (Halo.vendeg_kulcs_fogad), a „lep” a hely bejegyzett kulcsával lezárt és
## sorszámozott lépés (Halo.vendeg_nyit) – csak ez utóbbi kettő számít jelenlétnek. A vendéghez csak
## a gazda aláírt üzenetei jutnak el (Halo.gazdatol).
func _halo_uzenet(m: Dictionary) -> void:
	var t := str(m.get("t", ""))
	var azon := str(m.get("azon", ""))
	if mod == "gazda":
		var i := _hely_azon(azon)
		match t:
			"be":
				if int(m.get("v", 0)) != Halo.PROTOKOLL:
					Halo.kuld({"t": "nem", "azon": azon, "ok": "h_verzio"})
				elif i >= 0:
					if jatek_fut:
						Halo.kuld({"t": "lobbi", "helyek": _helyek_lista(), "pem": Halo.rsa_nyilvanos})
						_allapot_kuld()
					else:
						_lobbi_kuld()
				elif not jatek_fut and helyek.size() < Szabaly.MAX_JATEKOS and azon.length() == 32:
					var n := str(m.get("nev", "")).strip_edges().left(14)
					helyek.append({"tipus": "tavoli", "nev": n if n != "" else Nyelv.t("jatekos"), "azon": azon, "kulcs": false})
					_latott_gazda[azon] = 0.0
					Hang.szol("kurt")
					_lobbi_kuld()
					_lobbi()
				else:
					Halo.kuld({"t": "nem", "azon": azon, "ok": "h_tele"})
			"kulcs":
				if i >= 0 and helyek[i]["tipus"] in ["tavoli", "kiesett"] and Halo.vendeg_kulcs_fogad(azon, str(m.get("k", ""))):
					helyek[i]["kulcs"] = true
					_jelen(i)
					if jatek_fut:
						_allapot_kuld()
					else:
						_lobbi_kuld()
						_lobbi()
			"lep":
				if i < 0:
					return
				var lm := Halo.vendeg_nyit(azon, str(m.get("z", "")))
				if lm.is_empty():
					return
				_jelen(i)
				match str(lm.get("t", "")):
					"el":
						pass
					"cset":
						var k := int(lm.get("k", 0))
						var cel := int(lm.get("cel", -1))
						if jatek_fut and k >= 0 and k < CSET_DB and cel >= -1 and cel < helyek.size():
							_cset_mutat(i, k, cel)
							Halo.kuld({"t": "cset", "i": i, "k": k, "cel": cel})
					_:
						if jatek_fut:
							_lep(i, lm)
	elif mod == "vendeg":
		_gazda_csend = 0.0
		match t:
			"cset":
				if jatek_fut:
					_cset_mutat(int(m.get("i", -1)), int(m.get("k", 0)), int(m.get("cel", -1)))
			"nem":
				if azon == Halo.azon:
					_fomenu(Nyelv.t(str(m.get("ok", "h_tele"))))
			"lobbi":
				helyek = m.get("helyek", [])
				en = _hely_azon(Halo.azon)
				if en >= 0:
					var sajat: Dictionary = helyek[en]
					if not bool(sajat.get("kulcs", false)) or Halo.sajat_aes.is_empty():
						Halo.kuld({"t": "kulcs", "azon": Halo.azon, "k": Halo.vendeg_kulcs()})
				if not jatek_fut and en >= 0:
					_lobbi()
			"all":
				helyek = m.get("helyek", [])
				var i := _hely_azon(Halo.azon)
				if i < 0 or not m.get("a") is Dictionary:
					return
				en = i
				var uj: Dictionary = m["a"]
				var titok := Halo.nyit(Halo.sajat_aes, str(m.get("titkok", {}).get(Halo.azon, "")))
				if not titok.is_empty():
					var j: Dictionary = uj["jatekosok"][en]
					for kk in TITKOK:
						if titok.has(kk):
							j[kk] = titok[kk]
						elif kk == "atadott":
							j.erase(kk)
					# a többiekről, akiket ismerek (társak), a „tud”-ból látszik minden szükséges
				uj = Szabaly.normalizal(uj)
				var uj_jatek := not jatek_fut or int(uj.get("lepes", 0)) < int(a.get("lepes", 0))
				a = uj
				nezo = en
				if uj_jatek:
					_latott = maxi(a["naplo"].size() - 1, 0)
					_asztal()
				_ujra_frissit = true


## a gazdánál: a távoli játékos hiteles üzenetet küldött, tehát itt van
func _jelen(i: int) -> void:
	_latott_gazda[str(helyek[i]["azon"])] = 0.0
	if helyek[i]["tipus"] == "kiesett":
		helyek[i]["tipus"] = "tavoli"
		if jatek_fut:
			_naplo_ir(Nyelv.t("n_visszajott") % helyek[i]["nev"], Color("9fd27a"))


## a gazda mindenkinek elküldi az állapotot; a titkokat vendégenként a saját kulcsával zárja le
func _allapot_kuld() -> void:
	var nyilt := _nyilvanos_allapot()
	var titkok := {}
	for h in helyek:
		var az := str(h["azon"])
		if h["tipus"] in ["tavoli", "kiesett"] and Halo.vendeg_aes.has(az):
			var i := _hely_azon(az)
			var j: Dictionary = a["jatekosok"][i]
			var t := {}
			for kk in TITKOK:
				if j.has(kk):
					t[kk] = j[kk]
			titkok[az] = Halo.zar(Halo.vendeg_aes[az], t)
	Halo.kuld({"t": "all", "a": nyilt, "helyek": _helyek_lista(), "titkok": titkok})


func _nyilvanos_allapot() -> Dictionary:
	var m: Dictionary = a.duplicate(true)
	if m["nyertes"] != "":
		return m   # a játék végén minden kiderül (a titkos történettel együtt)
	m["tortenet"] = []
	m["rng"] = 0
	m["pakli"] = m["pakli"].map(func(_x): return 0)
	m["dobott"] = m["dobott"].map(func(_x): return 0)
	for j in m["jatekosok"]:
		j["part"] = "o"
		j["caesar"] = false
		j["tud"] = {}
		j["kez"] = j["kez"].map(func(_x): return 0)
		j["joslat"] = []
		j["latott"] = -1
		j.erase("atadott")
	if m["fazis"] == "szavaz":
		for k in m["szavazat"]:
			m["szavazat"][k] = true
	if m["fazis"] == "bemond":
		for k in m["bemond"]:
			m["bemond"][k] = 0
	return m


func _kuld_lepes(lm: Dictionary) -> void:
	if en >= 0 and not Halo.sajat_aes.is_empty():
		Halo.kuld({"t": "lep", "azon": Halo.azon, "z": Halo.vendeg_zar(lm)})


# ── Játék indítása ─────────────────────────────────────────

func _indit_uj() -> void:
	var jk: Array = []
	for h in helyek:
		jk.append({"nev": h["nev"], "gep": h["tipus"] == "gep"})
	a = Szabaly.uj(jk, randi())
	_vege_mutatva = false
	if mod == "gazda":
		en = 0
		nezo = 0
		_allapot_kuld()
	else:
		nezo = _egyetlen_ember()
	_latott = a["naplo"].size()
	_asztal()
	_mentes()
	_szerep_bemutato()


func _folytat() -> void:
	var m := Adat.mentett_jatek()
	if m.is_empty():
		_fomenu()
		return
	if m.get("online") is Dictionary:
		Fiok.beolvas()
		if not Fiok.belepve():
			_online_menu()   # a szobához belépés kell; utána a főmenüből újra „Folytatás”
			return
		_szoba_ujranyit(m)
		return
	a = Szabaly.normalizal(m["a"])
	helyek = m["helyek"]
	mod = "helyi"
	_vege_mutatva = false
	nezo = _egyetlen_ember()
	_latott = a["naplo"].size()
	_asztal()


func _mentes() -> void:
	if not jatek_fut or a["nyertes"] != "":
		return
	if mod == "helyi":
		Adat.ment_jatek({"a": a, "helyek": helyek})
	elif mod == "gazda":
		# online: a gazda is ment (a szoba kulcsával), hogy összeomlás után ugyanazt a szobát nyithassa újra
		Adat.ment_jatek({"a": a, "helyek": helyek, "online": {"rsa": Halo.gazda_titkos_pem()}})


func _emberek() -> Array:
	var r: Array = []
	for i in helyek.size():
		if helyek[i]["tipus"] == "ember":
			r.append(i)
	return r


func _egyetlen_ember() -> int:
	var e := _emberek()
	return e[0] if e.size() == 1 else -1


func _helyi_ember(i: int) -> bool:
	if i < 0 or i >= helyek.size():
		return false
	if mod == "helyi":
		return helyek[i]["tipus"] == "ember"
	return i == en


## kinek a nevében lép a gép: gépi játékos, vagy kiesett online játékos (a gazdánál)
func _gepi(i: int) -> bool:
	var t: String = helyek[i]["tipus"]
	return t == "gep" or (mod == "gazda" and t == "kiesett") or (_auto and _helyi_ember(i))


# ── Az asztal ──────────────────────────────────────────────

func _asztal() -> void:
	jatek_fut = true
	_anim = false
	_utolso_szav = {}
	_bemondas = {}
	_lat = {"sen": int(a["sen"]), "nep": int(a["nep"]), "zav": int(a["zavargas"])}
	var k := _uj_kepernyo()
	var hatter := k.get_child(0) as TextureRect
	if hatter:
		hatter.modulate = Color(0.6, 0.54, 0.5)
	# szenátorok
	_hely_nodek = []
	var n: int = a["jatekosok"].size()
	var lep := 124.0
	var x0 := 640.0 - (n * lep - 6.0) / 2.0
	for i in n:
		var h := Hely.new()
		h.index = i
		h.position = Vector2(x0 + i * lep, 6)
		h.valasztva.connect(_hely_kattint)
		k.add_child(h)
		_hely_nodek.append(h)
	# törvénysávok
	_tabla = Tabla.new()
	_tabla.position = Vector2(12, 186)
	_tabla.size = Vector2(824, 316)
	k.add_child(_tabla)
	# jobb oldal: menü, idő, napló, üzenetek
	var np := PanelContainer.new()
	np.position = Vector2(846, 188)
	np.size = Vector2(422, 318)
	k.add_child(np)
	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 4)
	np.add_child(nv)
	var fej := HBoxContainer.new()
	fej.add_theme_constant_override("separation", 8)
	nv.add_child(fej)
	var szunet := Button.new()
	szunet.custom_minimum_size = Vector2(44, 34)
	szunet.tooltip_text = Nyelv.t("szunet")
	var ikon := Control.new()
	ikon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikon.set_anchors_preset(Control.PRESET_FULL_RECT)
	ikon.draw.connect(func():
		for i in 3:
			ikon.draw_line(Vector2(12, 10 + i * 7), Vector2(32, 10 + i * 7), Color("f3e6cc"), 3.0, true))
	szunet.add_child(ikon)
	szunet.pressed.connect(_szunet_menu)
	fej.add_child(szunet)
	_ido = Label.new()
	_ido.add_theme_font_size_override("font_size", 16)
	_ido.add_theme_font_override("font", Rajz.cim_betu)
	_ido.add_theme_color_override("font_color", Rajz.CIM)
	_ido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ido.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fej.add_child(_ido)
	_naplo = RichTextLabel.new()
	_naplo.bbcode_enabled = true
	_naplo.scroll_following = true
	_naplo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_naplo.add_theme_font_size_override("normal_font_size", _sm(15))
	_naplo.add_theme_font_size_override("bold_font_size", _sm(14))
	nv.add_child(_naplo)
	var cs := HBoxContainer.new()
	cs.add_theme_constant_override("separation", 4)
	nv.add_child(cs)
	_cset_kinek = OptionButton.new()
	_cset_kinek.add_theme_font_size_override("font_size", 13)
	_cset_kinek.custom_minimum_size.x = 110
	_cset_kinek.add_item(Nyelv.t("mindenki"))
	for i in n:
		_cset_kinek.add_item(str(a["jatekosok"][i]["nev"]))
	cs.add_child(_cset_kinek)
	var cm := MenuButton.new()
	cm.text = Nyelv.t("mondd")
	cm.flat = false
	cm.add_theme_font_size_override("font_size", 14)
	for c in CSET_DB:
		cm.get_popup().add_item(Nyelv.t("cs%d" % c), c)
	cm.get_popup().id_pressed.connect(_cset_kuld)
	cm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cs.add_child(cm)
	# lent: szerep, lapok, teendő
	var sp := PanelContainer.new()
	sp.position = Vector2(12, 514)
	sp.size = Vector2(330, 198)
	k.add_child(sp)
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	sp.add_child(sh)
	_szerep_kep = TextureRect.new()
	_szerep_kep.custom_minimum_size = Vector2(110, 170)
	_szerep_kep.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_szerep_kep.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	sh.add_child(_szerep_kep)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(sv)
	_szerep_nev = Label.new()
	_szerep_nev.add_theme_font_override("font", Rajz.cim_betu)
	_szerep_nev.add_theme_font_size_override("font_size", 18)
	_szerep_nev.add_theme_color_override("font_color", Rajz.CIM)
	sv.add_child(_szerep_nev)
	_szerep_szoveg = RichTextLabel.new()
	_szerep_szoveg.bbcode_enabled = true
	_szerep_szoveg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_szerep_szoveg.add_theme_font_size_override("normal_font_size", _sm(14))
	_szerep_szoveg.add_theme_font_size_override("bold_font_size", _sm(13))
	_szerep_szoveg.add_theme_font_size_override("italics_font_size", _sm(14))
	sv.add_child(_szerep_szoveg)
	var kp := PanelContainer.new()
	kp.position = Vector2(352, 514)
	kp.size = Vector2(420, 198)
	k.add_child(kp)
	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 2)
	kp.add_child(kv)
	_kez_cim = Label.new()
	_kez_cim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kez_cim.add_theme_font_override("font", Rajz.cim_betu)
	_kez_cim.add_theme_font_size_override("font_size", 15)
	_kez_cim.add_theme_color_override("font_color", Rajz.CIM)
	_kez_cim.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_kez_cim.custom_minimum_size = Vector2(400, 20)
	kv.add_child(_kez_cim)
	_kez = HBoxContainer.new()
	_kez.alignment = BoxContainer.ALIGNMENT_CENTER
	_kez.add_theme_constant_override("separation", 14)
	_kez.custom_minimum_size.y = 144
	kv.add_child(_kez)
	var ap := PanelContainer.new()
	ap.position = Vector2(782, 514)
	ap.size = Vector2(486, 198)
	k.add_child(ap)
	_akcio = VBoxContainer.new()
	_akcio.add_theme_constant_override("separation", 6)
	_akcio.alignment = BoxContainer.ALIGNMENT_CENTER
	ap.add_child(_akcio)
	_naplo_ir(Nyelv.t("n_kezdet") % [n, Szabaly.caesarianusok_szama(n)], Rajz.ARANY)
	_naplo_ir(Nyelv.t("n_kor") % [int(a["kor"]), _jnev(int(a["elnok"]))], Color("cdb88e"))
	_frissit()


func _naplo_ir(s: String, szin := Color("eadbb8")) -> void:
	# a színek sötét háttérre valók: a világos naplóban sötétítve
	szin = Rajz.TINTA_V if szin == Color("eadbb8") else szin.darkened(0.5)
	if _naplo:
		_naplo.append_text("[color=#%s]%s[/color]\n" % [szin.to_html(false), s])


func _jnev(i: int) -> String:
	if i < 0 or i >= a["jatekosok"].size():
		return "?"
	return str(a["jatekosok"][i]["nev"])


func _lap_nev(lap: int) -> String:
	return Nyelv.t("lap_sen_r" if lap == Szabaly.SEN else "lap_nep_r")


## minden kijelzés az állapotból (és abból, hogy kinek a szemével nézünk)
func _frissit() -> void:
	if not jatek_fut or _tabla == null:
		return
	var fazis := str(a["fazis"])
	var var_ra := Szabaly.varunk(a)
	var vege: bool = a["nyertes"] != ""
	_tabla.beallit(a["jatekosok"].size(), int(_lat["sen"]), int(_lat["nep"]), int(_lat["zav"]),
		a["pakli"].size(), a["dobott"].size())
	_ido.text = "%s   ·   %s" % [Nyelv.t("kor_n") % int(a["kor"]), _ido_szoveg(float(a["ido"]))]
	var en_lepek := _en_lepek()
	var cel_valaszt := en_lepek and not _anim and (fazis == "jelol" or (fazis == "kepesseg" and str(a["kepesseg"]) != "joslat"))
	for h: Hely in _hely_nodek:
		var i := h.index
		var j: Dictionary = a["jatekosok"][i]
		h.nev = str(j["nev"])
		h.princeps = int(a["elnok"]) == i and not vege
		h.konzul = int(a["konzul"]) == i and not vege
		h.jelolt = h.konzul and fazis == "szavaz"
		h.kint = j["kint"]
		h.gep = helyek[i]["tipus"] == "gep" if i < helyek.size() else false
		h.en = i == nezo
		h.soron = i in var_ra and not vege
		h.nem_caesar = i in a["nem_caesar"]
		h.korlat = fazis == "jelol" and not vege and i != int(a["elnok"]) and not j["kint"] and not Szabaly.jelolheto(a, i)
		h.szavazat = -1
		if fazis == "szavaz" and a["szavazat"].has(str(i)):
			h.szavazat = 2
		elif _utolso_szav.has(str(i)):
			h.szavazat = 1 if _utolso_szav[str(i)] else 0
		if vege:
			h.szerep = Rajz.szerep_kulcs(j)
		elif nezo >= 0:
			h.szerep = Szabaly.ismeri(a, nezo, i)
		else:
			h.szerep = ""
		h.kijelolheto = false
		if cel_valaszt and not j["kint"] and i != nezo:
			match fazis:
				"jelol":
					h.kijelolheto = Szabaly.jelolheto(a, i)
				"kepesseg":
					h.kijelolheto = not (str(a["kepesseg"]) == "vizsgal" and i in a["vizsgalt"])
		h.frissit()
	_szerep_frissit()
	_kez_frissit()
	_akcio_frissit()


func _en_lepek() -> bool:
	return jatek_fut and nezo >= 0 and _helyi_ember(nezo) and nezo in Szabaly.varunk(a) and a["nyertes"] == "" \
		and _fedo == null and not _gepi(nezo)


func _szerep_frissit() -> void:
	if nezo < 0:
		_szerep_kep.texture = Rajz.kep("lap/hat")
		_szerep_nev.text = Nyelv.t("titkos")
		_szerep_szoveg.text = Nyelv.t("titkos_magyaraz")
		return
	var j: Dictionary = a["jatekosok"][nezo]
	var sz := Rajz.szerep_kulcs(j)
	_szerep_kep.texture = Rajz.kep("szerep/" + sz)
	_szerep_nev.text = Nyelv.t("szerep_" + sz)
	var s := ""
	var szin := "2f5f9a" if sz == "o" else ("b3352a" if sz == "c" else "9a6a10")
	s += "[color=#%s][b]%s[/b][/color]\n" % [szin, Nyelv.t("te_" + sz)]
	s += "[i]%s[/i]\n" % Nyelv.t("cel_" + str(j["part"]))
	if j["part"] == "c":
		var tarsak: Array = []
		var caesar := ""
		for k in j["tud"]:
			if str(j["tud"][k]) == "caesar":
				caesar = _jnev(int(k))
			elif str(j["tud"][k]) == "c" and not int(k) in a["vizsgalt"]:
				tarsak.append(_jnev(int(k)))
		if caesar != "":
			s += Nyelv.t("caesar_az") % caesar + "\n"
		if not tarsak.is_empty():
			s += Nyelv.t("tarsak") % ", ".join(tarsak) + "\n"
		if j["caesar"] and j["tud"].is_empty():
			s += Nyelv.t("nem_ismered") + "\n"
	for k in j["tud"]:
		if int(k) in a["vizsgalt"] and j["part"] == "o":
			s += Nyelv.t("tudod") % [_jnev(int(k)), Nyelv.t("szerep_" + str(j["tud"][k]))] + "\n"
	if not j["joslat"].is_empty():
		s += Nyelv.t("joslat_lat") % ", ".join(j["joslat"].map(func(x): return _lap_nev(int(x)))) + "\n"
	_szerep_szoveg.text = s


func _kez_frissit() -> void:
	for c in _kez.get_children():
		c.queue_free()
	_kez_cim.text = ""
	if a["nyertes"] != "" or _anim:
		return
	var fazis := str(a["fazis"])
	var sajat := nezo >= 0 and _helyi_ember(nezo)
	var lapok: Array = []
	var valaszthato := false
	if fazis == "elnok_lap":
		_kez_cim.text = Nyelv.t("k_elnok_lap") % _jnev(int(a["elnok"]))
		if sajat and nezo == int(a["elnok"]):
			lapok = a["jatekosok"][nezo]["kez"]
			valaszthato = _en_lepek()
		else:
			lapok = [-1, -1, -1]
	elif fazis in ["konzul_lap", "veto"]:
		_kez_cim.text = Nyelv.t("k_konzul_lap") % _jnev(int(a["konzul"]))
		if sajat and nezo == int(a["konzul"]):
			lapok = a["jatekosok"][nezo]["kez"]
			valaszthato = _en_lepek() and fazis == "konzul_lap"
		else:
			lapok = [-1, -1]
	elif fazis == "bemond" or (fazis in ["kepesseg", "vizsgal_bemond", "jelol"] and int(a["torveny"]) >= 0 and not _bemondas.is_empty()):
		if not _bemondas.is_empty():
			_kez_cim.text = Nyelv.t("n_bemondas") % [_jnev(int(_bemondas["elnok"])), int(_bemondas["e"]),
				_jnev(int(_bemondas["konzul"])), int(_bemondas["k"])]
		else:
			_kez_cim.text = Nyelv.t("k_bemond")
	for k in lapok.size():
		var l := LapGomb.new()
		l.tipus = int(lapok[k])
		l.valaszthato = valaszthato
		l.valasztva.connect(_lap_kattint.bind(k))
		_kez.add_child(l)


func _akcio_frissit() -> void:
	for c in _akcio.get_children():
		c.queue_free()
	var fazis := str(a["fazis"])
	if a["nyertes"] != "":
		_cimke(_akcio, Nyelv.t("gyoz_" + str(a["nyertes"])), 22, true, true)
		return
	if not _en_lepek() or _anim:
		var var_ra := Szabaly.varunk(a)
		var nevek: Array = var_ra.map(func(x): return _jnev(x))
		var cim := ""
		match fazis:
			"jelol": cim = Nyelv.t("k_jelol") % _jnev(int(a["elnok"]))
			"szavaz": cim = Nyelv.t("k_szavaz") % [_jnev(int(a["elnok"])), _jnev(int(a["konzul"]))]
			"veto": cim = Nyelv.t("k_veto") % [_jnev(int(a["konzul"])), _jnev(int(a["elnok"]))]
			"bemond": cim = Nyelv.t("k_bemond")
			"kepesseg": cim = Nyelv.t("k_kepesseg") % [_jnev(int(a["elnok"])), Nyelv.t("h_" + str(a["kepesseg"]))]
			"vizsgal_bemond": cim = Nyelv.t("k_vizsgal_bemond") % _jnev(int(a["elnok"]))
		if cim != "":
			_cimke(_akcio, cim, 18, true, true)
		_cimke(_akcio, Nyelv.t("varunk_ra") % ", ".join(nevek) if not nevek.is_empty() else "…", 16)
		return
	var j: Dictionary = a["jatekosok"][nezo]
	match fazis:
		"jelol":
			_cimke(_akcio, Nyelv.t("a_jelol"), 18)
		"szavaz":
			_cimke(_akcio, Nyelv.t("a_szavaz") % [_jnev(int(a["elnok"])), _jnev(int(a["konzul"]))], 18)
			var h := HBoxContainer.new()
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_theme_constant_override("separation", 20)
			_akcio.add_child(h)
			var ig := _gomb(h, "  " + Nyelv.t("igen") + "  ", func(): _lepes_kuld({"t": "szavaz", "igen": true}))
			ig.add_theme_stylebox_override("normal", _stilus(Color("2f6b3a"), Color("9fd27a")))
			var ne := _gomb(h, "  " + Nyelv.t("nem") + "  ", func(): _lepes_kuld({"t": "szavaz", "igen": false}))
			ne.add_theme_stylebox_override("normal", _stilus(Color("8e2320"), Color("ff8a6a")))
		"elnok_lap":
			_cimke(_akcio, Nyelv.t("a_elnok_lap"), 18)
		"konzul_lap":
			_cimke(_akcio, Nyelv.t("a_konzul_lap"), 18)
			if Szabaly.veto_lehet(a):
				_gomb(_akcio, Nyelv.t("veto_gomb"), func(): _lepes_kuld({"t": "veto"}))
		"veto":
			_cimke(_akcio, Nyelv.t("a_veto") % _jnev(int(a["konzul"])), 18)
			var h := HBoxContainer.new()
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_theme_constant_override("separation", 16)
			_akcio.add_child(h)
			_gomb(h, Nyelv.t("veto_igen"), func(): _lepes_kuld({"t": "veto_valasz", "igen": true}))
			_gomb(h, Nyelv.t("veto_nem"), func(): _lepes_kuld({"t": "veto_valasz", "igen": false}))
		"bemond":
			var elnok := nezo == int(a["elnok"])
			_cimke(_akcio, Nyelv.t("a_bemond_e" if elnok else "a_bemond_k") + " " + Nyelv.t("bemond_hazug"), 17)
			var h := HBoxContainer.new()
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_theme_constant_override("separation", 8)
			_akcio.add_child(h)
			for db in (4 if elnok else 3):
				var b := _gomb(h, Nyelv.t("bemond_db") % db, func(): _lepes_kuld({"t": "bemond", "db": db}))
				if db == int(j["latott"]):
					b.add_theme_stylebox_override("normal", _stilus(Color("a8781e"), Color("f0d27a")))
		"kepesseg":
			var hat := str(a["kepesseg"])
			_cimke(_akcio, Nyelv.t("h_" + hat).to_upper(), 20, true, true)
			_cimke(_akcio, Nyelv.t("a_" + hat), 17)
			if hat == "joslat":
				_gomb(_akcio, Nyelv.t("joslat_gomb"), func(): _lepes_kuld({"t": "joslat"}))
		"vizsgal_bemond":
			var cel := int(a.get("vizsgal_cel", -1))
			var valodi := str(j["tud"].get(str(cel), "o"))
			_cimke(_akcio, Nyelv.t("a_vizsgal_bemond") % [_jnev(cel), Nyelv.t("szerep_" + valodi)], 18)
			var h := HBoxContainer.new()
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_theme_constant_override("separation", 16)
			_akcio.add_child(h)
			_gomb(h, Nyelv.t("mond_o"), func(): _lepes_kuld({"t": "vizsgal_bemond", "part": "o"}))
			_gomb(h, Nyelv.t("mond_c"), func(): _lepes_kuld({"t": "vizsgal_bemond", "part": "c"}))


func _hely_kattint(i: int) -> void:
	if not _en_lepek():
		return
	Hang.szol("kattint")
	match str(a["fazis"]):
		"jelol":
			_lepes_kuld({"t": "jelol", "cel": i})
		"kepesseg":
			var hat := str(a["kepesseg"])
			if hat in ["vizsgal", "interrex", "proskripcio"]:
				_lepes_kuld({"t": hat, "cel": i})


func _lap_kattint(k: int) -> void:
	if not _en_lepek():
		return
	match str(a["fazis"]):
		"elnok_lap":
			_lepes_kuld({"t": "eldob", "k": k})
		"konzul_lap":
			_lepes_kuld({"t": "elfogad", "k": k})


## egy saját (emberi) lépés: helyben/gazdaként azonnal, vendégként a gazdának küldve
func _lepes_kuld(lm: Dictionary) -> void:
	if nezo < 0:
		return
	if mod == "vendeg":
		_kuld_lepes(lm)
		_akcio_frissit_var()
		return
	var ki := nezo
	_lep(nezo, lm)
	# több ember egy gépen: ha nem ugyanő lép tovább, eltakarjuk a lapokat
	if mod == "helyi" and _emberek().size() > 1 and not ki in Szabaly.varunk(a):
		nezo = -1
	_frissit()


func _akcio_frissit_var() -> void:
	for c in _akcio.get_children():
		c.queue_free()
	_cimke(_akcio, "…", 20)


func _lep(i: int, lm: Dictionary) -> void:
	var h := Szabaly.lep(a, i, lm)
	if h != "":
		return
	match str(lm.get("t", "")):
		"eldob", "elfogad":
			Hang.szol("lap")
		"szavaz":
			Hang.szol("szavaz", randf_range(0.9, 1.1))
	if mod == "gazda":
		_allapot_kuld()
	_mentes()
	_ujra_frissit = true


# ── Események animálása ────────────────────────────────────

func _esemeny(e: Dictionary) -> void:
	var g := _gen
	var tempo := float(Adat.beall["tempo"])
	match str(e.get("t", "")):
		"jelol":
			Hang.szol("dob")
			_naplo_ir(Nyelv.t("n_jelol") % [_jnev(int(e["ki"])), _jnev(int(e["cel"]))])
			var h: Hely = _hely_nodek[int(e["cel"])]
			var tw := create_tween()
			tw.tween_property(h, "scale", Vector2(1.08, 1.08), 0.15)
			tw.tween_property(h, "scale", Vector2.ONE, 0.2)
			await _var(0.4 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"szavazas":
			var szav: Dictionary = e["szav"]
			var igen := 0
			_utolso_szav = {}
			for k in szav:
				_utolso_szav[k] = szav[k]
				var h: Hely = _hely_nodek[int(k)]
				h.szavazat = 1 if szav[k] else 0
				h.queue_redraw()
				if szav[k]:
					igen += 1
				Hang.szol("szavaz", 1.15 if szav[k] else 0.8)
				await _var(0.14 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
			var ok: bool = e["elfogadva"]
			_naplo_ir(Nyelv.t("n_elfogadva" if ok else "n_elutasitva") % [igen, szav.size() - igen], Color("9fd27a") if ok else Color("ff8a6a"))
			await _felirat(Nyelv.t("elfogadva" if ok else "elutasitva"), Color("9fd27a") if ok else Color("ff8a6a"), 1.2 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"nem_caesar":
			_naplo_ir(Nyelv.t("n_nem_caesar") % _jnev(int(e["ki"])), Color("9fc8f0"))
			await _felirat(_jnev(int(e["ki"])) + " – " + Nyelv.t("nem_caesar_cim"), Color("9fc8f0"), 1.3 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"zavargas":
			_lat["zav"] = int(e["db"])
			Hang.szol("kudarc")
			_naplo_ir(Nyelv.t("n_zavargas") % int(e["db"]), Color("ff9a6a"))
			if int(e["db"]) >= 3:
				_naplo_ir(Nyelv.t("n_kaosz"), Color("ff7a4a"))
				await _felirat(Nyelv.t("kaosz_cim"), Color("ff7a4a"), 1.4 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
			else:
				await _var(0.4 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
		"eldob":
			Hang.szol("lap")
			_naplo_ir(Nyelv.t("n_eldob") % _jnev(int(e["ki"])), Color("cdb88e"))
			await _var(0.3 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"veto_ker":
			Hang.szol("gong")
			_naplo_ir(Nyelv.t("n_veto_ker") % _jnev(int(e["ki"])), Rajz.ARANY)
			await _felirat(Nyelv.t("veto_cim"), Rajz.ARANY, 1.2 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"veto_valasz":
			_naplo_ir(Nyelv.t("n_veto_igen" if e["igen"] else "n_veto_nem") % _jnev(int(e["ki"])), Rajz.ARANY)
			await _var(0.5 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"torveny":
			await _torveny_anim(int(e["lap"]), tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
			_lat["sen"] = int(e["sen"])
			_lat["nep"] = int(e["nep"])
			_lat["zav"] = 0
			_naplo_ir(Nyelv.t("n_torveny") % [_lap_nev(int(e["lap"])), int(e["sen"]), int(e["nep"])],
				Rajz.O_SZIN if int(e["lap"]) == Szabaly.SEN else Rajz.C_SZIN)
			if int(e["lap"]) == Szabaly.NEP and int(e["nep"]) == Szabaly.CAESAR_VESZELY:
				_naplo_ir(Nyelv.t("hl_caesar"), Color("ff7a4a"))
			if int(e["lap"]) == Szabaly.NEP and int(e["nep"]) == Szabaly.VETO_NEP:
				_naplo_ir(Nyelv.t("hl_veto"), Rajz.ARANY)
		"kever":
			Hang.szol("fordit")
			_naplo_ir(Nyelv.t("n_kever") % int(e["db"]), Color("cdb88e"))
		"bemondas":
			_bemondas = e.duplicate()
			_naplo_ir(Nyelv.t("n_bemondas") % [_jnev(int(e["elnok"])), int(e["e"]), _jnev(int(e["konzul"])), int(e["k"])], Color("f6e7c4"))
			var eb := int(e["e"])
			var kb := int(e["k"])
			var ellent := kb != mini(eb, 2) or (int(e["lap"]) == Szabaly.NEP and kb >= 1) or (int(e["lap"]) == Szabaly.SEN and kb == 0)
			if ellent:
				_naplo_ir(Nyelv.t("n_ellentmondas"), Color("ff8a6a"))
				for p in [[int(e["elnok"]), int(e["konzul"])], [int(e["konzul"]), int(e["elnok"])]]:
					if _gep_beszelhet(p[0]) and randf() < 0.7:
						_cset_mutat(p[0], 1, p[1])
						if mod == "gazda":
							Halo.kuld({"t": "cset", "i": p[0], "k": 1, "cel": p[1]})
						await _var(0.5 / tempo)
						if g != _gen:
							return   # közben elhagyták az asztalt
			await _var(0.8 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"kepesseg":
			Hang.szol("kurt")
			_naplo_ir(Nyelv.t("n_kepesseg") % [_jnev(int(e["ki"])), Nyelv.t("h_" + str(e["h"]))], Rajz.ARANY)
			await _felirat(Nyelv.t("h_" + str(e["h"])), Rajz.ARANY, 1.3 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"vizsgal":
			Hang.szol("latomas")
			_naplo_ir(Nyelv.t("n_vizsgal") % [_jnev(int(e["ki"])), _jnev(int(e["cel"]))], Color("b9a7ff"))
			if int(e["ki"]) == nezo and _helyi_ember(nezo):
				var p := str(a["jatekosok"][nezo]["tud"].get(str(int(e["cel"])), ""))
				if p != "":
					await _felirat(_jnev(int(e["cel"])) + ": " + Nyelv.t("szerep_" + p), Rajz.O_SZIN if p == "o" else Rajz.C_SZIN, 2.0 / tempo)
					if g != _gen:
						return   # közben elhagyták az asztalt
		"vizsgal_bemond":
			var p := str(e["part"])
			_naplo_ir(Nyelv.t("n_vizsgal_bemond") % [_jnev(int(e["ki"])), _jnev(int(e["cel"])), Nyelv.t("szerep_" + p)],
				Rajz.O_SZIN if p == "o" else Rajz.C_SZIN)
			await _var(0.6 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"interrex":
			_naplo_ir(Nyelv.t("n_interrex") % [_jnev(int(e["ki"])), _jnev(int(e["cel"]))], Rajz.ARANY)
			await _var(0.6 / tempo)
			if g != _gen:
				return   # közben elhagyták az asztalt
		"joslat":
			Hang.szol("latomas")
			_naplo_ir(Nyelv.t("n_joslat") % _jnev(int(e["ki"])), Color("b9a7ff"))
			if int(e["ki"]) == nezo and _helyi_ember(nezo):
				var js: Array = a["jatekosok"][nezo]["joslat"]
				await _felirat(Nyelv.t("joslat_lat") % "\n" + ", ".join(js.map(func(x): return _lap_nev(int(x)))), Color("d8ccff"), 3.0 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
		"proskripcio":
			Hang.szol("gong")
			var cel := int(e["cel"])
			_naplo_ir(Nyelv.t("n_proskripcio") % [_jnev(int(e["ki"])), _jnev(cel)], Color("ff8a6a"))
			_razkodas(_hely_nodek[cel])
			if e.get("caesar", false):
				await _felirat(Nyelv.t("idus_cim"), Rajz.O_SZIN, 2.2 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
			else:
				await _felirat(Nyelv.t("proskr_cim") % _jnev(cel), Color("ff8a6a"), 1.8 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
		"kor":
			_utolso_szav = {}
			_bemondas = {}
			_naplo_ir(Nyelv.t("n_kor") % [int(e["kor"]), _jnev(int(e["elnok"]))], Color("cdb88e"))
		"vege":
			if str(e.get("ok", "")) == "rubicon":
				Hang.szol("gong")
				await _felirat(Nyelv.t("rubicon_cim"), Rajz.C_SZIN, 2.4 / tempo)
				if g != _gen:
					return   # közben elhagyták az asztalt
	if _tabla:
		_frissit()


## az elfogadott törvény: a lap felfordul a középen, aztán a helyére repül a sávon
func _torveny_anim(lap: int, tempo: float) -> void:
	var g := _gen
	Hang.szol("fordit")
	var l := LapGomb.new()
	l.tipus = -1
	_kepernyo.add_child(l)   # az asztallal együtt szűnik meg, ha közben kilépnek
	l.global_position = Vector2(640 - 50, 300)
	l.scale = Vector2(0.7, 0.7)
	var tw := create_tween()
	tw.tween_property(l, "scale", Vector2(1.25, 1.25), 0.25 / tempo)
	await tw.finished
	if g != _gen:
		return   # közben elhagyták az asztalt
	await l.fordit(lap, 0.35 / tempo)
	if g != _gen:
		return   # közben elhagyták az asztalt
	Hang.szol("siker" if lap == Szabaly.SEN else "kudarc")
	await _var(0.7 / tempo)
	if g != _gen:
		return   # közben elhagyták az asztalt
	var db := int(_lat["sen"]) if lap == Szabaly.SEN else int(_lat["nep"])
	var cel := _tabla.mezo_hely(lap, db)
	var arany := Tabla.LAP.x / LapGomb.MERET.x
	tw = create_tween().set_parallel()
	tw.tween_property(l, "global_position", cel - LapGomb.MERET * (1.0 - arany) / 2.0, 0.45 / tempo).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2(arany, arany), 0.45 / tempo)
	await tw.finished
	if g != _gen:
		return   # közben elhagyták az asztalt
	l.queue_free()


func _var(mp: float) -> void:
	await get_tree().create_timer(maxf(mp, 0.01)).timeout


func _felirat(s: String, szin: Color, ido: float) -> void:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Rajz.cim_betu)
	l.add_theme_font_size_override("font_size", 42)
	l.add_theme_color_override("font_color", szin)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.size = Vector2(1280, 200)
	l.position = Vector2(0, 250)
	l.pivot_offset = l.size / 2
	l.scale = Vector2(0.6, 0.6)
	l.modulate.a = 0.0
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	var tw := create_tween()
	tw.set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.25)
	tw.chain().tween_interval(maxf(ido - 0.6, 0.2))
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	await tw.finished
	l.queue_free()


func _razkodas(c: Control) -> void:
	var p := c.position
	var tw := create_tween()
	for k in 5:
		tw.tween_property(c, "position", p + Vector2(randf_range(-6, 6), randf_range(-3, 3)), 0.04)
	tw.tween_property(c, "position", p, 0.05)


# ── Üzenetek (gyors mondatok) ─────────────────────────────

func _cset_kuld(k: int) -> void:
	var ki := nezo
	if ki < 0 and mod != "helyi":
		ki = en
	if ki < 0 and not _emberek().is_empty():
		ki = _emberek()[0]
	if ki < 0:
		return
	var cel := _cset_kinek.selected - 1
	if mod == "vendeg":
		_kuld_lepes({"t": "cset", "k": k, "cel": cel})   # a gazda hitelesíti és továbbküldi
		return
	_cset_mutat(ki, k, cel)
	if mod == "gazda":
		Halo.kuld({"t": "cset", "i": ki, "k": k, "cel": cel})


func _cset_mutat(i: int, k: int, cel: int) -> void:
	if i < 0 or not jatek_fut or i >= a["jatekosok"].size():
		return
	var s := Nyelv.t("cs%d" % k)
	if cel >= 0:
		s = _jnev(cel) + ", " + s.left(1).to_lower() + s.substr(1)
	_naplo_ir("[b]%s:[/b] „%s”" % [_jnev(i), s], Color("f6e7c4"))
	Hang.szol("kattint", 1.3)
	if i < _hely_nodek.size():
		var b := Label.new()
		b.text = s
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", Color("2a1d12"))
		b.add_theme_stylebox_override("normal", _stilus(Color("f1e2bd"), Color("8a6a2a"), 10))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 140
		var h: Hely = _hely_nodek[i]
		b.position = h.global_position + Vector2(-10, 120)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		var tw := create_tween()
		tw.tween_property(b, "position:y", b.position.y + 14, 2.4)
		tw.parallel().tween_property(b, "modulate:a", 0.0, 0.6).set_delay(1.8)
		tw.tween_callback(b.queue_free)


## gépi játékos (és csak a döntő gépen: helyben vagy a gazdánál)
func _gep_beszelhet(i: int) -> bool:
	return mod != "vendeg" and i >= 0 and i < helyek.size() and helyek[i]["tipus"] == "gep"


## a gépi játékosok néha megszólalnak (csak hangulat)
func _gep_beszel(i: int, lm: Dictionary) -> void:
	if randf() > 0.35:
		return
	var k := -1
	var cel := -1
	match str(lm.get("t", "")):
		"szavaz":
			if not lm["igen"]:
				k = 5
		"jelol":
			if int(a["nep"]) >= Szabaly.CAESAR_VESZELY and randf() < 0.5:
				k = 2
				cel = int(lm["cel"])
		"vizsgal_bemond":
			k = 0 if str(lm["part"]) == "c" else 2
			cel = int(a.get("vizsgal_cel", -1))
		"bemond":
			if int(lm["db"]) == 0:
				k = 3
	if k >= 0:
		_cset_mutat(i, k, cel)
		if mod == "gazda":
			Halo.kuld({"t": "cset", "i": i, "k": k, "cel": cel})


# ── Fő ciklus ──────────────────────────────────────────────

func _process(delta: float) -> void:
	if mod == "vendeg" and Halo.aktiv:
		_gazda_csend += delta
		if _gazda_csend > 30.0:
			_fomenu(Nyelv.t("h_gazda"))
			return
		# jelenlét: hitelesen (a saját kulcsommal), hogy a gazda ne higgye, hogy kiestem
		_el_t += delta
		if _el_t > 6.0:
			_el_t = 0.0
			_kuld_lepes({"t": "el"})
	if mod == "gazda" and Halo.aktiv:
		_el_t += delta
		if _el_t > 4.0:
			_el_t = 0.0
			Halo.kuld({"t": "el"})
			for h in helyek:
				if h["tipus"] in ["tavoli", "kiesett"]:
					var az := str(h["azon"])
					_latott_gazda[az] = float(_latott_gazda.get(az, 0.0)) + 4.0
					if h["tipus"] == "tavoli" and jatek_fut and float(_latott_gazda[az]) > 30.0:
						h["tipus"] = "kiesett"
						_naplo_ir(Nyelv.t("n_kiesett") % h["nev"], Color("ff8a6a"))
	if not jatek_fut or _tabla == null:
		return
	if a["nyertes"] == "":
		a["ido"] = float(a["ido"]) + delta
	if _anim:
		return
	if _latott < a["naplo"].size():
		_anim = true
		_frissit()
		var e: Dictionary = a["naplo"][_latott]
		_latott += 1
		var g := _gen
		await _esemeny(e)
		if g != _gen:
			return   # közben elhagyták az asztalt (vagy új játék kezdődött): a régi csomópontok már nincsenek
		_anim = false
		_frissit()
		return
	if _ujra_frissit:
		_ujra_frissit = false
		_frissit()
	if a["nyertes"] != "":
		if not _vege_mutatva:
			_vege_mutatva = true
			_vege_kepernyo()
		return
	if mod == "vendeg":
		_auto_lepes(delta)
		return
	# gépi játékosok (egyenként, emberi tempóban)
	var var_ra := Szabaly.varunk(a)
	for i in var_ra:
		if _gepi(i):
			_gep_ido += delta
			var kell := (0.3 if str(a["fazis"]) in ["szavaz", "bemond"] else 0.9) / float(Adat.beall["tempo"])
			if _gep_ido >= kell:
				_gep_ido = 0.0
				var lm := Szabaly.gep_lepes(a, i)
				_lep(i, lm)
				if helyek[i]["tipus"] == "gep":
					_gep_beszel(i, lm)
			return
	_gep_ido = 0.0
	# több ember egy gépen: a következő embernek át kell adni a gépet
	if mod == "helyi" and _emberek().size() > 1 and _fedo == null:
		for i in var_ra:
			if _helyi_ember(i):
				if nezo != i:
					_atadas(i)
				return


func _auto_lepes(delta: float) -> void:
	if not _auto or en < 0 or not en in Szabaly.varunk(a):
		return
	_gep_ido += delta
	if _gep_ido < 0.3 or _kuldott_lepes == int(a["lepes"]):
		return
	_gep_ido = 0.0
	_kuldott_lepes = int(a["lepes"])
	_kuld_lepes(Szabaly.gep_lepes(a, en))


## eltakarja a képernyőt, amíg a következő játékos át nem veszi a gépet
func _atadas(i: int) -> void:
	nezo = -1
	_frissit()
	_fedo = ColorRect.new()
	(_fedo as ColorRect).color = Color("4a3a2a")
	_fedo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_fedo)
	var v := _panel(_fedo, 520)
	_cimke(v, Nyelv.t("atadas") % _jnev(i), 30, true, true)
	_cimke(v, Nyelv.t("atadas_magyaraz"), 17)
	_fedo_gomb = _gomb(v, Nyelv.t("en_vagyok") % _jnev(i), func():
		_fedo.queue_free()
		_fedo = null
		nezo = i
		Hang.szol("csengo")
		_frissit())


func _szerep_bemutato() -> void:
	# egyetlen helyi ember: megmutatjuk a szerepét (több embernél az átadáskor látja)
	if nezo < 0:
		return
	var sz := Rajz.szerep_kulcs(a["jatekosok"][nezo])
	Hang.szol("kurt")
	_felirat(Nyelv.t("te_" + sz), Rajz.O_SZIN if sz == "o" else (Rajz.C_SZIN if sz == "c" else Rajz.ARANY), 2.8)


func _vege_kepernyo() -> void:
	var gyoz := str(a["nyertes"])
	Hang.szol("gyozelem" if gyoz == "o" else "vereseg")
	if mod != "vendeg":
		Adat.torol_mentes()
	if mod == "helyi":
		var e := _emberek()
		if not e.is_empty():
			Adat.meccs_vege(a, e[0])
	else:
		Adat.meccs_vege(a, en)
	var gen := _gen
	await _var(1.5)
	if gen != _gen:
		return   # közben elhagyták az asztalt
	var f := ColorRect.new()
	f.color = Color(0.15, 0.08, 0.05, 0.45)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	var v := _panel(f, 680)
	_cimke(v, Nyelv.t("gyoz_" + gyoz), 36, true, true).add_theme_color_override("font_color", Rajz.O_SOT if gyoz == "o" else Rajz.C_SOT)
	_cimke(v, Nyelv.t("ok_" + str(a["ok"])), 19)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 24)
	v.add_child(g)
	for i in a["jatekosok"].size():
		var j: Dictionary = a["jatekosok"][i]
		var sz := Rajz.szerep_kulcs(j)
		_cimke(g, str(j["nev"]), 17, false)
		var l := _cimke(g, Nyelv.t("szerep_" + sz), 17, false)
		l.add_theme_color_override("font_color", Rajz.O_SOT if sz == "o" else (Rajz.C_SOT if sz == "c" else Rajz.C_ARANY))
	_igazsag(v)
	_cimke(v, Nyelv.t("jatekido") % _ido_szoveg(float(a["ido"])), 16)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	if mod != "vendeg":
		_gomb(h, Nyelv.t("ujra"), func():
			f.queue_free()
			_indit_uj())
	_gomb(h, Nyelv.t("fomenu"), _fomenu)


## „Mi történt valójában?” – ülésenként a titkos lapok és a bemondások igazsága (a játék végén)
func _igazsag(v: VBoxContainer) -> void:
	var tort: Array = a.get("tortenet", [])
	_cimke(v, Nyelv.t("igazsag"), 21, true, true).add_theme_color_override("font_color", Rajz.CIM)
	var g := ScrollContainer.new()
	g.custom_minimum_size = Vector2(640, 190)
	g.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(g)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.custom_minimum_size.x = 620
	r.add_theme_font_size_override("normal_font_size", _sm(15))
	r.add_theme_font_size_override("bold_font_size", _sm(15))
	r.add_theme_color_override("default_color", Rajz.TINTA)
	g.add_child(r)
	var lapok := func(t: Array) -> String:
		return " ".join(t.map(func(x): return "[b][color=#%s]%s[/color][/b]" % [
			(Rajz.O_SOT if int(x) == Szabaly.SEN else Rajz.C_SOT).to_html(false), Nyelv.t("t_s" if int(x) == Szabaly.SEN else "t_n")]))
	var hazug := func(ki: String) -> String:
		return " [color=#%s](%s)[/color]" % [Rajz.C_SOT.to_html(false), Nyelv.t("t_hazudott") + (" – " + ki if ki != "" else "")]
	var sorok: Array = []
	for e in tort:
		match str(e.get("t", "")):
			"ules":
				sorok.append("[b]" + Nyelv.t("t_ules") % [int(e["kor"]), _jnev(int(e["elnok"])), _jnev(int(e["konzul"]))] + "[/b]")
				var huzott: Array = e["huzott"]
				var kapott: Array = e["kapott"]
				var s := "    " + Nyelv.t("t_huzott") % lapok.call(huzott)
				if int(e["dobott"]) >= 0:
					s += "  ·  " + Nyelv.t("t_dobott") % lapok.call([e["dobott"]])
					s += "  ·  " + Nyelv.t("t_kapott") % lapok.call(kapott)
				if bool(e.get("veto", false)):
					s += "  ·  " + Nyelv.t("t_veto")
				elif int(e["torveny"]) >= 0:
					s += "  ·  " + Nyelv.t("t_elfogadta") % lapok.call([e["torveny"]])
				sorok.append(s)
				if int(e["eb"]) >= 0:
					var eb := int(e["eb"])
					var kb := int(e["kb"])
					sorok.append("    " + Nyelv.t("t_bemond") % [eb, kb]
						+ (hazug.call(_jnev(int(e["elnok"]))) if eb != huzott.count(Szabaly.SEN) else "")
						+ (hazug.call(_jnev(int(e["konzul"]))) if kb != kapott.count(Szabaly.SEN) else ""))
			"kaosz":
				sorok.append("[b]" + Nyelv.t("t_kaosz") % [int(e["kor"]), lapok.call([e["torveny"]])] + "[/b]")
			"vizsgal":
				var valos := str(e["valos"])
				var mondta := str(e["mondta"])
				sorok.append("    " + Nyelv.t("t_vizsgal") % [_jnev(int(e["ki"])), _jnev(int(e["cel"])),
					Nyelv.t("szerep_" + valos).to_lower(), Nyelv.t("szerep_" + mondta).to_lower()] + (hazug.call("") if valos != mondta else ""))
			"joslat":
				sorok.append("    " + Nyelv.t("t_joslat") % [_jnev(int(e["ki"])), lapok.call(e["lapok"])])
	if sorok.is_empty():
		sorok.append(Nyelv.t("t_ures"))
	else:
		sorok.append("[i]" + Nyelv.t("t_jelmagyarazat") + "[/i]")
	r.text = "
".join(sorok)


func _szunet_menu() -> void:
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0.7)
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(f)
	_szunet = f
	var v := _panel(f, 420)
	_cimke(v, Nyelv.t("szunet"), 30, true, true)
	_gomb(v, Nyelv.t("folytat"), func(): f.queue_free())
	_gomb(v, Nyelv.t("szabaly"), func():
		var r := ColorRect.new()
		r.color = Color(0, 0, 0, 0.85)
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		f.add_child(r)
		var v2 := _panel(r, 900)
		v2.add_child(_szabaly_doboz(560))
		_gomb(v2, Nyelv.t("vissza"), func(): r.queue_free()))
	var z := _csuszka(float(Adat.beall["zene"]))
	_sor(v, Nyelv.t("zene"), z)
	z.value_changed.connect(func(x): Adat.beall["zene"] = x; Hang.hangero(); Adat.ment_beall())
	var hs := _csuszka(float(Adat.beall["hang"]))
	_sor(v, Nyelv.t("hangok"), hs)
	hs.value_changed.connect(func(x): Adat.beall["hang"] = x; Adat.ment_beall())
	_gomb(v, Nyelv.t("ment_kilep") if mod != "vendeg" else Nyelv.t("kilep_jatek"), func():
		_mentes()
		f.queue_free()
		_fomenu())


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and e is InputEventKey and (e as InputEventKey).keycode == KEY_ESCAPE:
		if jatek_fut or _vissza_fv.is_valid():
			_vissza()   # Esc: mint a „vissza”, de a főmenüből nem lép ki


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_vissza()


## az Android „vissza” gombja: játék közben a szünet menü (vagy annak bezárása), a játék végén
## a főmenü, a menükben egy képernyővel vissza, a főmenüben kilépés
func _vissza() -> void:
	if jatek_fut:
		if is_instance_valid(_szunet) and not _szunet.is_queued_for_deletion():
			_szunet.queue_free()
			_szunet = null
		elif a.get("nyertes", "") != "" and _vege_mutatva:
			_fomenu()
		else:
			_szunet_menu()
	elif _vissza_fv.is_valid():
		_vissza_fv.call()
	else:
		get_tree().quit()


# ── Fejlesztői segédek ─────────────────────────────────────

## --kep=fajl.png [--asztal] [--lepes=N] [--n=fő] [--szabaly|--uj] [--szoveg=1.5]: képernyőkép
func _kepernyokep(fajl: String, args: PackedStringArray) -> void:
	Adat.mappa = "user://proba_"
	for p in args:
		if p.begins_with("--szoveg="):
			Adat.beall["szoveg"] = float(p.trim_prefix("--szoveg="))
			theme = _tema()
	if "--asztal" in args:
		var lepes := 40
		var db := 7
		for p in args:
			if p.begins_with("--lepes="):
				lepes = int(p.trim_prefix("--lepes="))
			if p.begins_with("--n="):
				db = int(p.trim_prefix("--n="))
		mod = "helyi"
		helyek = [{"tipus": "ember", "nev": "Marcus", "azon": ""}]
		for n in db - 1:
			helyek.append({"tipus": "gep", "nev": GEP_NEVEK[n + 1], "azon": ""})
		seed(7)
		_indit_uj()
		var x := 0
		while x < lepes and a["nyertes"] == "":
			var v := Szabaly.varunk(a)
			if v.is_empty():
				break
			Szabaly.lep(a, v[0], Szabaly.gep_lepes(a, v[0]))
			x += 1
		_latott = a["naplo"].size()
		_lat = {"sen": int(a["sen"]), "nep": int(a["nep"]), "zav": int(a["zavargas"])}
		_frissit()
	elif "--szabaly" in args:
		_szabaly_menu()
	elif "--uj" in args:
		_uj_jatek_menu()
	else:
		_fomenu()
	await get_tree().create_timer(3.5).timeout
	get_viewport().get_texture().get_image().save_png(fajl)
	get_tree().quit()


## --proba-helyi: két ember egy gépen + négy gép; az emberek lépéseit a felület útján teszi meg a próba
func _helyi_proba() -> void:
	Adat.mappa = "user://proba_h_"
	Adat.beall["tempo"] = 4.0
	mod = "helyi"
	helyek = [{"tipus": "ember", "nev": "Anna", "azon": ""}, {"tipus": "ember", "nev": "Bence", "azon": ""}]
	for n in 4:
		helyek.append({"tipus": "gep", "nev": GEP_NEVEK[n + 2], "azon": ""})
	_indit_uj()
	var fedok := 0
	var t := 0.0
	var fazisok := {}
	while t < 400.0 and not _vege_mutatva:
		await get_tree().create_timer(0.12).timeout
		t += 0.12
		if _fedo != null and _fedo_gomb != null:
			fedok += 1
			_fedo_gomb.pressed.emit()
			continue
		if not _en_lepek() or _anim:
			continue
		var lm := Szabaly.gep_lepes(a, nezo)
		var fazis := str(a["fazis"])
		if not fazisok.has(fazis):
			fazisok[fazis] = true
			get_viewport().get_texture().get_image().save_png("user://proba_%s.png" % fazis)
		match str(lm.get("t", "")):
			"jelol", "vizsgal", "interrex", "proskripcio":
				_hely_kattint(int(lm["cel"]))
			"eldob", "elfogad":
				_lap_kattint(int(lm["k"]))
			_:
				_lepes_kuld(lm)
	await get_tree().create_timer(2.5).timeout
	get_viewport().get_texture().get_image().save_png("user://proba_vege.png")
	print("[proba-helyi] vege: ", a.get("nyertes", "?"), " ok=", a.get("ok", ""), " lepes=", a.get("lepes", -1),
		" atadasok=", fedok, " ido=", int(t), " fazisok=", fazisok.keys())
	get_tree().quit()


## --proba-gazda=x / --proba-vendeg=x (--jelzo=ws://127.0.0.1:27031/): két példány önjáró online meccse.
## A szobakód a gazda kulcsából jön: a gazda kiírja a user://proba_kod.txt fájlba, a vendég onnan olvassa.
func _halo_proba(_kod: String, gazda: bool) -> void:
	Adat.mappa = "user://proba_%s_" % ("g" if gazda else "v")
	Halo.eszkoz_titok = ("proba_" + ("g" if gazda else "v")).sha256_buffer()
	Adat.beall["nev"] = "Gazda" if gazda else "Vendeg"
	Adat.beall["tempo"] = 3.0
	_auto = true
	var kod_fajl := "user://proba_kod.txt"
	if gazda:
		await _szoba_nyit()
		var f := FileAccess.open(kod_fajl, FileAccess.WRITE)
		f.store_string(Halo.kod)
		f.close()
		while helyek.size() < 2 or not bool(helyek[1].get("kulcs", false)):
			await get_tree().create_timer(0.5).timeout
		for n in 4:
			helyek.append({"tipus": "gep", "nev": GEP_NEVEK[n + 2], "azon": "", "kulcs": true})
		_indit_uj()
	else:
		var kezd := Time.get_unix_time_from_system()
		while (not FileAccess.file_exists(kod_fajl) or FileAccess.get_modified_time(kod_fajl) < int(kezd) - 1
				or FileAccess.get_file_as_string(kod_fajl).strip_edges().length() != 6):
			await get_tree().create_timer(0.5).timeout
		_csatlakozas(FileAccess.get_file_as_string(kod_fajl).strip_edges())
	var t := 0.0
	while t < 300.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		if jatek_fut and a.get("nyertes", "") != "" and not _anim and _latott >= a["naplo"].size():
			break
	print("[proba] ", "gazda" if gazda else "vendeg", " vege: ", a.get("nyertes", "?"), " lepes=", a.get("lepes", -1),
		" sen=", a.get("sen", -1), " nep=", a.get("nep", -1), " en=", en)
	get_tree().quit()
