extends Control

@export_file("*.tscn") var cena_principal: String = "res://Cenas/principal.tscn"

@export_group("Áudio da Cutscene")
@export var audio_cutscene: AudioStream
@export_range(-40.0, 6.0) var volume_audio_cutscene_db: float = -8.0

@export_group("Pular (PC e Celular)")
@export var pular_com_toque: bool = true
@export var pular_com_tecla: bool = true
@export var segundos_antes_de_pular: float = 1.0
@export var mostrar_botao_pular: bool = true

@onready var video: VideoStreamPlayer = $VideoStreamPlayer

var _finalizada: bool = false
var _player_audio: AudioStreamPlayer = null
var _tempo_decorrido: float = 0.0
var _botao_pular: Button = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ajustar_video()
	_montar_botao_pular()

	video.loop = false
	video.autoplay = false

	if not video.finished.is_connected(_on_video_finished):
		video.finished.connect(_on_video_finished)

	if video.stream == null:
		push_error("CUTSCENE: nenhum OGV foi atribuido ao VideoStreamPlayer.")
		return

	print("CUTSCENE: cena aberta. Video: ", video.stream.resource_path)
	call_deferred("_iniciar_video")


func _ajustar_video() -> void:
	# Mantém o vídeo 16:9 com barras pretas em vez de esticar em 19,5:9 ou 4:3.
	if video == null:
		return
	var pai: Node = video.get_parent()
	if pai is AspectRatioContainer:
		return

	# Fundo preto garante as barras mesmo se a cor de limpeza do projeto não for preta.
	if get_node_or_null("FundoPreto") == null:
		var fundo := ColorRect.new()
		fundo.name = "FundoPreto"
		fundo.color = Color.BLACK
		fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fundo)
		move_child(fundo, 0)
		fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var caixa := AspectRatioContainer.new()
	caixa.name = "CaixaVideo"
	caixa.ratio = 16.0 / 9.0
	caixa.stretch_mode = AspectRatioContainer.STRETCH_FIT
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(caixa)
	caixa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video.reparent(caixa, false)
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _montar_botao_pular() -> void:
	if not mostrar_botao_pular:
		return
	_botao_pular = Button.new()
	_botao_pular.name = "BotaoPular"
	_botao_pular.text = "PULAR"
	_botao_pular.focus_mode = Control.FOCUS_NONE
	_botao_pular.custom_minimum_size = Vector2(120, 64)
	_botao_pular.anchor_left = 0.0
	_botao_pular.anchor_right = 0.0
	_botao_pular.anchor_top = 0.0
	_botao_pular.anchor_bottom = 0.0
	_botao_pular.add_theme_font_size_override("font_size", 28)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	estilo.border_color = Color(1, 1, 1, 0.35)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(32)
	estilo.set_content_margin_all(10)
	_botao_pular.add_theme_stylebox_override("normal", estilo)
	var estilo_hover := estilo.duplicate() as StyleBoxFlat
	estilo_hover.bg_color = Color(0.15, 0.35, 0.55, 0.75)
	_botao_pular.add_theme_stylebox_override("hover", estilo_hover)
	_botao_pular.add_theme_stylebox_override("pressed", estilo_hover)
	_botao_pular.pressed.connect(_pular_cutscene)
	add_child(_botao_pular)
	_posicionar_botao_pular()
	if not get_viewport().size_changed.is_connected(_posicionar_botao_pular):
		get_viewport().size_changed.connect(_posicionar_botao_pular)


func _posicionar_botao_pular() -> void:
	if not is_instance_valid(_botao_pular):
		return
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0:
		return

	# Margem lógica mínima em relação à borda da área segura.
	var margem: float = 28.0
	var segura := Rect2(Vector2.ZERO, tela)

	# Safe area do sistema (notch/barra de status) convertida para o espaço lógico.
	var area_sistema: Rect2i = DisplayServer.get_display_safe_area()
	var tamanho_sistema: Vector2i = DisplayServer.screen_get_size()
	if area_sistema.size.x > 0 and area_sistema.size.y > 0 and tamanho_sistema.x > 0 and tamanho_sistema.y > 0:
		var escala: Vector2 = tela / Vector2(tamanho_sistema)
		var convertida := Rect2(Vector2(area_sistema.position) * escala, Vector2(area_sistema.size) * escala)
		var dentro := convertida.intersection(Rect2(Vector2.ZERO, tela))
		# Só usa se a leitura fizer sentido (evita valores estranhos no desktop).
		if dentro.size.x >= tela.x * 0.5 and dentro.size.y >= tela.y * 0.5:
			segura = dentro

	var util := Rect2(
		segura.position + Vector2(margem, margem),
		(segura.size - Vector2(margem, margem) * 2.0).max(Vector2.ZERO)
	)
	if util.size.x <= 0.0 or util.size.y <= 0.0:
		util = segura

	# Canto superior direito da área segura, alvo de 170x64 (>= 64 de altura).
	var largura: float = minf(170.0, util.size.x)
	_botao_pular.size = Vector2(largura, 64.0)
	_botao_pular.position = Vector2(util.end.x - largura, util.position.y)


func _iniciar_video() -> void:
	if not is_instance_valid(video):
		return

	video.stop()
	video.play()

	# Toca o áudio junto com o vídeo, encerrando com ele
	if audio_cutscene != null:
		_player_audio = AudioStreamPlayer.new()
		_player_audio.stream = audio_cutscene
		_player_audio.volume_db = volume_audio_cutscene_db
		add_child(_player_audio)
		_player_audio.play()

	await get_tree().process_frame

	if not video.is_playing():
		push_error("CUTSCENE: o video nao iniciou. Confira o Stream e o arquivo OGV.")


func _process(delta: float) -> void:
	_tempo_decorrido += delta


func _input(event: InputEvent) -> void:
	if _finalizada or _tempo_decorrido < segundos_antes_de_pular:
		return

	var pular := false
	if pular_com_toque:
		if event is InputEventScreenTouch and event.pressed:
			pular = true
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pular = true
	if pular_com_tecla and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			pular = true

	if pular:
		_pular_cutscene()
		get_viewport().set_input_as_handled()


func _pular_cutscene() -> void:
	# Mesma guarda de tempo do toque/tecla, inclusive para o botão PULAR.
	if _finalizada or _tempo_decorrido < segundos_antes_de_pular:
		return
	_finalizar()


func _on_video_finished() -> void:
	if _finalizada:
		return
	print("CUTSCENE: video finalizado. Indo para a fase principal.")
	_finalizar()


func _finalizar() -> void:
	if _finalizada:
		return
	_finalizada = true

	if is_instance_valid(video):
		video.stop()

	if _player_audio != null:
		_player_audio.stop()
		_player_audio.queue_free()
		_player_audio = null

	if is_instance_valid(_botao_pular):
		_botao_pular.disabled = true
		_botao_pular.visible = false

	Jogo.tocar_intro_principal = true

	if not ResourceLoader.exists(cena_principal):
		push_error("CUTSCENE: cena principal nao encontrada: " + cena_principal)
		return

	await Jogo.trocar_cena(cena_principal, false)
