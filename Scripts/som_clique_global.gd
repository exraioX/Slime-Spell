extends Node

@export var som_clique: AudioStream = preload("res://Sons/clique1.wav")
@export_range(-40.0, 6.0) var volume_db: float = 0.0

var _player: AudioStreamPlayer
var _ultimo_clique_ms: int = -1000

func _ready() -> void:
	# Garante que o som continue tocando mesmo se o jogo pausar ou trocar de cena
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	_player = AudioStreamPlayer.new()
	_player.stream = som_clique
	_player.volume_db = volume_db
	add_child(_player)

func _input(event: InputEvent) -> void:
	var clique: bool = (
		(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventScreenTouch and event.pressed)
	)
	if not clique or _player == null or _player.stream == null:
		return
	# No celular o toque tambem gera um clique de mouse emulado; evita tocar 2x.
	var agora: int = Time.get_ticks_msec()
	if agora - _ultimo_clique_ms < 40:
		return
	_ultimo_clique_ms = agora
	_player.play()
