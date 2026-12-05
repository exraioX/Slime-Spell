extends CanvasLayer

@export var musica_tema: AudioStream
@export_file("*.tscn") var cena_cutscene_inicial: String = "res://Cenas/cutscene_inicial.tscn"
@export_file("*.tscn") var cena_principal: String = "res://Cenas/principal.tscn"

@export_group("Botões")
@export var textura_play_hover: Texture2D
@export var textura_config_hover: Texture2D
@export var textura_continuar_hover: Texture2D

@export_group("Layout")
@export var resolucao_design: Vector2 = Vector2(1280, 720)
# Região (em coordenadas da arte) que nunca pode sair da tela: botões do menu.
@export var area_conteudo_menu: Rect2 = Rect2(70, 420, 380, 300)

# Tempos curtos: a tela de loading precisa ser percebida, nunca travar o jogador.
const DURACAO_FADE_LOADING: float = 0.18
const TEMPO_MINIMO_LOADING: float = 0.40
const DURACAO_FADE_MUSICA: float = 0.24
const DURACAO_FEEDBACK_CLICK: float = 0.09
const ESCALA_FEEDBACK_CLICK: float = 1.06

@onready var tela_loading: CanvasLayer = $TelaLoading
@onready var latinha: Sprite2D = $TelaLoading/Latinha
@onready var loading_fundo: ColorRect = $TelaLoading/ColorRect
@onready var camera_menu: Camera2D = $Camera2D
@onready var sprite_play: Sprite2D = $Areaplay/play
@onready var sprite_config: Sprite2D = $Areaconfig/config
@onready var sprite_continuar: Sprite2D = $Areacontinuar/continuar
@onready var area_play: Area2D = $Areaplay
@onready var area_config: Area2D = $Areaconfig
@onready var area_continuar: Area2D = $Areacontinuar

var ja_clicou := false
var _regiao_play: Rect2
var _regiao_config: Rect2
var _regiao_continuar: Rect2
var _regiao_play_hover: Rect2 = Rect2(14.449, 400.461, 178.348, 77.236)
var _regiao_config_hover: Rect2 = Rect2(9.851, 533.692, 218.962, 75.718)
var _regiao_continuar_hover: Rect2 = Rect2(21, 551, 350, 76)
var _tex_play_normal: Texture2D
var _tex_config_normal: Texture2D
var _tex_continuar_normal: Texture2D
var _scale_play_normal: Vector2 = Vector2.ONE
var _scale_config_normal: Vector2 = Vector2.ONE
var _scale_continuar_normal: Vector2 = Vector2.ONE

func _ready() -> void:
	tela_loading.visible = false
	_ajustar_camera_menu()
	_ajustar_tela_loading()
	if not get_viewport().size_changed.is_connected(_ao_redimensionar):
		get_viewport().size_changed.connect(_ao_redimensionar)
	# Inicia a música global assim que o menu abre
	AudioManager.tocar_musica(musica_tema)
	_tex_play_normal = sprite_play.texture
	_tex_config_normal = sprite_config.texture
	_tex_continuar_normal = sprite_continuar.texture
	_regiao_play = sprite_play.region_rect
	_regiao_config = sprite_config.region_rect
	_regiao_continuar = sprite_continuar.region_rect
	_scale_play_normal = sprite_play.scale
	_scale_config_normal = sprite_config.scale
	_scale_continuar_normal = sprite_continuar.scale

	area_play.mouse_entered.connect(func(): _set_hover(sprite_play, textura_play_hover))
	area_play.mouse_exited.connect(func(): _set_normal(sprite_play, _tex_play_normal, _regiao_play))
	area_config.mouse_entered.connect(func(): _set_hover(sprite_config, textura_config_hover))
	area_config.mouse_exited.connect(func(): _set_normal(sprite_config, _tex_config_normal, _regiao_config))
	area_continuar.mouse_entered.connect(func(): _set_hover(sprite_continuar, textura_continuar_hover))
	area_continuar.mouse_exited.connect(func(): _set_normal(sprite_continuar, _tex_continuar_normal, _regiao_continuar))


func _ao_redimensionar() -> void:
	_ajustar_camera_menu()
	_ajustar_tela_loading()

func _ajustar_camera_menu() -> void:
	if camera_menu == null:
		return
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0 or resolucao_design.x <= 0.0 or resolucao_design.y <= 0.0:
		return
	# "Cover": a arte 1280x720 preenche a tela inteira em qualquer proporção,
	# mantendo o mesmo enquadramento central (sem faixa sobrando embaixo).
	var zoom: float = maxf(tela.x / resolucao_design.x, tela.y / resolucao_design.y)
	var meio: Vector2 = tela / (2.0 * zoom)
	var centro: Vector2 = resolucao_design * 0.5
	centro.x = _centro_eixo(centro.x, area_conteudo_menu.position.x, area_conteudo_menu.end.x, 0.0, resolucao_design.x, meio.x)
	centro.y = _centro_eixo(centro.y, area_conteudo_menu.position.y, area_conteudo_menu.end.y, 0.0, resolucao_design.y, meio.y)
	camera_menu.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	camera_menu.zoom = Vector2(zoom, zoom)
	camera_menu.position = centro
	camera_menu.make_current()

func _centro_eixo(preferido: float, ui_ini: float, ui_fim: float, arte_ini: float, arte_fim: float, meio: float) -> float:
	# Primeiro garante que a área de conteúdo apareça; depois mantém a câmera
	# dentro da arte para não revelar faixas pretas.
	var min_ui: float = ui_fim - meio
	var max_ui: float = ui_ini + meio
	var alvo: float = preferido
	if min_ui <= max_ui:
		alvo = clampf(alvo, min_ui, max_ui)
	else:
		alvo = (ui_ini + ui_fim) * 0.5
	return clampf(alvo, arte_ini + meio, arte_fim - meio)

func _ajustar_tela_loading() -> void:
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if loading_fundo != null:
		loading_fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		loading_fundo.scale = Vector2.ONE
		loading_fundo.position = Vector2.ZERO
	if latinha != null and tela.y > 0.0:
		# Mantém o mesmo tamanho e canto relativo que o carregamento tinha em 1080p.
		var escala: float = 0.08 * 1.5 * (tela.y / 1080.0)
		latinha.scale = Vector2(escala, escala)
		latinha.position = Vector2(tela.x * 0.94, tela.y * 0.843)

func _set_hover(sprite: Sprite2D, tex: Texture2D) -> void:
	if tex == null:
		return
	sprite.texture = tex
	sprite.region_enabled = true
	if sprite == sprite_play:
		sprite.region_rect = _regiao_play_hover
		sprite.scale = Vector2.ONE
	elif sprite == sprite_continuar:
		sprite.region_rect = _regiao_continuar_hover
		sprite.scale = Vector2.ONE
	else:
		sprite.region_rect = _regiao_config_hover
		sprite.scale = Vector2.ONE

func _set_normal(sprite: Sprite2D, tex: Texture2D, regiao: Rect2) -> void:
	sprite.texture = tex
	sprite.region_enabled = true
	sprite.region_rect = regiao
	if sprite == sprite_play:
		sprite.scale = _scale_play_normal
	elif sprite == sprite_continuar:
		sprite.scale = _scale_continuar_normal
	else:
		sprite.scale = _scale_config_normal

func _process(delta: float) -> void:
	if ja_clicou:
		latinha.rotation += 5.0 * delta

func _iniciar_transicao(caminho: String) -> void:
	tela_loading.visible = true
	_ajustar_tela_loading()
	var tween := create_tween().set_parallel(true)
	for filho in tela_loading.get_children():
		var item := filho as CanvasItem
		if item != null:
			item.modulate.a = 0.0
			tween.tween_property(item, "modulate:a", 1.0, DURACAO_FADE_LOADING).set_ease(Tween.EASE_OUT)

	# Fade da música em paralelo. Como é mais curto que o tempo mínimo de exibição,
	# o stop() acontece antes da troca de cena: sem etapa sequencial e sem corrida.
	AudioManager.parar_com_fade(DURACAO_FADE_MUSICA)
	# O timer já cobre o fade de entrada, então não há segundo await aqui.
	await get_tree().create_timer(TEMPO_MINIMO_LOADING).timeout

	await Jogo.trocar_cena(caminho, false)


func _feedback_click(sprite: Sprite2D, tex: Texture2D) -> void:
	_set_hover(sprite, tex)
	var escala_base: Vector2 = sprite.scale
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "scale", escala_base * ESCALA_FEEDBACK_CLICK, DURACAO_FEEDBACK_CLICK * 0.45)
	tween.tween_property(sprite, "scale", escala_base, DURACAO_FEEDBACK_CLICK * 0.55)
	await tween.finished

func _evento_pressionado(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		return true
	if event is InputEventScreenTouch and event.pressed:
		return true
	return false


func _on_areaplay_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not ja_clicou and _evento_pressionado(event):
		ja_clicou = true

		# Feedback do clique/toque (no celular não existe hover).
		await _feedback_click(sprite_play, textura_play_hover)

		Jogo.iniciar_novo_jogo()
		await _iniciar_transicao(cena_cutscene_inicial)

func _on_areacontinuar_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if not ja_clicou and _evento_pressionado(event):
		ja_clicou = true

		# Feedback do clique/toque (no celular não existe hover).
		await _feedback_click(sprite_continuar, textura_continuar_hover)

		var cena_destino := cena_principal
		if Jogo.existe_progresso():
			Jogo.recarregar_progresso()
		else:
			Jogo.iniciar_novo_jogo()
			cena_destino = cena_cutscene_inicial
		await _iniciar_transicao(cena_destino)

func _on_areaconfig_input_event(_viewport: Node, event: InputEvent, _shape_idx: int) -> void:
	if _evento_pressionado(event):
		# Feedback do clique/toque (no celular não existe hover).
		await _feedback_click(sprite_config, textura_config_hover)
		_set_normal(sprite_config, _tex_config_normal, _regiao_config)
