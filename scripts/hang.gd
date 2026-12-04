extends Node
## Zene és hanghatások (a hangok a tools/hangok.py-val, programból készültek).

const HANGOK := ["kurt", "dob", "szavaz", "lap", "fordit", "siker", "kudarc", "szem", "gong", "hollo",
	"gyozelem", "vereseg", "kattint", "csengo", "latomas"]

var _zene := AudioStreamPlayer.new()
var _csatornak: Array[AudioStreamPlayer] = []
var _kov := 0
var _tar := {}


func _ready() -> void:
	add_child(_zene)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_csatornak.append(p)
	for n in HANGOK:
		var ut := "res://audio/%s.wav" % n
		if ResourceLoader.exists(ut):
			_tar[n] = load(ut)
	if ResourceLoader.exists("res://audio/zene.wav"):
		_zene.stream = load("res://audio/zene.wav")
		_zene.finished.connect(_zene.play)
		hangero()
		_zene.play()


func hangero() -> void:
	_zene.volume_db = linear_to_db(maxf(float(Adat.beall["zene"]) * 0.8, 0.0001))


func szol(nev: String, magassag := 1.0, kesleltet := 0.0) -> void:
	var v := float(Adat.beall["hang"])
	if v <= 0.0 or not _tar.has(nev):
		return
	if kesleltet > 0.0:
		await get_tree().create_timer(kesleltet).timeout
	var p := _csatornak[_kov]
	_kov = (_kov + 1) % _csatornak.size()
	p.stream = _tar[nev]
	p.pitch_scale = magassag
	p.volume_db = linear_to_db(v)
	p.play()
