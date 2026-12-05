extends Node
## Online szoba szobakóddal: Supabase Realtime „broadcast” (Phoenix-üzenetek WebSocketen).
## A gazda dönt mindenről; a többiek a lépéseiket küldik, és a gazdától kapják az állapotot.
##
## Biztonság (a csatornán mindenki minden üzenetet lát, és bárki bármit küldhet):
## - A gazda RSA-kulcsot készít; a szobakód a nyilvános kulcs lenyomata, így a vendég ellenőrizni
##   tudja, hogy valóban a gazda kulcsát kapta. A gazda minden üzenetét aláírja (sorszámmal, hogy
##   régi üzenetet ne lehessen újra lejátszani); a vendég csak az aláírt gazdaüzenetet fogadja el.
## - A vendég azonosítója („azon”) egy csak nála lévő szobatitok lenyomata. A saját AES-kulcsát a
##   szobatitokkal együtt, a gazda nyilvános kulcsával lezárva küldi: a gazda csak akkor fogadja el
##   (és cseréli le a régit), ha a titok lenyomata egyezik az azonosítóval. Így más nem jegyezheti be
##   a saját kulcsát valaki más helyére, de a visszatérő játékos (akár újraindítás után is) igen.
## - Az AES-üzenetek (titkok, lépések) CBC-vel titkosítva, HMAC-SHA256-tal hitelesítve mennek
##   (encrypt-then-MAC, külön származtatott kulccsal); a vendég lépései sorszámot is visznek.

signal uzenet(adat: Dictionary)
signal allapot_valtozott(allapot: String)

const PROTOKOLL := 2
const ALAP_URL := "wss://gxvepswtairfqvosdcpb.supabase.co/realtime/v1/websocket"
const ANON_KULCS := "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imd4dmVwc3d0YWlyZnF2b3NkY3BiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODk4MzQyMzYsImV4cCI6MjEwNTQxMDIzNn0.9A86POfj49aRynE3rerz4nMbfds7xny6GLuRePpgSSI"
## A csatorna neve „tv-rb-KÓD”: a Parthenon-játékok meglévő „tv-” szobaszabálya alá esik.
const ELOTAG := "tv-rb-"
const BETUK := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
const TITOK_FAJL := "user://halo_titok.bin"

var url := ALAP_URL
var kod := ""
var aktiv := false
var bent := false
var _ws: WebSocketPeer = null
var _ref := 0
var _sziv := 0.0
var _be_kuldve := false
var _varakozik := 0.0
var _kuldott_token := ""

var _crypto := Crypto.new()
var gazda := false                 # én vagyok-e a szoba gazdája
var rsa: CryptoKey = null          # gazda: a teljes kulcs
var rsa_nyilvanos := ""            # gazda: PEM
var azon := ""                     # az én nyilvános azonosítóm ebben a szobában (a szobatitok lenyomata)
var eszkoz_titok := PackedByteArray()  # a gép saját titka; ebből és a szobakódból jön a szobatitok
var _szoba_titok := PackedByteArray()
var gazda_pem := ""                # vendég: a gazda ellenőrzött nyilvános kulcsa
var _gazda_kulcs: CryptoKey = null
var _gazda_sorsz := 0              # vendég: a gazda legutóbb elfogadott üzenetének sorszáma
var _sorsz := 0                    # a kimenő üzeneteim sorszáma
var sajat_aes := PackedByteArray() # vendég: a saját kulcsom
var vendeg_aes := {}               # gazda: azon -> kulcs
var _vendeg_sorsz := {}            # gazda: azon -> a legutóbb elfogadott lépés sorszáma
var _vendeg_ido := {}              # gazda: azon -> a legutóbb elfogadott kulcsküldés ideje


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jelzo="):
			url = a.trim_prefix("--jelzo=")


## a szobakód a gazda nyilvános kulcsának lenyomata (6 jel, 30 bit)
static func kod_kulcsbol(pem: String) -> String:
	var h := pem.sha256_buffer()
	var s := ""
	for i in 6:
		s += BETUK[h[i] & 31]
	return s


static func _sha256(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(b)
	return h.finish()


## az azonosító a szobatitok lenyomata: nyilvános, de belőle a titok nem fejthető vissza
static func azon_titokbol(titok: PackedByteArray) -> String:
	return _sha256(titok).hex_encode().left(32)


func _eszkoz() -> PackedByteArray:
	if eszkoz_titok.size() == 32:
		return eszkoz_titok
	if FileAccess.file_exists(TITOK_FAJL):
		eszkoz_titok = FileAccess.get_file_as_bytes(TITOK_FAJL)
	if eszkoz_titok.size() != 32:
		eszkoz_titok = _crypto.generate_random_bytes(32)
		var f := FileAccess.open(TITOK_FAJL, FileAccess.WRITE)
		if f:
			f.store_buffer(eszkoz_titok)
	return eszkoz_titok


## gazdakent = true: a gazda_kulcs() után; egyébként vendégként lépek be
func csatlakozik(szobakod: String, gazdakent := false) -> void:
	bezar()
	szoba(szobakod, gazdakent)
	aktiv = true
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	_be_kuldve = false
	_varakozik = 0.0
	if _ws.connect_to_url(url + "?apikey=" + ANON_KULCS + "&vsn=1.0.0") != OK:
		_hiba("hiba")


## a szoba és a szerepem beállítása (kapcsolódás nélkül): ebből jön a szobatitok és az azonosítóm
func szoba(szobakod: String, gazdakent: bool) -> void:
	var uj := szobakod.to_upper().replace("-", "").strip_edges()
	if uj != kod or not gazdakent and gazda:
		# másik szoba: minden korábbi kulcs és sorszám érvénytelen
		sajat_aes = PackedByteArray()
		gazda_pem = ""
		_gazda_kulcs = null
		_gazda_sorsz = 0
	kod = uj
	gazda = gazdakent
	if not gazda:
		rsa = null
		rsa_nyilvanos = ""
		vendeg_aes = {}
	_szoba_titok = _crypto.hmac_digest(HashingContext.HASH_SHA256, _eszkoz(), (ELOTAG + kod).to_utf8_buffer())
	azon = azon_titokbol(_szoba_titok)


func bezar() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	aktiv = false
	bent = false


## gazdaként aláírva, vendégként nyersen (a vendég titkos részei a lépésben, AES-sel zárva mennek)
func kuld(adat: Dictionary) -> void:
	if bent:
		_kuld_nyers("broadcast", {"type": "broadcast", "event": "rb", "payload": alair(adat) if gazda else adat})


func _tema() -> String:
	return "realtime:" + ELOTAG + kod


func _kuld_nyers(esemeny: String, payload: Dictionary, tema := "") -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_ref += 1
	_ws.send_text(JSON.stringify({"topic": tema if tema != "" else _tema(),
		"event": esemeny, "payload": payload, "ref": str(_ref), "join_ref": "1"}))


func _hiba(mi: String) -> void:
	bezar()
	allapot_valtozott.emit(mi)


func _process(delta: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		_hiba("bontva" if bent else "hiba")
		return
	if not bent:
		_varakozik += delta
		if _varakozik > 12.0:
			_hiba("hiba")
			return
	if st != WebSocketPeer.STATE_OPEN:
		return
	if not _be_kuldve:
		_be_kuldve = true
		var be := {"config": {"broadcast": {"self": false, "ack": false},
			"presence": {"key": ""}, "private": true}}
		_kuldott_token = Fiok.token
		if _kuldott_token != "":
			be["access_token"] = _kuldott_token
		_kuld_nyers("phx_join", be)
	if bent and Fiok.token != "" and Fiok.token != _kuldott_token:
		_kuldott_token = Fiok.token
		_kuld_nyers("access_token", {"access_token": _kuldott_token})
	_sziv += delta
	if _sziv > 25.0:
		_sziv = 0.0
		_kuld_nyers("heartbeat", {}, "phoenix")
	while _ws != null and _ws.get_available_packet_count() > 0:
		var m: Variant = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
		if not m is Dictionary or m.get("topic", "") != _tema():
			continue
		var p: Variant = m.get("payload", {})
		match str(m.get("event", "")):
			"phx_reply":
				if not bent and p is Dictionary:
					if p.get("status", "") == "ok":
						bent = true
						allapot_valtozott.emit("kesz")
					else:
						_hiba("hiba")
						return
			"phx_error", "phx_close":
				_hiba("bontva" if bent else "hiba")
				return
			"broadcast":
				if p is Dictionary and p.get("payload") is Dictionary:
					var d := fogad(p["payload"])
					if not d.is_empty():
						uzenet.emit(d)


## egy beérkező üzenet szűrése: a gazda a vendégek nyers üzeneteit kapja (a lépéseket maga ellenőrzi),
## a vendég csak a gazda hiteles, aláírt üzeneteit
func fogad(d: Dictionary) -> Dictionary:
	if gazda:
		return {} if d.has("g") else d
	return gazdatol(d)


# ── A gazda aláírt üzenetei ─────────────────────────────────

## Gazda: új RSA-kulcs a szobához, vagy a mentett visszatöltése (a szoba újranyitásához).
## A visszaadott szobakód a nyilvános kulcs lenyomata.
func gazda_kulcs(mentett_pem := "") -> String:
	vendeg_aes = {}
	_vendeg_sorsz = {}
	_vendeg_ido = {}
	rsa = null
	if mentett_pem != "":
		var k := CryptoKey.new()
		if k.load_from_string(mentett_pem) == OK:
			rsa = k
	if rsa == null:
		rsa = _crypto.generate_rsa(1024)   # egy játékestére bőven elég, és a böngészőben is gyorsan elkészül
	rsa_nyilvanos = rsa.save_to_string(true)
	# a sorszám az időből indul, így újranyitás után is nagyobb, mint bármelyik korábbi
	_sorsz = int(Time.get_unix_time_from_system() * 1000.0)
	return kod_kulcsbol(rsa_nyilvanos)


## Gazda: a teljes kulcs (a mentéshez)
func gazda_titkos_pem() -> String:
	return rsa.save_to_string(false) if rsa != null else ""


## Gazda: az üzenet sorszámmal és aláírással
func alair(adat: Dictionary) -> Dictionary:
	var d := adat.duplicate()
	_sorsz += 1
	d["s"] = _sorsz
	d["pem"] = rsa_nyilvanos
	var szoveg := JSON.stringify(d)
	var ali := _crypto.sign(HashingContext.HASH_SHA256, szoveg.sha256_buffer(), rsa)
	return {"g": szoveg, "a": Marshalls.raw_to_base64(ali)}


## Vendég: a gazda üzenetének ellenőrzése. Üres, ha nem a gazdától jön (rossz kulcs vagy aláírás),
## vagy régi (már látott sorszámú) üzenet.
func gazdatol(p: Dictionary) -> Dictionary:
	if not p.get("g") is String or not p.get("a") is String:
		return {}
	var szoveg: String = p["g"]
	var d: Variant = JSON.parse_string(szoveg)
	if not d is Dictionary:
		return {}
	var k := _gazda_kulcs
	var pem := str(d.get("pem", ""))
	if k == null or pem != gazda_pem:
		# a gazda kulcsa csak az lehet, amelyiknek a lenyomata a szobakód
		if pem == "" or kod_kulcsbol(pem) != kod:
			return {}
		k = CryptoKey.new()
		if k.load_from_string(pem, true) != OK:
			return {}
	if not _crypto.verify(HashingContext.HASH_SHA256, szoveg.sha256_buffer(), Marshalls.base64_to_raw(p["a"]), k):
		return {}
	var s := int(d.get("s", 0))
	if s <= _gazda_sorsz:
		return {}
	_gazda_sorsz = s
	_gazda_kulcs = k
	gazda_pem = pem
	d.erase("s")
	return d


# ── A vendégek kulcsa és lépései ────────────────────────────

## Vendég: saját AES-kulcs és a szobatitok, a gazda nyilvános kulcsával lezárva (base64).
func vendeg_kulcs(pem := "") -> String:
	if pem == "":
		pem = gazda_pem
	if sajat_aes.is_empty():
		sajat_aes = _crypto.generate_random_bytes(32)
		_sorsz = 0
	var k := CryptoKey.new()
	if pem == "" or k.load_from_string(pem, true) != OK:
		return ""
	var ido := PackedByteArray()
	ido.resize(8)
	ido.encode_u64(0, int(Time.get_unix_time_from_system() * 1000.0))
	return Marshalls.raw_to_base64(_crypto.encrypt(k, sajat_aes + _szoba_titok + ido))


## Gazda: a vendég lezárt kulcsának kibontása. Csak az jegyezhet be kulcsot egy azonosítóhoz, aki
## ismeri a hozzá tartozó szobatitkot; egy régi kulcsküldés újrajátszása sem írja felül az újabbat.
func vendeg_kulcs_fogad(ki: String, lezart: String) -> bool:
	if rsa == null or lezart == "" or ki == "":
		return false
	var b := _crypto.decrypt(rsa, Marshalls.base64_to_raw(lezart))
	if b.size() != 72:
		return false
	if azon_titokbol(b.slice(32, 64)) != ki:
		return false
	var ido := b.decode_u64(64)
	if _vendeg_ido.has(ki) and ido <= int(_vendeg_ido[ki]):
		return false
	_vendeg_ido[ki] = ido
	var k := b.slice(0, 32)
	if vendeg_aes.get(ki, PackedByteArray()) != k:
		vendeg_aes[ki] = k
		_vendeg_sorsz[ki] = 0
	return true


## Vendég: egy lépés (vagy jelzés) a saját kulcsommal lezárva, sorszámmal
func vendeg_zar(adat: Dictionary) -> String:
	var d := adat.duplicate()
	_sorsz += 1
	d["s"] = _sorsz
	return zar(sajat_aes, d)


## Gazda: a vendég lépésének kibontása. Üres, ha nem az ő kulcsával zárták, ha megsérült,
## vagy ha egy már látott lépés újrajátszása.
func vendeg_nyit(ki: String, z: String) -> Dictionary:
	if not vendeg_aes.has(ki):
		return {}
	var d := nyit(vendeg_aes[ki], z)
	var s := int(d.get("s", 0))
	if d.is_empty() or s <= int(_vendeg_sorsz.get(ki, 0)):
		return {}
	_vendeg_sorsz[ki] = s
	d.erase("s")
	return d


# ── AES-CBC + HMAC-SHA256 ───────────────────────────────────

## két külön kulcs a közösből: egy a titkosításhoz, egy a hitelesítéshez
static func _kulcsok(kulcs: PackedByteArray) -> Array:
	var c := Crypto.new()
	return [c.hmac_digest(HashingContext.HASH_SHA256, kulcs, "titkosit".to_utf8_buffer()),
		c.hmac_digest(HashingContext.HASH_SHA256, kulcs, "hitelesit".to_utf8_buffer())]


static func zar(kulcs: PackedByteArray, adat: Dictionary) -> String:
	if kulcs.size() != 32:
		return ""
	var kk := _kulcsok(kulcs)
	var nyers := JSON.stringify(adat).to_utf8_buffer()
	var hossz := nyers.size()
	var parna := 16 - (hossz + 4) % 16
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, hossz)
	b.append_array(nyers)
	var p := PackedByteArray()
	p.resize(parna)
	b.append_array(p)
	var c := Crypto.new()
	var iv := c.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, kk[0], iv)
	var t := iv + aes.update(b)
	aes.finish()
	return Marshalls.raw_to_base64(t + c.hmac_digest(HashingContext.HASH_SHA256, kk[1], t))


static func nyit(kulcs: PackedByteArray, s: String) -> Dictionary:
	if kulcs.size() != 32 or s == "":
		return {}
	var b := Marshalls.base64_to_raw(s)
	if b.size() < 64 or (b.size() - 48) % 16 != 0:
		return {}
	var kk := _kulcsok(kulcs)
	var c := Crypto.new()
	var t := b.slice(0, b.size() - 32)
	if not c.constant_time_compare(c.hmac_digest(HashingContext.HASH_SHA256, kk[1], t), b.slice(b.size() - 32)):
		return {}   # megsérült vagy hamisított üzenet
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, kk[0], t.slice(0, 16))
	var n := aes.update(t.slice(16))
	aes.finish()
	var hossz := n.decode_u32(0)
	if hossz > n.size() - 4:
		return {}
	var d: Variant = JSON.parse_string(n.slice(4, 4 + hossz).get_string_from_utf8())
	return d if d is Dictionary else {}
