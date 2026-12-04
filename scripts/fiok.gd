extends Node
## A Parthenon-fiók, amivel az online szobákba be lehet lépni (a szobák szabálya csak belépett fiókot enged be).
## - Letöltött változat: a ParthLauncher a játék adatmappájába írja a `fiok.json`-t
##   ({url, anon, access_token, refresh_token, fioknev, ...}); kijelentkezéskor törli.
## - Böngésző: a honlap (fiok.html) supabase-js munkamenete a localStorage-ban, ugyanazon a webhelyen.
## A token kb. egy óráig él: lejárat előtt megújítjuk, és az újat visszaírjuk ugyanoda,
## hogy a launcher és a honlap is a friss kulcsot lássa (a kiszolgáló minden megújításkor újat ad).

const FIOK: = "user://fiok.json"
const WEB_KULCS: = "sb-gxvepswtairfqvosdcpb-auth-token"
const URL: = "https://gxvepswtairfqvosdcpb.supabase.co"

var token: = ""
var nev: = ""
var _refresh: = ""
var _lejar: = 0
var _ujit_fut: = false
var _t: = 0.0


func _ready() -> void:
	beolvas()


func belepve() -> bool:
	return token != ""


## A munkamenet újraolvasása (a launcher vagy a honlap közben megújíthatta, ki is léptethetett).
func beolvas() -> void:
	var d: = _nyers()
	token = str(d.get("access_token", ""))
	_refresh = str(d.get("refresh_token", ""))
	_lejar = _jwt_lejar(token)
	nev = str(d.get("fioknev", ""))
	var u: Variant = d.get("user")
	if nev == "" and u is Dictionary and u.get("user_metadata") is Dictionary:
		nev = str(u["user_metadata"].get("username", ""))


func _nyers() -> Dictionary:
	var s: = ""
	if OS.has_feature("web"):
		s = str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % WEB_KULCS, true))
	elif FileAccess.file_exists(FIOK):
		s = FileAccess.get_file_as_string(FIOK)
	var d: Variant = JSON.parse_string(s) if s != "" else null
	return d if d is Dictionary else { }


static func _jwt_lejar(t: String) -> int:
	var r: = t.split(".")
	if r.size() < 2:
		return 0
	var p: = r[1].replace("-", "+").replace("_", "/")
	while p.length() % 4 != 0:
		p += "="
	var j: Variant = JSON.parse_string(Marshalls.base64_to_utf8(p))
	return int(j.get("exp", 0)) if j is Dictionary else 0


func _process(delta: float) -> void:
	_t += delta
	if _t < 5.0:
		return
	_t = 0.0
	beolvas()
	if token != "" and not _ujit_fut and _lejar - int(Time.get_unix_time_from_system()) < 300:
		_ujit()


func _ujit() -> void:
	if _refresh == "":
		return
	_ujit_fut = true
	var r: = HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	r.request_completed.connect(func(_e: int, kod: int, _h: PackedStringArray, test: PackedByteArray) -> void:
		r.queue_free()
		_ujit_fut = false
		var j: Variant = JSON.parse_string(test.get_string_from_utf8()) if kod == 200 else null
		if j is Dictionary and str(j.get("access_token", "")) != "":
			_ment(j))
	var fejek: = PackedStringArray(["apikey: " + Halo.ANON_KULCS, "Content-Type: application/json"])
	if r.request(URL + "/auth/v1/token?grant_type=refresh_token", fejek, HTTPClient.METHOD_POST,
			JSON.stringify({ "refresh_token": _refresh })) != OK:
		r.queue_free()
		_ujit_fut = false


func _ment(j: Dictionary) -> void:
	var d: = _nyers()
	d["access_token"] = str(j["access_token"])
	if str(j.get("refresh_token", "")) != "":
		d["refresh_token"] = str(j["refresh_token"])
	if OS.has_feature("web"):
		# a supabase-js munkamenet formája: a lejárat másodpercben is benne van
		d["expires_in"] = int(j.get("expires_in", 3600))
		d["expires_at"] = int(Time.get_unix_time_from_system()) + int(d["expires_in"])
		d["token_type"] = str(j.get("token_type", "bearer"))
		if j.get("user") is Dictionary:
			d["user"] = j["user"]
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s', %s)}catch(e){}})()"
			% [WEB_KULCS, JSON.stringify(JSON.stringify(d))], true)
	else:
		d["mentve"] = int(Time.get_unix_time_from_system())
		var f: = FileAccess.open(FIOK, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(d))
			f.close()
	beolvas()


## Belépés a játékon belül (telefonos / launcher nélküli változat): fióknévvel a login-nev
## szerverfüggvényen át, e-mail-címmel közvetlenül a Supabase-szel. kesz(hiba): "" ha sikerült.
func belep(nev_vagy_email: String, jelszo: String, kesz: Callable) -> void:
	var r: = HTTPRequest.new()
	r.timeout = 20.0
	add_child(r)
	var email: = nev_vagy_email.contains("@")
	r.request_completed.connect(func(_e: int, kod: int, _h: PackedStringArray, test: PackedByteArray) -> void:
		r.queue_free()
		var j: Variant = JSON.parse_string(test.get_string_from_utf8())
		if kod == 200 and j is Dictionary and str(j.get("access_token", "")) != "":
			var d: = { "url": URL, "anon": Halo.ANON_KULCS, "access_token": str(j["access_token"]),
				"refresh_token": str(j.get("refresh_token", "")),
				"fioknev": "" if email else nev_vagy_email }
			if j.get("user") is Dictionary and j["user"].get("user_metadata") is Dictionary:
				var un: = str(j["user"]["user_metadata"].get("username", ""))
				if un != "":
					d["fioknev"] = un
			d["mentve"] = int(Time.get_unix_time_from_system())
			var f: = FileAccess.open(FIOK, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(d))
				f.close()
			beolvas()
			kesz.call("")
			return
		var hiba: = ""
		if j is Dictionary:
			hiba = str(j.get("error", "")) + " " + str(j.get("error_description", "")) + " " + str(j.get("msg", ""))
		kesz.call("rossz" if kod in [400, 401] or hiba.contains("rossz_belepes") or hiba.contains("invalid") else "halo"))
	var fejek: = PackedStringArray(["apikey: " + Halo.ANON_KULCS, "Content-Type: application/json"])
	var ok: int
	if email:
		ok = r.request(URL + "/auth/v1/token?grant_type=password", fejek, HTTPClient.METHOD_POST,
			JSON.stringify({ "email": nev_vagy_email, "password": jelszo }))
	else:
		fejek.append("Authorization: Bearer " + Halo.ANON_KULCS)
		ok = r.request(URL + "/functions/v1/login-nev", fejek, HTTPClient.METHOD_POST,
			JSON.stringify({ "nev": nev_vagy_email, "password": jelszo }))
	if ok != OK:
		r.queue_free()
		kesz.call("halo")
