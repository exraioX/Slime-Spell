@tool
extends Control

@export_group("Navegação")
@export_file("*.tscn") var cena_mundo_principal: String = "res://Cenas/principal.tscn"

@export_group("1. Fases Deitadas (Usa fase1, fase2... de ContainerDeitada)")
@export var deitadas_originais: Array[Texture2D] = []
@export var deitadas_com_erros: Array[Texture2D] = []

@export_group("2. Fases Em Pé (Usa fase1, fase2... de ContainerEmPe)")
@export var em_pe_originais: Array[Texture2D] = []
@export var em_pe_com_erros: Array[Texture2D] = []

@export_group("Configurações Gerais")
@export var tempo_por_imagem: float = 240.0
@export var raio_circulo: float = 24.0
@export var distancia_acerto: float = 40.0
@export var margem_lateral_em_pe: float = 25.0
@export var espacamento_vertical_em_pe: float = 58.0

@export_group("Gabarito (Modo Editor)")
## Resolucao em que os marcadores foram posicionados no editor.
## Mantem os pontos corretos em qualquer tamanho de janela/aspecto.
@export var resolucao_referencia_gabarito: Vector2 = Vector2(1920, 1080)

@export_group("Estilo Visual e Fonte")
@export var fonte_personalizada: Font
@export var tamanho_fonte_hud: int = 20

@export_group("Modo Editor (Para marcar os pontos)")
@export var fase_para_marcar_no_editor: int = 1:
	set(valor):
		fase_para_marcar_no_editor = max(1, valor)
		if Engine.is_editor_hint():
			_atualizar_preview_editor()

@export_group("Áudios")
@export var som_colocar: AudioStream
@export var som_acerto: AudioStream
@export var som_erro: AudioStream
@export var musica_fundo: AudioStream
@export_range(-40.0, 6.0) var volume_musica_fundo_db: float = -8.0

@export_group("Tutorial e Camera")
@export var zoom_minigame: Vector2 = Vector2(1.15, 1.15)
@export_range(0.0, 4000.0, 10.0) var velocidade_pan: float = 600.0
@export var pan_com_teclado: bool = true
@export_multiline var texto_tutorial: String = "Encontre as 7 diferenças entre as imagens.\nArraste os círculos e coloque na imagem da direita para marcar os erros.\nUse as setas ou WASD para mover a imagem ampliada.\nUse a lupa (+ / -) para ajustar o zoom.\nQuando terminar, clique em ENVIAR RESPOSTAS."
@export_multiline var texto_tutorial_toque: String = "Encontre as 7 diferenças entre as imagens.\nArraste os círculos com o dedo e coloque na imagem da direita para marcar os erros.\nArraste a imagem com um dedo para navegar.\nUse a lupa (+ / -) para dar zoom (você pode aproximar mais no celular).\nQuando terminar, toque em ENVIAR RESPOSTAS."
@export var imagem_tutorial: Texture2D

@export_group("Zoom Manual")
@export_range(1.0, 4.0, 0.01) var zoom_minimo: float = 1.0
@export_range(1.0, 4.0, 0.01) var zoom_maximo: float = 2.5
@export_range(0.01, 1.0, 0.01) var zoom_passo: float = 0.15
@export var mostrar_controles_zoom: bool = true

@onready var container_em_pe: Container = get_node_or_null("ContainerEmPe")
@onready var container_deitada: Container = get_node_or_null("ContainerDeitada")
@onready var label_erros: Label = find_child("LabelErros", true, false) as Label
@onready var label_tempo: Label = find_child("LabelTempo", true, false) as Label

var _fila_fases: Array[Dictionary] = []
var _img_certa_ativa: TextureRect
var _img_errada_ativa: TextureRect

var indice_fase_atual: int = 0
var tempo_restante: float = 0.0
var fase_encerrada: bool = true
var _modo_em_pe: bool = false

var _historico_acertos: Array[int] = []
var _historico_totais: Array[int] = []

var _pontos_gabarito: Array[Vector2] = []
var _circulos_bandeja: Array[Panel] = []
var _circulos_colocados: Array[Panel] = []
var _circulo_arrastando: Panel = null
var _offset_arrasto: Vector2 = Vector2.ZERO

var _camada_ui: CanvasLayer
var _label_titulo_certa: Label
var _label_titulo_errada: Label
var _botao_enviar: Button
var _painel_resultado: PanelContainer
var _label_resultado: Label
var _btn_avancar: Button
var _btn_repetir: Button
var _btn_sair: Button
var _player_som: AudioStreamPlayer
var _player_musica: AudioStreamPlayer
var _tutorial_ativo: bool = false
var _camada_tutorial: CanvasLayer
var _pan_atual: Vector2 = Vector2.ZERO
var _pan_limite: Vector2 = Vector2.ZERO
var _zoom_atual: float = 1.0
var _painel_zoom: PanelContainer
var _toque_pan_indice: int = -1
var _toque_pan_anterior: Vector2 = Vector2.ZERO
var _indice_toque_circulo: int = -1

func _ready() -> void:
	_configurar_containers()
	
	if Engine.is_editor_hint():
		_atualizar_preview_editor()
		return

	if _em_dispositivo_de_toque():
		tamanho_fonte_hud = maxi(tamanho_fonte_hud, 26)
		zoom_maximo = maxf(zoom_maximo, 4.0)
		
	_player_som = AudioStreamPlayer.new()
	add_child(_player_som)

	if musica_fundo != null:
		_player_musica = AudioStreamPlayer.new()
		_player_musica.stream = musica_fundo
		_player_musica.volume_db = volume_musica_fundo_db
		add_child(_player_musica)
		_player_musica.finished.connect(_repetir_musica_fundo)
		_player_musica.play()

	_montar_fila_de_fases()
	_criar_ui_dinamica()
	_aplicar_zoom_minigame()
	if not get_viewport().size_changed.is_connected(_ao_redimensionar):
		get_viewport().size_changed.connect(_ao_redimensionar)
	
	await get_tree().process_frame
	_reiniciar_tudo()
	_mostrar_tutorial()

func _repetir_musica_fundo() -> void:
	if _player_musica != null and _player_musica.stream != null:
		_player_musica.play()


func _em_dispositivo_de_toque() -> bool:
	if OS.get_environment("FORCAR_CONTROLES") == "1":
		return true
	return (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)


func _input(event: InputEvent) -> void:
	# Pan por arrasto de um dedo (celular). Roda antes da GUI para não ser
	# bloqueado pelas imagens; ignoramos toques sobre círculos/botões.
	if fase_encerrada or _tutorial_ativo:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _zoom_atual <= 1.001:
				return
			if _ponto_sobre_circulo(event.position) or _ponto_sobre_controle(event.position):
				return
			_toque_pan_indice = event.index
			_toque_pan_anterior = event.position
			get_viewport().set_input_as_handled()
		elif event.index == _toque_pan_indice:
			_toque_pan_indice = -1
			get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag and event.index == _toque_pan_indice:
		_aplicar_pan(_pan_atual + event.relative)
		get_viewport().set_input_as_handled()


func _ponto_sobre_circulo(posicao: Vector2) -> bool:
	for circulo in _circulos_bandeja:
		if is_instance_valid(circulo) and circulo.get_global_rect().has_point(posicao):
			return true
	for circulo in _circulos_colocados:
		if is_instance_valid(circulo) and circulo.get_global_rect().has_point(posicao):
			return true
	return false


func _ponto_sobre_controle(posicao: Vector2) -> bool:
	var controles: Array[Control] = []
	if is_instance_valid(_painel_zoom) and _painel_zoom.visible:
		controles.append(_painel_zoom)
	if is_instance_valid(_botao_enviar) and _botao_enviar.visible:
		controles.append(_botao_enviar)
	if is_instance_valid(_painel_resultado) and _painel_resultado.visible:
		controles.append(_painel_resultado)
	for botao in [_btn_avancar, _btn_repetir, _btn_sair]:
		if is_instance_valid(botao) and botao.visible:
			controles.append(botao)
	for controle in controles:
		if controle.get_global_rect().has_point(posicao):
			return true
	return false

func _atualizar_preview_editor() -> void:
	if not is_inside_tree():
		return
	container_em_pe = get_node_or_null("ContainerEmPe")
	container_deitada = get_node_or_null("ContainerDeitada")
	
	_configurar_containers()
	_montar_fila_de_fases()
	
	if _fila_fases.is_empty():
		return
		
	var idx: int = clampi(fase_para_marcar_no_editor - 1, 0, _fila_fases.size() - 1)
	var dados: Dictionary = _fila_fases[idx]
	var eh_em_pe: bool = dados["em_pe"]
	
	if container_em_pe != null:
		container_em_pe.visible = eh_em_pe
	if container_deitada != null:
		container_deitada.visible = not eh_em_pe
		
	var cont: Container = container_em_pe if eh_em_pe else container_deitada
	if cont != null and cont.get_child_count() >= 2:
		var img_c: TextureRect = cont.get_child(0) as TextureRect
		var img_e: TextureRect = cont.get_child(1) as TextureRect
		if img_c != null:
			img_c.texture = dados["original"]
		if img_e != null:
			img_e.texture = dados["errada"]
			for filho in img_e.get_children():
				if filho.name.to_lower().begins_with("fase"):
					filho.visible = (filho.name.to_lower() == dados["pasta"])

func _configurar_containers() -> void:
	for cont in [container_em_pe, container_deitada]:
		if cont != null:
			cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			cont.offset_left = 10.0
			cont.offset_right = -95.0 if cont == container_em_pe else -10.0
			cont.offset_top = 75.0
			cont.offset_bottom = -85.0
			cont.add_theme_constant_override("separation", 170)
			
			for filho in cont.get_children():
				if filho is TextureRect:
					filho.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					filho.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					filho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					filho.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _montar_fila_de_fases() -> void:
	_fila_fases.clear()
	
	for i in range(deitadas_com_erros.size()):
		var orig: Texture2D = deitadas_originais[i] if i < deitadas_originais.size() else null
		_fila_fases.append({
			"em_pe": false,
			"pasta": "fase" + str(i + 1),
			"original": orig,
			"errada": deitadas_com_erros[i]
		})
		
	for i in range(em_pe_com_erros.size()):
		var orig: Texture2D = em_pe_originais[i] if i < em_pe_originais.size() else null
		_fila_fases.append({
			"em_pe": true,
			"pasta": "fase" + str(i + 1),
			"original": orig,
			"errada": em_pe_com_erros[i]
		})
func _reiniciar_tudo() -> void:
	_historico_acertos.clear()
	_historico_totais.clear()
	_iniciar_fase(0)

func _criar_ui_dinamica() -> void:
	_camada_ui = CanvasLayer.new()
	_camada_ui.layer = 10
	add_child(_camada_ui)
	
	_label_titulo_certa = _fabricar_titulo("CERTA", Color(0.2, 0.95, 0.35, 1.0))
	_camada_ui.add_child(_label_titulo_certa)
	
	_label_titulo_errada = _fabricar_titulo("ERRADA", Color(1.0, 0.3, 0.3, 1.0))
	_camada_ui.add_child(_label_titulo_errada)
	
	for lbl in [label_erros, label_tempo]:
		if lbl != null:
			if lbl.get_parent() != _camada_ui:
				lbl.reparent(_camada_ui)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.add_theme_font_size_override("font_size", tamanho_fonte_hud)
			lbl.add_theme_color_override("font_outline_color", Color.BLACK)
			lbl.add_theme_constant_override("outline_size", 4)
			if fonte_personalizada != null:
				lbl.add_theme_font_override("font", fonte_personalizada)
	
	_botao_enviar = Button.new()
	_botao_enviar.text = "ENVIAR RESPOSTAS"
	_botao_enviar.custom_minimum_size = Vector2(300, 64)
	_botao_enviar.add_theme_font_size_override("font_size", 24)
	if fonte_personalizada != null:
		_botao_enviar.add_theme_font_override("font", fonte_personalizada)
	_botao_enviar.visible = false
	_botao_enviar.pressed.connect(_ao_clicar_enviar)
	_camada_ui.add_child(_botao_enviar)
	
	_painel_resultado = PanelContainer.new()
	_painel_resultado.custom_minimum_size = Vector2(480, 240)
	_painel_resultado.visible = false
	
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.1, 0.12, 0.16, 0.94)
	estilo.border_color = Color(1.0, 0.85, 0.2, 1.0)
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(14)
	estilo.set_content_margin_all(24)
	_painel_resultado.add_theme_stylebox_override("panel", estilo)
	_camada_ui.add_child(_painel_resultado)
	
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 20)
	_painel_resultado.add_child(vbox)
	
	_label_resultado = Label.new()
	_label_resultado.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label_resultado.add_theme_font_size_override("font_size", 26 if _em_dispositivo_de_toque() else 22)
	if fonte_personalizada != null:
		_label_resultado.add_theme_font_override("font", fonte_personalizada)
	vbox.add_child(_label_resultado)
	
	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 15)
	vbox.add_child(hbox)
	
	_btn_avancar = Button.new()
	_btn_avancar.text = "Avançar"
	_btn_avancar.custom_minimum_size = Vector2(160, 58)
	_btn_avancar.add_theme_font_size_override("font_size", 22)
	_btn_avancar.pressed.connect(func():
		if indice_fase_atual + 1 >= _fila_fases.size():
			_exibir_resumo_final()
		else:
			_iniciar_fase(indice_fase_atual + 1)
	)
	hbox.add_child(_btn_avancar)
	
	_btn_repetir = Button.new()
	_btn_repetir.text = "Repetir"
	_btn_repetir.custom_minimum_size = Vector2(160, 58)
	_btn_repetir.add_theme_font_size_override("font_size", 22)
	_btn_repetir.pressed.connect(_ao_clicar_repetir)
	hbox.add_child(_btn_repetir)
	
	_btn_sair = Button.new()
	_btn_sair.text = "Sair"
	_btn_sair.custom_minimum_size = Vector2(160, 58)
	_btn_sair.add_theme_font_size_override("font_size", 22)
	_btn_sair.pressed.connect(_ao_clicar_sair)
	hbox.add_child(_btn_sair)
	
	_criar_controles_zoom()

func _criar_controles_zoom() -> void:
	if not mostrar_controles_zoom:
		return
	
	_painel_zoom = PanelContainer.new()
	_painel_zoom.name = "PainelZoom"
	_painel_zoom.anchor_left = 1.0
	_painel_zoom.anchor_right = 1.0
	_painel_zoom.anchor_top = 0.0
	_painel_zoom.anchor_bottom = 0.0
	_painel_zoom.offset_left = -252.0
	_painel_zoom.offset_right = -16.0
	_painel_zoom.offset_top = 10.0
	_painel_zoom.offset_bottom = 80.0
	_painel_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.09, 0.12, 0.88)
	estilo.border_color = Color(1, 1, 1, 0.18)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(6)
	_painel_zoom.add_theme_stylebox_override("panel", estilo)
	_camada_ui.add_child(_painel_zoom)
	
	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	_painel_zoom.add_child(hbox)
	
	var lupa := Control.new()
	lupa.name = "IconeLupa"
	lupa.custom_minimum_size = Vector2(36, 36)
	lupa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lupa.draw.connect(_desenhar_icone_lupa.bind(lupa))
	hbox.add_child(lupa)
	
	var btn_menos := _fabricar_botao_zoom("-", "Afastar")
	btn_menos.name = "BotaoZoomMenos"
	btn_menos.pressed.connect(func(): _definir_zoom(_zoom_atual - zoom_passo))
	hbox.add_child(btn_menos)
	
	var btn_mais := _fabricar_botao_zoom("+", "Aproximar")
	btn_mais.name = "BotaoZoomMais"
	btn_mais.pressed.connect(func(): _definir_zoom(_zoom_atual + zoom_passo))
	hbox.add_child(btn_mais)

func _fabricar_botao_zoom(texto: String, dica: String) -> Button:
	var botao := Button.new()
	botao.text = texto
	botao.tooltip_text = dica
	botao.focus_mode = Control.FOCUS_NONE
	botao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	botao.custom_minimum_size = Vector2(56, 56)
	botao.add_theme_font_size_override("font_size", 30)
	botao.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	botao.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1.0))
	botao.add_theme_color_override("font_pressed_color", Color(0.8, 0.9, 1.0, 1.0))
	if fonte_personalizada != null:
		botao.add_theme_font_override("font", fonte_personalizada)
	
	for estado in ["normal", "hover", "pressed", "focus"]:
		var fundo := StyleBoxFlat.new()
		fundo.set_corner_radius_all(10)
		match estado:
			"normal":
				fundo.bg_color = Color(1, 1, 1, 0.10)
			"hover":
				fundo.bg_color = Color(1, 1, 1, 0.22)
			"pressed":
				fundo.bg_color = Color(0.35, 0.6, 1.0, 0.45)
			_:
				fundo.bg_color = Color(0, 0, 0, 0)
		botao.add_theme_stylebox_override(estado, fundo)
	return botao

func _desenhar_icone_lupa(lupa: Control) -> void:
	var cor := Color(0.96, 0.96, 0.96, 1.0)
	var centro := Vector2(15, 15)
	lupa.draw_arc(centro, 8.5, 0.0, TAU, 40, cor, 3.0, true)
	lupa.draw_line(Vector2(21.5, 21.5), Vector2(30, 30), cor, 3.5, true)

func _fabricar_titulo(texto: String, cor: Color) -> Label:
	var lbl := Label.new()
	lbl.text = texto
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", cor)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	if fonte_personalizada != null:
		lbl.add_theme_font_override("font", fonte_personalizada)
	return lbl

func _iniciar_fase(indice: int) -> void:
	if _fila_fases.is_empty():
		return
		
	indice_fase_atual = indice
	fase_encerrada = false
	tempo_restante = tempo_por_imagem
	_botao_enviar.visible = false
	_painel_resultado.visible = false
	
	_limpar_elementos()
	_aplicar_pan(Vector2.ZERO)
	
	var dados_fase: Dictionary = _fila_fases[indice]
	_modo_em_pe = dados_fase["em_pe"]
	
	container_em_pe.visible = _modo_em_pe
	container_deitada.visible = not _modo_em_pe
	
	var container_ativo: Container = container_em_pe if _modo_em_pe else container_deitada
	_img_certa_ativa = container_ativo.get_child(0) as TextureRect
	_img_errada_ativa = container_ativo.get_child(1) as TextureRect
	
	_img_certa_ativa.texture = dados_fase["original"]
	_img_errada_ativa.texture = dados_fase["errada"]
		
	await get_tree().process_frame
	_posicionar_titulos_imagens()
	_carregar_gabarito_fase(dados_fase["pasta"])
	_criar_circulos_bandeja()
	_atualizar_hud()

func _posicionar_titulos_imagens() -> void:
	var r_certa := Rect2()
	var r_errada := Rect2()
	
	if _img_certa_ativa != null:
		r_certa = _obter_retangulo_real_desenho(_img_certa_ativa)
		_label_titulo_certa.size = Vector2(r_certa.size.x, 36)
		_label_titulo_certa.position = Vector2(r_certa.position.x, maxf(42.0, r_certa.position.y - 38.0))
		
	if _img_errada_ativa != null:
		r_errada = _obter_retangulo_real_desenho(_img_errada_ativa)
		_label_titulo_errada.size = Vector2(r_errada.size.x, 36)
		_label_titulo_errada.position = Vector2(r_errada.position.x, maxf(42.0, r_errada.position.y - 38.0))
		
	if r_certa.size.x > 0 and r_errada.size.x > 0:
		var centro_x: float = (r_certa.end.x + r_errada.position.x) * 0.5
		var centro_y: float = (r_certa.position.y + r_certa.end.y) * 0.5
		var largura_caixa: float = 160.0
		
		if label_tempo != null:
			label_tempo.size = Vector2(largura_caixa, 65)
			label_tempo.position = Vector2(centro_x - (largura_caixa * 0.5), centro_y - 70.0)
		if label_erros != null:
			label_erros.size = Vector2(largura_caixa, 75)
			label_erros.position = Vector2(centro_x - (largura_caixa * 0.5), centro_y + 5.0)
func _limpar_elementos() -> void:
	_circulo_arrastando = null
	_indice_toque_circulo = -1
	_toque_pan_indice = -1
	for c in _circulos_bandeja:
		if is_instance_valid(c): c.queue_free()
	_circulos_bandeja.clear()
	_circulos_colocados.clear()

func _carregar_gabarito_fase(nome_pasta: String) -> void:
	_pontos_gabarito.clear()
	var alvo_lower: String = nome_pasta.to_lower()
	var container_pontos: Node = null
	
	for filho in _img_errada_ativa.get_children():
		if filho.name.to_lower().begins_with("fase"):
			var eh_atual: bool = (filho.name.to_lower() == alvo_lower)
			if "visible" in filho:
				filho.visible = eh_atual
			if eh_atual:
				container_pontos = filho
				
	if container_pontos == null:
		container_pontos = _img_errada_ativa
		
	# Os marcadores foram posicionados no editor sobre a imagem no layout de
	# referencia (1920x1080). Normalizamos por esse layout, e nao pelo layout
	# atual da janela, para o ponto certo continuar certo em qualquer aspecto.
	var rect_ref: Rect2 = _obter_retangulo_desenho_referencia()
	if rect_ref.size.x <= 0.0 or rect_ref.size.y <= 0.0:
		return
	var base_pai := Vector2.ZERO
	if container_pontos != _img_errada_ativa and container_pontos is Control:
		base_pai = (container_pontos as Control).position
	for ponto in container_pontos.get_children():
		if ponto is Node2D or ponto is Control:
			var pos_local: Vector2 = ponto.position + base_pai
			_pontos_gabarito.append((pos_local - rect_ref.position) / rect_ref.size)

func _obter_retangulo_desenho_referencia() -> Rect2:
	if _img_errada_ativa == null or _img_errada_ativa.texture == null:
		return Rect2()
	var container_ativo: Container = container_em_pe if _modo_em_pe else container_deitada
	if container_ativo == null:
		return Rect2()
	
	# Reproduz o layout do container na resolucao em que os marcadores foram
	# desenhados no editor (por padrao 1920x1080).
	var ref: Vector2 = resolucao_referencia_gabarito
	var area := Rect2(
		Vector2(container_ativo.offset_left, container_ativo.offset_top),
		Vector2(
			ref.x + container_ativo.offset_right - container_ativo.offset_left,
			ref.y + container_ativo.offset_bottom - container_ativo.offset_top
		)
	)
	var separacao: float = float(container_ativo.get_theme_constant("separation"))
	var qtd: int = 0
	for filho in container_ativo.get_children():
		if filho is TextureRect:
			qtd += 1
	qtd = maxi(1, qtd)
	var tamanho_celula := Vector2((area.size.x - separacao * float(qtd - 1)) / float(qtd), area.size.y)
	
	var tex_size: Vector2 = _img_errada_ativa.texture.get_size()
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return Rect2()
	var escala: float = minf(tamanho_celula.x / tex_size.x, tamanho_celula.y / tex_size.y)
	var tam_real: Vector2 = tex_size * escala
	var offset: Vector2 = (tamanho_celula - tam_real) * 0.5
	return Rect2(offset, tam_real)

func _obter_retangulo_real_desenho(tex_rect: TextureRect) -> Rect2:
	if tex_rect == null:
		return Rect2()
	var xform: Transform2D = tex_rect.get_global_transform()
	var rect_box := Rect2(xform.origin, tex_rect.size * xform.get_scale())
	if tex_rect.texture == null:
		return rect_box
	var tex_size: Vector2 = tex_rect.texture.get_size()
	if tex_size.x <= 0 or tex_size.y <= 0:
		return rect_box
	var escala: float = minf(rect_box.size.x / tex_size.x, rect_box.size.y / tex_size.y)
	var tam_real: Vector2 = tex_size * escala
	var offset: Vector2 = (rect_box.size - tam_real) * 0.5
	return Rect2(rect_box.position + offset, tam_real)

func _criar_circulos_bandeja() -> void:
	var qtd: int = max(1, _pontos_gabarito.size())
	var tela: Vector2 = get_viewport_rect().size
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	
	var espacamento_horiz: float = 64.0
	var espacamento_vert: float = espacamento_vertical_em_pe
	var total_span_horiz: float = (qtd - 1) * espacamento_horiz
	var total_span_vert: float = (qtd - 1) * espacamento_vert

	for i in range(qtd):
		var circulo := _fabricar_circulo(Color(1.0, 0.85, 0.1, 1.0), Color(1.0, 0.85, 0.1, 0.25))
		var pos_ini := Vector2.ZERO
		
		if _modo_em_pe:
			var pos_x: float = minf(tela.x - (raio_circulo * 2.0) - 15.0, rect_errada.end.x + margem_lateral_em_pe)
			var inicio_y: float = rect_errada.position.y + (rect_errada.size.y - total_span_vert) * 0.5 - raio_circulo
			pos_ini = Vector2(pos_x, inicio_y + (i * espacamento_vert))
		else:
			var inicio_x: float = (tela.x - total_span_horiz) * 0.5 - raio_circulo
			pos_ini = Vector2(inicio_x + (i * espacamento_horiz), tela.y - 75.0)
			
		circulo.position = pos_ini
		circulo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		circulo.set_meta("pos_inicial", pos_ini)
		circulo.set_meta("colocado", false)
		circulo.set_meta("pos_norm", Vector2(-1, -1))
		
		circulo.gui_input.connect(_ao_interagir_circulo.bind(circulo))
		_camada_ui.add_child(circulo)
		_circulos_bandeja.append(circulo)

func _fabricar_circulo(cor_borda: Color, cor_fundo: Color) -> Panel:
	var painel := Panel.new()
	painel.size = Vector2(raio_circulo * 2.0, raio_circulo * 2.0)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(4)
	estilo.set_corner_radius_all(int(raio_circulo))
	painel.add_theme_stylebox_override("panel", estilo)
	return painel

func _ao_interagir_circulo(event: InputEvent, circulo: Panel) -> void:
	if fase_encerrada or _tutorial_ativo:
		return

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			# Se um dedo ja esta arrastando, ignora o mouse emulado do toque.
			if _indice_toque_circulo >= 0:
				return
			_iniciar_arrasto_circulo(circulo, get_global_mouse_position(), -1)
		elif _circulo_arrastando == circulo and _indice_toque_circulo == -1:
			_finalizar_arrasto_circulo(circulo)
		return

	if event is InputEventScreenTouch:
		var pos_global: Vector2 = circulo.get_global_transform_with_canvas() * event.position
		if event.pressed:
			if _circulo_arrastando == null:
				_iniciar_arrasto_circulo(circulo, pos_global, event.index)
			elif _circulo_arrastando == circulo and _indice_toque_circulo == -1:
				# O mouse emulado pode chegar antes do toque; assume o arrasto.
				_indice_toque_circulo = event.index
				_offset_arrasto = pos_global - circulo.global_position
		elif _circulo_arrastando == circulo and event.index == _indice_toque_circulo:
			_finalizar_arrasto_circulo(circulo)
		return

	if event is InputEventScreenDrag and _circulo_arrastando == circulo and event.index == _indice_toque_circulo:
		var pos_global_drag: Vector2 = circulo.get_global_transform_with_canvas() * event.position
		_circulo_arrastando.global_position = pos_global_drag - _offset_arrasto


func _iniciar_arrasto_circulo(circulo: Panel, pos_global: Vector2, indice_toque: int) -> void:
	_circulo_arrastando = circulo
	_indice_toque_circulo = indice_toque
	_offset_arrasto = pos_global - circulo.global_position
	circulo.z_index = 30
	if circulo in _circulos_colocados:
		_circulos_colocados.erase(circulo)
		circulo.set_meta("colocado", false)
		circulo.set_meta("pos_norm", Vector2(-1, -1))
		_atualizar_cor_circulo(circulo, Color(1.0, 0.85, 0.1, 1.0), Color(1.0, 0.85, 0.1, 0.25))
		_atualizar_hud()
		_botao_enviar.visible = false


func _finalizar_arrasto_circulo(circulo: Panel) -> void:
	circulo.z_index = 10
	_circulo_arrastando = null
	_indice_toque_circulo = -1
	_atualizar_posicao_circulo(circulo)

func _atualizar_posicao_circulo(circulo: Panel) -> void:
	var centro: Vector2 = circulo.global_position + Vector2(raio_circulo, raio_circulo)
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	
	if rect_errada.has_point(centro):
		circulo.set_meta("colocado", true)
		circulo.set_meta("pos_norm", (centro - rect_errada.position) / rect_errada.size)
		_atualizar_cor_circulo(circulo, Color(0.2, 0.7, 1.0, 1.0), Color(0.2, 0.7, 1.0, 0.25))
		if not (circulo in _circulos_colocados):
			_circulos_colocados.append(circulo)
		_tocar_som(som_colocar)
	else:
		circulo.set_meta("colocado", false)
		circulo.set_meta("pos_norm", Vector2(-1, -1))
		_circulos_colocados.erase(circulo)
		_atualizar_cor_circulo(circulo, Color(1.0, 0.85, 0.1, 1.0), Color(1.0, 0.85, 0.1, 0.25))
		var tween := create_tween()
		tween.tween_property(circulo, "position", circulo.get_meta("pos_inicial"), 0.2)
		
	_atualizar_hud()
	
	if _circulos_colocados.size() >= _pontos_gabarito.size():
		_reposicionar_ui_dinamica()
		_botao_enviar.visible = true
	else:
		_botao_enviar.visible = false

func _ao_clicar_enviar() -> void:
	if fase_encerrada or _tutorial_ativo:
		return
	fase_encerrada = true
	_botao_enviar.visible = false
	
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	var pontos_usados: Array[int] = []
	var acertos_na_imagem: int = 0
	
	for circulo in _circulos_colocados:
		var centro: Vector2 = circulo.global_position + Vector2(raio_circulo, raio_circulo)
		var acertou: bool = false
		
		for i in range(_pontos_gabarito.size()):
			if i in pontos_usados:
				continue
			var pos_gabarito: Vector2 = rect_errada.position + (_pontos_gabarito[i] * rect_errada.size)
			if centro.distance_to(pos_gabarito) <= distancia_acerto:
				acertou = true
				pontos_usados.append(i)
				break
				
		if acertou:
			acertos_na_imagem += 1
			_atualizar_cor_circulo(circulo, Color(0.1, 0.9, 0.2, 1.0), Color(0.1, 0.9, 0.2, 0.3))
		else:
			_atualizar_cor_circulo(circulo, Color(0.95, 0.15, 0.15, 1.0), Color(0.95, 0.15, 0.15, 0.3))
			
	var total_img: int = _pontos_gabarito.size()
	var erros_img: int = total_img - acertos_na_imagem
	var acertou_tudo: bool = (acertos_na_imagem == total_img)
	
	if _historico_acertos.size() <= indice_fase_atual:
		_historico_acertos.append(acertos_na_imagem)
		_historico_totais.append(total_img)
	else:
		_historico_acertos[indice_fase_atual] = acertos_na_imagem
		_historico_totais[indice_fase_atual] = total_img
		
	_tocar_som(som_acerto if acertos_na_imagem > 5 else som_erro)
	await get_tree().create_timer(1.2).timeout
	
	var eh_ultima: bool = (indice_fase_atual + 1) >= _fila_fases.size()
	if acertou_tudo and eh_ultima:
		_exibir_resumo_final()
	else:
		_exibir_opcoes_fase(acertou_tudo, acertos_na_imagem, erros_img)

func _exibir_opcoes_fase(acertou_tudo: bool, acertos: int, erros: int) -> void:
	# Permite avançar para a próxima imagem mesmo sem acertar todos
	_btn_avancar.visible = true
	_btn_repetir.text = "Repetir"
	_btn_repetir.visible = true
	_btn_sair.visible = true
	
	if acertou_tudo:
		_label_resultado.text = "PARABÉNS! VOCÊ ACERTOU TODOS OS %d ERROS!" % acertos
	else:
		_label_resultado.text = "VOCÊ ACERTOU %d E ERROU %d!\nVocê pode avançar para a próxima imagem." % [acertos, erros]
	_centralizar_painel_resultado()

func _exibir_resumo_final() -> void:
	var soma_acertos: int = 0
	var soma_totais: int = 0
	for i in range(_historico_acertos.size()):
		soma_acertos += _historico_acertos[i]
		soma_totais += _historico_totais[i]
		
	var porcentagem: float = (float(soma_acertos) / float(max(1, soma_totais))) * 100.0
	_btn_avancar.visible = false
	_btn_repetir.text = "Repetir Tudo"
	_btn_repetir.visible = true
	_btn_sair.visible = true
	
	_label_resultado.text = "MINIGAME CONCLUÍDO!\n\nTotal de Acertos: %d de %d\nAproveitamento: %.0f%%" % [
		soma_acertos, soma_totais, porcentagem
	]
	Jogo.marcar_gatilho_concluido("minigame_7erros")
	_centralizar_painel_resultado()

func _centralizar_painel_resultado() -> void:
	_painel_resultado.visible = true
	await get_tree().process_frame
	if not is_instance_valid(_painel_resultado):
		return
	var tela: Vector2 = get_viewport_rect().size
	var tam: Vector2 = _painel_resultado.size
	if tam.x <= 0.0 or tam.y <= 0.0:
		tam = _painel_resultado.get_combined_minimum_size()
	var margem := Vector2(8.0, 8.0)
	var max_pos := (tela - tam - margem).max(margem)
	_painel_resultado.position = ((tela - tam) * 0.5).clamp(margem, max_pos)


func _reposicionar_ui_dinamica() -> void:
	var tela: Vector2 = get_viewport_rect().size
	if is_instance_valid(_botao_enviar):
		var tamanho_botao: Vector2 = _botao_enviar.size
		if tamanho_botao.x <= 0.0:
			tamanho_botao = _botao_enviar.get_combined_minimum_size()
		_botao_enviar.position = Vector2((tela.x - tamanho_botao.x) * 0.5, tela.y - 96.0)
	if is_instance_valid(_painel_resultado) and _painel_resultado.visible:
		var tam: Vector2 = _painel_resultado.size
		if tam.x <= 0.0 or tam.y <= 0.0:
			tam = _painel_resultado.get_combined_minimum_size()
		var margem := Vector2(8.0, 8.0)
		var max_pos := (tela - tam - margem).max(margem)
		_painel_resultado.position = ((tela - tam) * 0.5).clamp(margem, max_pos)

func _ao_clicar_repetir() -> void:
	if _btn_repetir.text == "Repetir Tudo":
		_reiniciar_tudo()
	else:
		_iniciar_fase(indice_fase_atual)

func _ao_clicar_sair() -> void:
	Jogo.marcar_gatilho_concluido("minigame_7erros")
	if Jogo.gatilho_foi_concluido("minigame_7erros") and Jogo.gatilho_foi_concluido("minigame_separacao"):
		Jogo.tocar_sequencia_final = true
	if cena_mundo_principal != "" and ResourceLoader.exists(cena_mundo_principal):
		await Jogo.trocar_cena(cena_mundo_principal, false)

func _process(delta: float) -> void:
	if Engine.is_editor_hint() or fase_encerrada or _tutorial_ativo:
		return
	_atualizar_pan_teclado(delta)
	if _circulo_arrastando != null and _indice_toque_circulo == -1:
		_circulo_arrastando.global_position = get_global_mouse_position() - _offset_arrasto
	tempo_restante -= delta
	if tempo_restante <= 0.0:
		tempo_restante = 0.0
		_ao_clicar_enviar()
	_atualizar_hud()

func _atualizar_cor_circulo(circulo: Panel, cor_borda: Color, cor_fundo: Color) -> void:
	var estilo: StyleBoxFlat = circulo.get_theme_stylebox("panel").duplicate()
	estilo.border_color = cor_borda
	estilo.bg_color = cor_fundo
	circulo.add_theme_stylebox_override("panel", estilo)

func _atualizar_hud() -> void:
	var total_fases: int = max(1, _fila_fases.size())
	if label_erros != null:
		label_erros.text = "Fase %d/%d\nMarcados: %d/%d" % [
			indice_fase_atual + 1, total_fases, _circulos_colocados.size(), _pontos_gabarito.size()
		]
	if label_tempo != null:
		var seg_totais: int = int(tempo_restante)
		var min_rest: int = int(seg_totais / 60.0)
		var seg_rest: int = seg_totais % 60
		label_tempo.text = "Tempo\n%02d:%02d" % [min_rest, seg_rest]

func _tocar_som(audio: AudioStream) -> void:
	if audio != null and _player_som != null:
		_player_som.stream = audio
		_player_som.play()


func _aplicar_zoom_minigame() -> void:
	_definir_zoom(zoom_minigame.x)

func _definir_zoom(novo_zoom: float) -> void:
	var minimo: float = maxf(1.0, minf(zoom_minimo, zoom_maximo))
	var maximo: float = maxf(minimo, zoom_maximo)
	_zoom_atual = clampf(novo_zoom, minimo, maximo)
	
	var tela: Vector2 = get_viewport_rect().size
	# Escala a raiz em torno do centro da tela: a UI em CanvasLayer continua
	# em coordenadas de tela e o pan move apenas o conteudo ampliado.
	pivot_offset = tela * 0.5
	scale = Vector2(_zoom_atual, _zoom_atual)
	_pan_limite = tela * (Vector2(_zoom_atual, _zoom_atual) - Vector2.ONE) * 0.5
	_pan_atual = Vector2(
		clampf(_pan_atual.x, -_pan_limite.x, _pan_limite.x),
		clampf(_pan_atual.y, -_pan_limite.y, _pan_limite.y)
	)
	position = _pan_atual
	
	if _img_errada_ativa != null and is_instance_valid(_img_errada_ativa):
		_reposicionar_circulos_colocados()
		if not _tutorial_ativo:
			_posicionar_titulos_imagens()

func _ao_redimensionar() -> void:
	if Engine.is_editor_hint():
		return
	_definir_zoom(_zoom_atual)
	_reposicionar_ui_dinamica()

func _reposicionar_circulos_colocados() -> void:
	if _img_errada_ativa == null or not is_instance_valid(_img_errada_ativa):
		return
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	if rect_errada.size.x <= 0.0 or rect_errada.size.y <= 0.0:
		return
	for circulo in _circulos_bandeja:
		if not is_instance_valid(circulo) or circulo == _circulo_arrastando:
			continue
		if not circulo.get_meta("colocado", false):
			continue
		var pos_norm: Vector2 = circulo.get_meta("pos_norm", Vector2(-1, -1))
		if pos_norm.x < 0.0 or pos_norm.y < 0.0:
			continue
		circulo.global_position = rect_errada.position + pos_norm * rect_errada.size - Vector2(raio_circulo, raio_circulo)


func _atualizar_pan_teclado(delta: float) -> void:
	if not pan_com_teclado or _pan_limite == Vector2.ZERO:
		return
	var direcao := Vector2.ZERO
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		direcao.x -= 1.0
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		direcao.x += 1.0
	if Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W):
		direcao.y -= 1.0
	if Input.is_action_pressed("ui_down") or Input.is_physical_key_pressed(KEY_S):
		direcao.y += 1.0
	if direcao == Vector2.ZERO:
		return
	_aplicar_pan(_pan_atual + direcao.normalized() * velocidade_pan * delta)


func _aplicar_pan(novo_pan: Vector2) -> void:
	var alvo := Vector2(
		clampf(novo_pan.x, -_pan_limite.x, _pan_limite.x),
		clampf(novo_pan.y, -_pan_limite.y, _pan_limite.y)
	)
	var delta_pan: Vector2 = alvo - _pan_atual
	if delta_pan == Vector2.ZERO:
		return
	_pan_atual = alvo
	position = _pan_atual
	# Circulos ja marcados acompanham a imagem; os da bandeja ficam parados.
	_reposicionar_circulos_colocados()
	if not _tutorial_ativo:
		_posicionar_titulos_imagens()


func _mostrar_tutorial() -> void:
	if texto_tutorial.strip_edges().is_empty() and imagem_tutorial == null:
		return
	_tutorial_ativo = true
	fase_encerrada = true
	_camada_tutorial = CanvasLayer.new()
	_camada_tutorial.name = "CamadaTutorial"
	_camada_tutorial.layer = 200
	add_child(_camada_tutorial)

	var overlay := ColorRect.new()
	overlay.name = "Overlay"
	overlay.color = Color(0.0, 0.0, 0.0, 0.72)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camada_tutorial.add_child(overlay)

	var painel := PanelContainer.new()
	painel.anchor_left = 0.5
	painel.anchor_right = 0.5
	painel.anchor_top = 0.5
	painel.anchor_bottom = 0.5
	painel.offset_left = -420
	painel.offset_right = 420
	painel.offset_top = -260
	painel.offset_bottom = 260
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.12, 0.12, 0.14, 0.96)
	estilo.border_color = Color(1, 1, 1, 0.2)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(20)
	painel.add_theme_stylebox_override("panel", estilo)
	_camada_tutorial.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "COMO JOGAR"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 36)
	titulo.add_theme_color_override("font_color", Color.WHITE)
	if fonte_personalizada != null:
		titulo.add_theme_font_override("font", fonte_personalizada)
	vbox.add_child(titulo)

	if imagem_tutorial != null:
		var img := TextureRect.new()
		img.texture = imagem_tutorial
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(0, 170)
		img.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(img)

	var lbl := Label.new()
	lbl.text = texto_tutorial_toque if _em_dispositivo_de_toque() else texto_tutorial
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 28 if _em_dispositivo_de_toque() else 24)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	if fonte_personalizada != null:
		lbl.add_theme_font_override("font", fonte_personalizada)
	vbox.add_child(lbl)

	var dica := Label.new()
	dica.text = "Toque em CONTINUAR ou na tela" if _em_dispositivo_de_toque() else "Clique em CONTINUAR, na tela ou pressione ENTER"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 24 if _em_dispositivo_de_toque() else 18)
	dica.add_theme_color_override("font_color", Color(0.9, 0.9, 0.6, 1))
	vbox.add_child(dica)

	var btn_continuar := Button.new()
	btn_continuar.name = "BotaoContinuarTutorial"
	btn_continuar.text = "CONTINUAR"
	btn_continuar.custom_minimum_size = Vector2(300, 64)
	btn_continuar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_continuar.add_theme_font_size_override("font_size", 28)
	if fonte_personalizada != null:
		btn_continuar.add_theme_font_override("font", fonte_personalizada)
	btn_continuar.pressed.connect(_fechar_tutorial)
	vbox.add_child(btn_continuar)

	await get_tree().process_frame
	if not is_instance_valid(painel):
		return
	var tela: Vector2 = get_viewport_rect().size
	var margem: Vector2 = Vector2(40.0, 40.0)
	var tamanho_max: Vector2 = tela - margem
	var tamanho: Vector2 = painel.get_combined_minimum_size()
	tamanho.x = clampf(tamanho.x, 0.0, tamanho_max.x)
	tamanho.y = clampf(tamanho.y, 0.0, tamanho_max.y)
	painel.offset_left = -tamanho.x * 0.5
	painel.offset_right = tamanho.x * 0.5
	painel.offset_top = -tamanho.y * 0.5
	painel.offset_bottom = tamanho.y * 0.5

	overlay.gui_input.connect(_on_tutorial_input)


func _on_tutorial_input(event: InputEvent) -> void:
	if not _tutorial_ativo:
		return
	var fechar := false
	if event is InputEventMouseButton and event.pressed:
		fechar = true
	if event is InputEventScreenTouch and event.pressed:
		fechar = true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			fechar = true
	if fechar:
		_fechar_tutorial()


func _fechar_tutorial() -> void:
	_tutorial_ativo = false
	if is_instance_valid(_camada_tutorial):
		_camada_tutorial.queue_free()
	fase_encerrada = false
