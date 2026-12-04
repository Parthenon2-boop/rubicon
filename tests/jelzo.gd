extends SceneTree

# HELYI JELZŐ az online szoba próbájához – fejlesztői eszköz, a kiadásba nem kerül.
#
#   godot --headless --path . --script res://tests/jelzo.gd
#   godot --headless --path . -- --proba-gazda=ABC234 --jelzo=ws://127.0.0.1:27031
#   godot --headless --path . -- --proba-vendeg=ABC234 --jelzo=ws://127.0.0.1:27031
#
# A Supabase Realtime-ból annyit utánoz, amennyit a halo.gd használ: belépés a csatornára
# (phx_join → phx_reply ok), és a „broadcast” továbbítása a csatorna többi tagjának.
# Csak a saját gépről érhető el (127.0.0.1), és négy perc után magától kilép.

const KAPU := 27031
const ELET_MP := 240.0

var _szerver := TCPServer.new()
var _tagok: Array = []
var _t := 0.0


func _initialize() -> void:
	if _szerver.listen(KAPU, "127.0.0.1") != OK:
		print("[jelzo] a kapu foglalt: ", KAPU)
		quit(1)
		return
	print("[jelzo] fut: ws://127.0.0.1:", KAPU)


func _process(delta: float) -> bool:
	_t += delta
	if _t > ELET_MP:
		print("[jelzo] vége")
		return true
	while _szerver.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.inbound_buffer_size = 1 << 20
		ws.outbound_buffer_size = 1 << 20
		if ws.accept_stream(_szerver.take_connection()) == OK:
			_tagok.append({"ws": ws, "tema": ""})
	for tag in _tagok.duplicate():
		var ws: WebSocketPeer = tag["ws"]
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_tagok.erase(tag)
			continue
		while ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_available_packet_count() > 0:
			_uzenet(tag, ws.get_packet().get_string_from_utf8())
	return false


func _uzenet(tag: Dictionary, szoveg: String) -> void:
	var m: Variant = JSON.parse_string(szoveg)
	if not (m is Dictionary):
		return
	var tema := str(m.get("topic", ""))
	match str(m.get("event", "")):
		"phx_join":
			tag["tema"] = tema
			print("[jelzo] belépett: ", tema)
			(tag["ws"] as WebSocketPeer).send_text(JSON.stringify({"event": "phx_reply", "topic": tema,
				"ref": m.get("ref"), "payload": {"status": "ok", "response": {}}}))
		"broadcast":
			var p: Variant = m.get("payload", {})
			for masik in _tagok:
				if masik == tag or str(masik["tema"]) != tema:
					continue
				var w: WebSocketPeer = masik["ws"]
				if w.get_ready_state() == WebSocketPeer.STATE_OPEN:
					w.send_text(JSON.stringify({"event": "broadcast", "topic": tema, "ref": null, "payload": p}))
