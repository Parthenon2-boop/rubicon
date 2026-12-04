extends Node
## Online szoba szobakóddal: Supabase Realtime „broadcast” (Phoenix-üzenetek WebSocketen).
## A gazda dönt mindenről; a többiek a lépéseiket küldik, és a gazdától kapják az állapotot.
##
## Titkos adatok (ki a kém, kinek mi van a kezében, ki milyen lapot tett be): a csatornán
## mindenki minden üzenetet megkap, ezért ezek titkosítva mennek. A gazda RSA-kulcsot készít,
## a nyilvános felét közzéteszi; a vendég egy saját AES-kulcsot küld neki ezzel lezárva.
## Utána a vendég lépései és a neki szóló titkok ezzel az AES-kulccsal utaznak.

signal uzenet(adat: Dictionary)
signal allapot_valtozott(allapot: String)

const PROTOKOLL := 1
const ALAP_URL := "wss://gxvepswtairfqvosdcpb.supabase.co/realtime/v1/websocket"
const ANON_KULCS := "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imd4dmVwc3d0YWlyZnF2b3NkY3BiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODk4MzQyMzYsImV4cCI6MjEwNTQxMDIzNn0.9A86POfj49aRynE3rerz4nMbfds7xny6GLuRePpgSSI"
## A csatorna neve „tv-rb-KÓD”: a Parthenon-játékok meglévő „tv-” szobaszabálya alá esik.
const ELOTAG := "tv-rb-"
const BETUK := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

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
var rsa: CryptoKey = null          # gazda: a teljes kulcs
var rsa_nyilvanos := ""            # gazda: PEM
var sajat_aes := PackedByteArray() # vendég: a saját kulcsom
var vendeg_aes := {}               # gazda: azon -> kulcs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--jelzo="):
			url = a.trim_prefix("--jelzo=")


static func uj_kod() -> String:
	var s := ""
	for i in 6:
		s += BETUK[randi() % BETUK.length()]
	return s


func csatlakozik(szobakod: String) -> void:
	bezar()
	kod = szobakod.to_upper().replace("-", "").strip_edges()
	aktiv = true
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_ws.outbound_buffer_size = 1 << 20
	_be_kuldve = false
	_varakozik = 0.0
	if _ws.connect_to_url(url + "?apikey=" + ANON_KULCS + "&vsn=1.0.0") != OK:
		_hiba("hiba")


func bezar() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	aktiv = false
	bent = false


func kuld(adat: Dictionary) -> void:
	if bent:
		_kuld_nyers("broadcast", {"type": "broadcast", "event": "rb", "payload": adat})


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
					uzenet.emit(p["payload"])


# ── Titkosítás ──────────────────────────────────────────────

## Gazda: új RSA-kulcs a szobához (a nyilvános fele a várószobában megy ki).
func gazda_kulcs() -> void:
	vendeg_aes = {}
	rsa = _crypto.generate_rsa(1024)   # egy játékestére bőven elég, és a böngészőben is gyorsan elkészül
	rsa_nyilvanos = rsa.save_to_string(true)


## Vendég: saját AES-kulcs, a gazda nyilvános kulcsával lezárva (base64).
func vendeg_kulcs(gazda_pem: String) -> String:
	if sajat_aes.is_empty():
		sajat_aes = _crypto.generate_random_bytes(32)
	var k := CryptoKey.new()
	if k.load_from_string(gazda_pem, true) != OK:
		return ""
	return Marshalls.raw_to_base64(_crypto.encrypt(k, sajat_aes))


## Gazda: a vendég lezárt kulcsának kibontása.
func vendeg_kulcs_fogad(azon: String, lezart: String) -> bool:
	if rsa == null or lezart == "":
		return false
	var k := _crypto.decrypt(rsa, Marshalls.base64_to_raw(lezart))
	if k.size() != 32:
		return false
	vendeg_aes[azon] = k
	return true


static func zar(kulcs: PackedByteArray, adat: Dictionary) -> String:
	if kulcs.size() != 32:
		return ""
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
	var iv := Crypto.new().generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, kulcs, iv)
	var t := aes.update(b)
	aes.finish()
	return Marshalls.raw_to_base64(iv + t)


static func nyit(kulcs: PackedByteArray, s: String) -> Dictionary:
	if kulcs.size() != 32 or s == "":
		return {}
	var b := Marshalls.base64_to_raw(s)
	if b.size() < 32 or (b.size() - 16) % 16 != 0:
		return {}
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, kulcs, b.slice(0, 16))
	var t := aes.update(b.slice(16))
	aes.finish()
	var hossz := t.decode_u32(0)
	if hossz > t.size() - 4:
		return {}
	var d: Variant = JSON.parse_string(t.slice(4, 4 + hossz).get_string_from_utf8())
	return d if d is Dictionary else {}
