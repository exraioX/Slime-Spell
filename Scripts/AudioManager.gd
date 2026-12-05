extends Node

# ============================================================
# AUDIO MANAGER
# Unifica os antigos autoloads:
#   - musica_menu.gd      (música global do menu)
#   - som_clique_global.gd (clique global)
#
# O áudio do mundo continua em sons.gd / sons.tscn, que é instanciado
# dentro da cena principal. O áudio do menu (audio_menu.gd) também foi
# absorvido: a música vem de tocar_musica() e o clique do autoload global.
# ============================================================

@export var som_clique: AudioStream = preload("res://Sons/clique1.wav")
@export_range(-40.0, 6.0) var volume_clique_db: float = 0.0

var _player_musica: AudioStreamPlayer
var _player_clique: AudioStreamPlayer
var _ultimo_clique_ms: int = -1000


func _ready() -> void:
	# Continua tocando mesmo se o jogo pausar ou trocar de cena
	process_mode = Node.PROCESS_MODE_ALWAYS

	_player_musica = AudioStreamPlayer.new()
	_player_musica.bus = "Master"
	add_child(_player_musica)

	_player_clique = AudioStreamPlayer.new()
	_player_clique.stream = som_clique
	_player_clique.volume_db = volume_clique_db
	add_child(_player_clique)


func tocar_musica(stream: AudioStream, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	# Evita reiniciar a música se ela já estiver tocando
	if _player_musica.stream == stream and _player_musica.playing:
		return
	_player_musica.stream = stream
	_player_musica.volume_db = volume_db
	_player_musica.play()


func parar_com_fade(duracao: float = 1.0) -> void:
	if not _player_musica.playing:
		return
	var tween := create_tween()
	tween.tween_property(_player_musica, "volume_db", -40.0, duracao)
	await tween.finished
	_player_musica.stop()


func _input(event: InputEvent) -> void:
	var clique: bool = (
		(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
		or (event is InputEventScreenTouch and event.pressed)
	)
	if not clique or _player_clique == null or _player_clique.stream == null:
		return
	# No celular o toque também gera um clique de mouse emulado; evita tocar 2x.
	var agora: int = Time.get_ticks_msec()
	if agora - _ultimo_clique_ms < 40:
		return
	_ultimo_clique_ms = agora
	_player_clique.play()
