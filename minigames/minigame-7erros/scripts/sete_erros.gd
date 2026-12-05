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
@export var raio_circulo: float = 18.0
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
@export var zoom_minigame: Vector2 = Vector2(1.0, 1.0)
@export_range(0.0, 4000.0, 10.0) var velocidade_pan: float = 600.0
@export var pan_com_teclado: bool = true
@export_multiline var texto_tutorial: String = "Encontre as 7 diferenças entre as imagens.\nArraste os círculos e coloque na imagem da direita para marcar os erros.\nUse as setas ou WASD para mover a imagem ampliada.\nUse a lupa (+ / -) para ajustar o zoom.\nQuando terminar, clique em ENVIAR RESPOSTAS."
@export_multiline var texto_tutorial_toque: String = "Encontre as 7 diferenças entre as imagens.\nArraste os círculos com o dedo e coloque na imagem da direita para marcar os erros.\nArraste a imagem com um dedo para navegar.\nUse a lupa (+ / -) para dar zoom (você pode aproximar mais no celular).\nQuando terminar, toque em ENVIAR RESPOSTAS."
@export var imagem_tutorial: Texture2D
## Quando true, o tutorial não é mostrado ao iniciar (opção "Não mostrar novamente").
## Persistir em UserData / save game se desejado entre sessões.
@export var tutorial_nao_mostrar_novamente: bool = false

@export_group("Zoom Manual")
@export_range(1.0, 4.0, 0.01) var zoom_minimo: float = 1.0
@export_range(1.0, 4.0, 0.01) var zoom_maximo: float = 2.5
@export_range(0.01, 1.0, 0.01) var zoom_passo: float = 0.15
@export var mostrar_controles_zoom: bool = true

@export_group("Layout Adaptativo")
## Altura reservada no topo para o HUD (tempo, erros, progresso e títulos).
@export_range(72.0, 200.0, 4.0) var altura_hud: float = 76.0
## Altura reservada na base para a bandeja de círculos e os botões de ação.
@export_range(140.0, 280.0, 4.0) var altura_barra_inferior: float = 144.0

const PADDING_BORDA: float = 4.0
const ESPACO_BANDEJA_BOTOES: float = 10.0
const ALTURA_BOTOES: float = 72.0
const LARGURA_BANDEJA_MAXIMA: float = 720.0
const LARGURA_ENVIAR: float = 300.0
const LARGURA_DICA: float = 150.0
const ALTURA_DICA: float = 56.0

# Toque: alvo maior e limiares de feedback durante o arrasto.
const RAIO_TOQUE: float = 38.0
# PC: teto para o círculo não crescer demais; no toque o alvo continua maior.
const RAIO_MAX_PC: float = 22.0
const FATOR_LIMIAR_QUENTE: float = 2.5
const FATOR_LIMIAR_CIANO: float = 0.75

# Layout no qual os marcadores foram desenhados no editor. Mantido fixo para
# que a mudanca do layout em execucao nao desloque o gabarito das fases.
const REF_OFFSET_ESQ: float = 10.0
const REF_OFFSET_TOPO: float = 75.0
const REF_OFFSET_DIR: float = -95.0
const REF_OFFSET_BAIXO: float = -85.0
const REF_SEPARACAO: float = 110.0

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
var _btn_dica: Button
var _painel_resultado: PanelContainer
var _label_resultado: Label
var _btn_avancar: Button
var _btn_repetir: Button
var _btn_pular: Button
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
var _indice_toque_circulo: int = -1

# Raio realmente usado pelos círculos (maior em telas de toque).
var _raio_efetivo: float = 24.0

# Pinch: indice do dedo -> posicao na tela, e referencia de distancia/zoom.
var _toques_pinch: Dictionary = {}
var _pinch_distancia_inicial: float = 0.0
var _pinch_zoom_inicial: float = 1.0

# Estado do layout adaptativo (safe area, orientacao e containers auxiliares).
var _margens_seguras: Vector4 = Vector4.ZERO
var _retrato_ativo: bool = false
var _containers_verticais: Dictionary = {}
var _containers_prontos: bool = false
var _icone_lupa: Control
var _botoes_zoom: Array[Button] = []

# Controles de UX novos
var _tween_enviar: Tween = null
var _acumulador_flash_tempo: float = 0.0
var _aviso_30s_ativo: bool = false

func _ready() -> void:
	_configurar_containers()
	_sincronizar_raio_efetivo()
	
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
	if not tutorial_nao_mostrar_novamente:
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


# No toque o alvo e maior (38 px), mas nunca maior que o espaco vertical
# livre da bandeja para acomodar todas as linhas de círculos.
func _sincronizar_raio_efetivo() -> void:
	var desejado: float = raio_circulo
	if _em_dispositivo_de_toque():
		desejado = maxf(raio_circulo, RAIO_TOQUE)
	else:
		desejado = minf(desejado, RAIO_MAX_PC)
	var tamanho: Vector2 = get_viewport_rect().size
	if tamanho.x <= 0.0 or tamanho.y <= 0.0:
		_raio_efetivo = desejado
		return
	# Em tela estreita os botoes encolhem, liberando espaco para a bandeja.
	var estreita: bool = _dica_empilhada(tamanho.x)
	var piso: float = 12.0 if estreita else raio_circulo
	var fundo: float = tamanho.y - _margens_seguras.w - PADDING_BORDA - ALTURA_BOTOES - ESPACO_BANDEJA_BOTOES
	var topo_imagens: float = _calcular_area_imagens(tamanho, _margens_seguras, _retrato_ativo).end.y
	var disponivel: float = maxf(0.0, fundo - topo_imagens)
	var qtd: int = maxi(1, maxi(_pontos_gabarito.size(), _circulos_bandeja.size()))
	var raio: float = desejado
	while raio > piso + 0.5:
		var diametro: float = raio * 2.0
		var passo_h: float = maxf(diametro + 8.0, 64.0)
		var passo_v: float = maxf(diametro + 4.0, espacamento_vertical_em_pe)
		var largura: float = minf(
			tamanho.x - _margens_seguras.x - _margens_seguras.z - PADDING_BORDA * 2.0,
			LARGURA_BANDEJA_MAXIMA
		)
		var extra: float = margem_lateral_em_pe if _modo_em_pe else 0.0
		largura = maxf(diametro, largura - extra * 2.0)
		var por_linha: int = maxi(1, int(floorf((largura - diametro) / passo_h)) + 1)
		var linhas: int = maxi(1, int(ceilf(float(qtd) / float(por_linha))))
		var necessario: float = diametro + float(linhas - 1) * passo_v
		if necessario <= disponivel:
			break
		raio -= 2.0
	_raio_efetivo = maxf(piso, raio)


func _input(event: InputEvent) -> void:
	if fase_encerrada or _tutorial_ativo:
		return

	# Roda do mouse ajusta o zoom progressivamente a partir do nivel atual.
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_definir_zoom(_zoom_atual + zoom_passo)
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_definir_zoom(_zoom_atual - zoom_passo)
			get_viewport().set_input_as_handled()
			return

	# Duplo clique em area vazia restaura pan e zoom iniciais.
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
			and event.double_click):
		if not _ponto_sobre_circulo(event.position) and not _ponto_sobre_controle(event.position):
			_aplicar_pan(Vector2.ZERO)
			_definir_zoom(zoom_minigame.x)
			get_viewport().set_input_as_handled()
		return

	# Toque: um dedo faz pan; dois dedos fazem pinch-zoom. Toques sobre
	# círculos ou botões são deixados para o gui_input desses controles.
	if event is InputEventScreenTouch:
		if event.pressed:
			if _ponto_sobre_circulo(event.position) or _ponto_sobre_controle(event.position):
				return
			if _circulo_arrastando != null:
				return
			_toques_pinch[event.index] = event.position
			if _toques_pinch.size() >= 2:
				# Segundo dedo: congela o pan e usa a distancia inicial como base.
				_toque_pan_indice = -1
				var indices: Array = _toques_pinch.keys()
				var p1: Vector2 = _toques_pinch[indices[0]] as Vector2
				var p2: Vector2 = _toques_pinch[indices[1]] as Vector2
				_pinch_distancia_inicial = p1.distance_to(p2)
				_pinch_zoom_inicial = _zoom_atual
			elif _zoom_atual > 1.001:
				_toque_pan_indice = event.index
			get_viewport().set_input_as_handled()
		else:
			# So marcamos como tratado o que era nosso (pan/pinch). O soltar
			# de um circulo precisa continuar chegando ao gui_input dele.
			var era_rastreado: bool = _toques_pinch.has(event.index) or event.index == _toque_pan_indice
			_toques_pinch.erase(event.index)
			if _toques_pinch.size() >= 2:
				var indices: Array = _toques_pinch.keys()
				var p1: Vector2 = _toques_pinch[indices[0]] as Vector2
				var p2: Vector2 = _toques_pinch[indices[1]] as Vector2
				_pinch_distancia_inicial = p1.distance_to(p2)
				_pinch_zoom_inicial = _zoom_atual
			else:
				_pinch_distancia_inicial = 0.0
				# Dedo restante volta a controlar o pan sem salto de posicao.
				if not _toques_pinch.is_empty() and _zoom_atual > 1.001:
					_toque_pan_indice = int(_toques_pinch.keys()[0])
			if event.index == _toque_pan_indice:
				_toque_pan_indice = -1
			if era_rastreado:
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenDrag:
		if _toques_pinch.has(event.index):
			_toques_pinch[event.index] = event.position
			if _toques_pinch.size() >= 2 and _pinch_distancia_inicial > 1.0:
				var indices: Array = _toques_pinch.keys()
				var p1: Vector2 = _toques_pinch[indices[0]] as Vector2
				var p2: Vector2 = _toques_pinch[indices[1]] as Vector2
				var distancia: float = p1.distance_to(p2)
				_definir_zoom(_pinch_zoom_inicial * (distancia / _pinch_distancia_inicial))
			get_viewport().set_input_as_handled()
			return
		if event.index == _toque_pan_indice:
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
	if is_instance_valid(_btn_dica) and _btn_dica.visible:
		controles.append(_btn_dica)
	if is_instance_valid(_painel_resultado) and _painel_resultado.visible:
		controles.append(_painel_resultado)
	for botao in [_btn_avancar, _btn_repetir, _btn_pular, _btn_sair]:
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
		# Ordem no disco é certa → errada; a inversão é só em execução.
		var img_c: TextureRect = cont.get_node_or_null("ImagemErrada") as TextureRect
		var img_e: TextureRect = cont.get_node_or_null("ImagemCerta") as TextureRect
		if img_c == null:
			img_c = cont.get_child(0) as TextureRect
		if img_e == null:
			img_e = cont.get_child(1) as TextureRect
		if img_c != null:
			img_c.texture = dados["original"]
		if img_e != null:
			img_e.texture = dados["errada"]
			for filho in img_e.get_children():
				if filho.name.to_lower().begins_with("fase"):
					filho.visible = (filho.name.to_lower() == dados["pasta"])

func _configurar_containers() -> void:
	var tamanho: Vector2 = get_viewport_rect().size
	_margens_seguras = _obter_margens_seguras(tamanho)
	_retrato_ativo = _eh_retrato(tamanho)

	for cont in [container_em_pe, container_deitada]:
		if cont != null:
			cont.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# No editor nao criamos nos auxiliares: isso evita poluir a cena salva.
	if not Engine.is_editor_hint():
		_criar_containers_verticais()
		_atualizar_orientacao_containers()
	_aplicar_offsets_containers()


func _obter_margens_seguras(tamanho: Vector2) -> Vector4:
	# x=esquerda, y=topo, z=direita, w=inferior. Em desktop a janela inteira é
	# utilizável: a safe area do monitor deslocaria as imagens para a direita
	# quando a janela não estivesse na origem da tela.
	if not _em_dispositivo_de_toque():
		return Vector4.ZERO
	var janela: Vector2i = DisplayServer.window_get_size()
	var segura: Rect2i = DisplayServer.get_display_safe_area()
	if janela.x <= 0 or janela.y <= 0 or segura.size.x <= 0 or segura.size.y <= 0:
		return Vector4.ZERO

	var escala: Vector2 = tamanho / Vector2(janela)
	var esq: float = float(segura.position.x) * escala.x
	var topo: float = float(segura.position.y) * escala.y
	var dir: float = float(janela.x - segura.end.x) * escala.x
	var baixo: float = float(janela.y - segura.end.y) * escala.y
	var limite_x: float = tamanho.x * 0.25
	var limite_y: float = tamanho.y * 0.25
	return Vector4(
		clampf(esq, 0.0, limite_x),
		clampf(topo, 0.0, limite_y),
		clampf(dir, 0.0, limite_x),
		clampf(baixo, 0.0, limite_y)
	)


func _eh_retrato(tamanho: Vector2) -> bool:
	return tamanho.y > tamanho.x


# Equivale a um MarginContainer: as imagens ficam dentro da area util, livre
# de notch/camera e reservando espaco para o HUD e para a barra inferior.
func _calcular_area_imagens(tamanho: Vector2, margens: Vector4, retrato: bool) -> Rect2:
	var topo: float = margens.y + PADDING_BORDA + altura_hud
	var fundo: float = tamanho.y - margens.w - PADDING_BORDA - altura_barra_inferior
	var esq: float = margens.x + PADDING_BORDA
	var dir: float = tamanho.x - margens.z - PADDING_BORDA
	if retrato:
		topo += 4.0
		fundo -= 4.0
	if fundo - topo < 80.0:
		topo = margens.y + PADDING_BORDA
		fundo = maxf(topo + 80.0, tamanho.y - margens.w - PADDING_BORDA - altura_barra_inferior)
	if dir - esq < 120.0:
		esq = margens.x
		dir = maxf(esq + 120.0, tamanho.x - margens.z)
	return Rect2(esq, topo, maxf(1.0, dir - esq), maxf(1.0, fundo - topo))


func _criar_containers_verticais() -> void:
	if _containers_prontos:
		return
	_containers_prontos = true
	for original in [container_em_pe, container_deitada]:
		if original == null:
			continue
		var vertical := VBoxContainer.new()
		vertical.name = original.name + "Vertical"
		vertical.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vertical.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(vertical)
		_containers_verticais[original] = vertical
		for filho in original.get_children():
			_preparar_filho_imagem(filho)
		original.visible = false
		vertical.visible = false


func _atualizar_orientacao_containers() -> void:
	if not _containers_prontos:
		return
	for original in [container_em_pe, container_deitada]:
		if original == null:
			continue
		var vertical: Container = _containers_verticais.get(original) as Container
		if vertical == null:
			continue
		var destino: Container = vertical if _retrato_ativo else original
		var origem: Container = original if _retrato_ativo else vertical
		if origem.get_child_count() == 0:
			continue
		var era_visivel: bool = origem.visible
		for filho in origem.get_children():
			filho.reparent(destino, false)
			_preparar_filho_imagem(filho)
		destino.visible = era_visivel
		origem.visible = false


func _preparar_filho_imagem(filho: Node) -> void:
	if filho is TextureRect:
		var tex_rect: TextureRect = filho
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL


func _container_layout(cont: Container) -> Container:
	if _retrato_ativo and _containers_verticais.has(cont):
		return _containers_verticais[cont] as Container
	return cont


func _aplicar_offsets_containers() -> void:
	var tamanho: Vector2 = get_viewport_rect().size
	var area: Rect2 = _calcular_area_imagens(tamanho, _margens_seguras, _retrato_ativo)
	var separacao: float = 44.0 if _retrato_ativo else REF_SEPARACAO
	for original in [container_em_pe, container_deitada]:
		if original == null:
			continue
		var cont: Container = _container_layout(original)
		cont.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cont.offset_left = area.position.x
		cont.offset_top = area.position.y
		cont.offset_right = area.end.x - tamanho.x
		cont.offset_bottom = area.end.y - tamanho.y
		cont.add_theme_constant_override("separation", separacao)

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
	
	# Botao de dica (revela um erro nao encontrado).
	_btn_dica = Button.new()
	_btn_dica.text = "DICA"
	_btn_dica.custom_minimum_size = Vector2(150, 56)
	_btn_dica.add_theme_font_size_override("font_size", 20)
	if fonte_personalizada != null:
		_btn_dica.add_theme_font_override("font", fonte_personalizada)
	var estilo_dica := StyleBoxFlat.new()
	estilo_dica.bg_color = Color(0.2, 0.5, 0.9, 0.9)
	estilo_dica.set_corner_radius_all(10)
	estilo_dica.set_border_width_all(2)
	estilo_dica.border_color = Color(0.6, 0.8, 1.0, 1.0)
	_btn_dica.add_theme_stylebox_override("normal", estilo_dica)
	_btn_dica.pressed.connect(_ao_clicar_dica)
	_camada_ui.add_child(_btn_dica)
	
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
	hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox)
	
	_btn_avancar = Button.new()
	_btn_avancar.text = "Avançar"
	_btn_avancar.custom_minimum_size = Vector2(140, 56)
	_btn_avancar.add_theme_font_size_override("font_size", 20)
	_btn_avancar.pressed.connect(func():
		if indice_fase_atual + 1 >= _fila_fases.size():
			_exibir_resumo_final()
		else:
			_iniciar_fase(indice_fase_atual + 1)
	)
	hbox.add_child(_btn_avancar)
	
	_btn_repetir = Button.new()
	_btn_repetir.text = "Repetir"
	_btn_repetir.custom_minimum_size = Vector2(140, 56)
	_btn_repetir.add_theme_font_size_override("font_size", 20)
	_btn_repetir.pressed.connect(_ao_clicar_repetir)
	hbox.add_child(_btn_repetir)
	
	# Botao de pular fase (sem penalidade).
	_btn_pular = Button.new()
	_btn_pular.text = "Pular"
	_btn_pular.custom_minimum_size = Vector2(140, 56)
	_btn_pular.add_theme_font_size_override("font_size", 20)
	_btn_pular.pressed.connect(func():
		if _tutorial_ativo:
			return
		_painel_resultado.visible = false
		_btn_dica.visible = false
		if indice_fase_atual + 1 >= _fila_fases.size():
			_exibir_resumo_final()
		else:
			_iniciar_fase(indice_fase_atual + 1)
	)
	hbox.add_child(_btn_pular)
	
	_btn_sair = Button.new()
	_btn_sair.text = "Sair"
	_btn_sair.custom_minimum_size = Vector2(140, 56)
	_btn_sair.add_theme_font_size_override("font_size", 20)
	_btn_sair.pressed.connect(_ao_clicar_sair)
	hbox.add_child(_btn_sair)
	
	_criar_controles_zoom()

func _criar_controles_zoom() -> void:
	if not mostrar_controles_zoom:
		return
	
	_painel_zoom = PanelContainer.new()
	_painel_zoom.name = "PainelZoom"
	_painel_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.08, 0.09, 0.12, 0.88)
	estilo.border_color = Color(1, 1, 1, 0.18)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(6)
	_painel_zoom.add_theme_stylebox_override("panel", estilo)
	_camada_ui.add_child(_painel_zoom)
	_posicionar_painel_zoom()

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 6)
	_painel_zoom.add_child(hbox)
	
	var lupa := Control.new()
	lupa.name = "IconeLupa"
	_icone_lupa = lupa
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
	_botoes_zoom = [btn_menos, btn_mais]
	_posicionar_painel_zoom()


func _posicionar_painel_zoom() -> void:
	if not is_instance_valid(_painel_zoom):
		return
	var tamanho: Vector2 = get_viewport_rect().size
	var compacto: bool = tamanho.x - _margens_seguras.x - _margens_seguras.z < 560.0
	var largura: float = 164.0 if compacto else 236.0
	var altura: float = 64.0 if compacto else 70.0
	_painel_zoom.anchor_left = 1.0
	_painel_zoom.anchor_right = 1.0
	_painel_zoom.anchor_top = 0.0
	_painel_zoom.anchor_bottom = 0.0
	_painel_zoom.offset_left = -largura - PADDING_BORDA - _margens_seguras.z
	_painel_zoom.offset_right = -PADDING_BORDA - _margens_seguras.z
	_painel_zoom.offset_top = PADDING_BORDA + _margens_seguras.y
	_painel_zoom.offset_bottom = PADDING_BORDA + _margens_seguras.y + altura
	if is_instance_valid(_icone_lupa):
		_icone_lupa.visible = not compacto
	for botao in _botoes_zoom:
		if is_instance_valid(botao):
			botao.custom_minimum_size = Vector2(48.0, 48.0) if compacto else Vector2(56.0, 56.0)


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
	_botao_enviar.visible = true
	_btn_dica.visible = true
	_painel_resultado.visible = false
	_aviso_30s_ativo = false
	_acumulador_flash_tempo = 0.0
	if label_tempo != null:
		label_tempo.add_theme_color_override("font_color", Color.WHITE)
	_desativar_feedback_enviar()
	
	_limpar_elementos()
	_aplicar_pan(Vector2.ZERO)
	
	var dados_fase: Dictionary = _fila_fases[indice]
	_modo_em_pe = dados_fase["em_pe"]
	
	var container_ativo: Container = _container_layout(container_em_pe if _modo_em_pe else container_deitada)
	var container_inativo: Container = _container_layout(container_deitada if _modo_em_pe else container_em_pe)
	container_ativo.visible = true
	container_inativo.visible = false

	_img_certa_ativa = container_ativo.get_node_or_null("ImagemErrada") as TextureRect
	_img_errada_ativa = container_ativo.get_node_or_null("ImagemCerta") as TextureRect
	if _img_certa_ativa == null or _img_errada_ativa == null:
		# Fallback para a ordem original: certa primeiro, errada depois.
		_img_certa_ativa = container_ativo.get_child(0) as TextureRect
		_img_errada_ativa = container_ativo.get_child(1) as TextureRect
	# A ordem da cena é mantida em execução: certa à esquerda, errada à direita.
	# Os marcadores são filhos de _img_errada_ativa e acompanham essa imagem.

	_img_certa_ativa.texture = dados_fase["original"]
	_img_errada_ativa.texture = dados_fase["errada"]
		
	await get_tree().process_frame
	_posicionar_titulos_imagens()
	_carregar_gabarito_fase(dados_fase["pasta"])
	_criar_circulos_bandeja()
	_atualizar_hud()
	_reposicionar_ui_dinamica()

func _todos_colocados() -> bool:
	return _pontos_gabarito.size() > 0 and _circulos_colocados.size() >= _pontos_gabarito.size()

func _posicionar_titulos_imagens() -> void:
	var tamanho: Vector2 = get_viewport_rect().size
	var topo_seguro: float = _margens_seguras.y + PADDING_BORDA
	var limite_direito: float = maxf(_margens_seguras.x, tamanho.x - _margens_seguras.z)
	var r_certa: Rect2 = _obter_retangulo_real_desenho(_img_certa_ativa)
	var r_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)

	for par in [[_label_titulo_certa, r_certa], [_label_titulo_errada, r_errada]]:
		var rotulo: Label = par[0] as Label
		var ret: Rect2 = par[1] as Rect2
		if rotulo == null or ret.size.x <= 0.0:
			continue
		rotulo.size = Vector2(ret.size.x, 34.0)
		# No retrato o titulo entra no topo da imagem: acima dela colidiria
		# com a faixa de tempo/erros e a barra de progresso.
		var y_titulo: float
		if _retrato_ativo:
			y_titulo = ret.position.y + 2.0
		else:
			y_titulo = clampf(
				ret.position.y - 38.0,
				topo_seguro,
				maxf(topo_seguro, ret.position.y + 6.0)
			)
		rotulo.position = Vector2(
			clampf(ret.position.x, _margens_seguras.x, maxf(_margens_seguras.x, limite_direito - ret.size.x)),
			y_titulo
		)

	if _retrato_ativo:
		# Retrato: tempo e erros dividem a faixa do topo, a esquerda do zoom.
		var largura_livre: float = limite_direito - _margens_seguras.x - PADDING_BORDA * 2.0
		var ocupado_zoom: float = 0.0
		if is_instance_valid(_painel_zoom) and _painel_zoom.visible:
			ocupado_zoom = _painel_zoom.size.x + 12.0
		var metade: float = maxf(60.0, (largura_livre - ocupado_zoom) * 0.5)
		if label_tempo != null:
			label_tempo.size = Vector2(metade, 56.0)
			label_tempo.position = Vector2(_margens_seguras.x + PADDING_BORDA, topo_seguro)
		if label_erros != null:
			label_erros.size = Vector2(metade, 66.0)
			label_erros.position = Vector2(_margens_seguras.x + PADDING_BORDA + metade, topo_seguro)
	elif r_certa.size.x > 0.0 and r_errada.size.x > 0.0:
		# Paisagem: mantem os indicadores entre as duas imagens.
		var centro_x: float = (r_certa.end.x + r_errada.position.x) * 0.5
		var centro_y: float = (r_certa.position.y + r_certa.end.y) * 0.5
		var largura_caixa: float = 160.0
		var limite_x: float = maxf(_margens_seguras.x, limite_direito - largura_caixa)
		if label_tempo != null:
			label_tempo.size = Vector2(largura_caixa, 65)
			label_tempo.position = Vector2(
				clampf(centro_x - largura_caixa * 0.5, _margens_seguras.x, limite_x),
				maxf(topo_seguro, centro_y - 70.0)
			)
		if label_erros != null:
			label_erros.size = Vector2(largura_caixa, 75)
			label_erros.position = Vector2(
				clampf(centro_x - largura_caixa * 0.5, _margens_seguras.x, limite_x),
				maxf(topo_seguro, centro_y + 5.0)
			)

func _limpar_elementos() -> void:
	_circulo_arrastando = null
	_indice_toque_circulo = -1
	_toque_pan_indice = -1
	_toques_pinch.clear()
	_pinch_distancia_inicial = 0.0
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
	# Reproduz o layout original na resolucao em que os marcadores foram
	# desenhados no editor (por padrao 1920x1080). Usa constantes fixas porque
	# os offsets de execucao agora variam com a orientacao e a safe area.
	var ref: Vector2 = resolucao_referencia_gabarito
	if ref.x <= 0.0 or ref.y <= 0.0:
		ref = Vector2(1920, 1080)
	var area := Rect2(
		Vector2(REF_OFFSET_ESQ, REF_OFFSET_TOPO),
		Vector2(
			ref.x + REF_OFFSET_DIR - REF_OFFSET_ESQ,
			ref.y + REF_OFFSET_BAIXO - REF_OFFSET_TOPO
		)
	)
	var pai_imagem: Node = _img_errada_ativa.get_parent()
	var qtd: int = 0
	if pai_imagem != null:
		for filho in pai_imagem.get_children():
			if filho is TextureRect:
				qtd += 1
	qtd = maxi(1, qtd)
	var tamanho_celula := Vector2((area.size.x - REF_SEPARACAO * float(qtd - 1)) / float(qtd), area.size.y)
	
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

func _dica_empilhada(largura_tela: float) -> bool:
	# Largura necessária para DICA + ENVIAR lado a lado; abaixo disso a DICA sobe.
	var necessaria: float = LARGURA_ENVIAR + LARGURA_DICA + 12.0 + PADDING_BORDA * 2.0
	return largura_tela < necessaria


func _calcular_bandeja(tamanho: Vector2) -> Rect2:
	var diametro: float = _raio_efetivo * 2.0
	var passo_h: float = _passo_horizontal_bandeja()
	var passo_v: float = _passo_vertical_bandeja()
	var fundo: float = tamanho.y - _margens_seguras.w - PADDING_BORDA - ALTURA_BOTOES - ESPACO_BANDEJA_BOTOES
	var extra: float = margem_lateral_em_pe if _modo_em_pe else 0.0
	var largura: float = minf(tamanho.x - _margens_seguras.x - _margens_seguras.z - PADDING_BORDA * 2.0, LARGURA_BANDEJA_MAXIMA)
	largura = maxf(diametro, largura - extra * 2.0)
	var qtd: int = maxi(1, maxi(_pontos_gabarito.size(), _circulos_bandeja.size()))
	var por_linha: int = maxi(1, int(floorf((largura - diametro) / passo_h)) + 1)
	var linhas: int = maxi(1, int(ceilf(float(qtd) / float(por_linha))))
	var necessaria: float = diametro + float(linhas - 1) * passo_v
	var altura_base: float = maxf(48.0, altura_barra_inferior - ESPACO_BANDEJA_BOTOES - ALTURA_BOTOES)
	var altura: float = maxf(altura_base, necessaria)
	var area_imagens: Rect2 = _calcular_area_imagens(tamanho, _margens_seguras, _retrato_ativo)
	var topo: float = maxf(fundo - altura, area_imagens.end.y + 2.0)
	var centro: float = (_margens_seguras.x + tamanho.x - _margens_seguras.z) * 0.5
	return Rect2(centro - largura * 0.5, topo, largura, maxf(1.0, fundo - topo))


func _passo_horizontal_bandeja() -> float:
	var minimo: float = 34.0 if _dica_empilhada(get_viewport_rect().size.x) else 64.0
	return maxf(_raio_efetivo * 2.0 + 8.0, minimo)


func _passo_vertical_bandeja() -> float:
	var minimo: float = 30.0 if _dica_empilhada(get_viewport_rect().size.x) else espacamento_vertical_em_pe
	return maxf(_raio_efetivo * 2.0 + 4.0, minimo)


func _quantos_por_linha(bandeja: Rect2) -> int:
	return maxi(1, int(floorf((bandeja.size.x - _raio_efetivo * 2.0) / _passo_horizontal_bandeja())) + 1)


func _posicao_circulo_na_bandeja(indice: int, total: int, bandeja: Rect2) -> Vector2:
	var diametro: float = _raio_efetivo * 2.0
	var por_linha: int = _quantos_por_linha(bandeja)
	var linha: int = indice / por_linha
	var na_linha: int = mini(por_linha, total - linha * por_linha)
	var span_linha: float = diametro + float(na_linha - 1) * _passo_horizontal_bandeja()
	var x_inicial: float = bandeja.position.x + (bandeja.size.x - span_linha) * 0.5
	var x: float = x_inicial + float(indice % por_linha) * _passo_horizontal_bandeja()
	var y: float = bandeja.end.y - diametro - float(linha) * _passo_vertical_bandeja()
	return Vector2(x, maxf(bandeja.position.y, y))


func _criar_circulos_bandeja() -> void:
	_sincronizar_raio_efetivo()
	var qtd: int = maxi(1, _pontos_gabarito.size())
	var bandeja: Rect2 = _calcular_bandeja(get_viewport_rect().size)

	for i in range(qtd):
		var circulo := _fabricar_circulo(Color(1.0, 0.85, 0.1, 1.0), Color(1.0, 0.85, 0.1, 0.25))
		var pos_ini: Vector2 = _posicao_circulo_na_bandeja(i, qtd, bandeja)
		circulo.position = pos_ini
		circulo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		circulo.set_meta("pos_inicial", pos_ini)
		circulo.set_meta("colocado", false)
		circulo.set_meta("pos_norm", Vector2(-1, -1))

		circulo.gui_input.connect(_ao_interagir_circulo.bind(circulo))
		_camada_ui.add_child(circulo)
		_circulos_bandeja.append(circulo)


func _reposicionar_circulos_bandeja() -> void:
	if _circulos_bandeja.is_empty():
		return
	var bandeja: Rect2 = _calcular_bandeja(get_viewport_rect().size)
	var total: int = _circulos_bandeja.size()
	for i in range(total):
		var circulo: Panel = _circulos_bandeja[i]
		if not is_instance_valid(circulo):
			continue
		var nova_pos: Vector2 = _posicao_circulo_na_bandeja(i, total, bandeja)
		circulo.set_meta("pos_inicial", nova_pos)
		if circulo == _circulo_arrastando or circulo.get_meta("colocado", false):
			continue
		circulo.global_position = nova_pos

func _fabricar_circulo(cor_borda: Color, cor_fundo: Color) -> Panel:
	var painel := Panel.new()
	painel.size = Vector2(_raio_efetivo * 2.0, _raio_efetivo * 2.0)
	painel.pivot_offset = Vector2(_raio_efetivo, _raio_efetivo)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor_fundo
	estilo.border_color = cor_borda
	estilo.set_border_width_all(4)
	estilo.set_corner_radius_all(int(_raio_efetivo))
	painel.add_theme_stylebox_override("panel", estilo)
	painel.set_meta("cor_feedback", cor_borda)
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
	# Ao reposicionar manualmente, o circulo deixa de ser uma dica fixa.
	if circulo.has_meta("dica"):
		circulo.remove_meta("dica")
	if circulo in _circulos_colocados:
		_circulos_colocados.erase(circulo)
		circulo.set_meta("colocado", false)
		circulo.set_meta("pos_norm", Vector2(-1, -1))
		_atualizar_cor_circulo(circulo, Color(1.0, 0.85, 0.1, 1.0), Color(1.0, 0.85, 0.1, 0.25))
		_atualizar_hud()

	
func _finalizar_arrasto_circulo(circulo: Panel) -> void:
	circulo.z_index = 10
	_circulo_arrastando = null
	_indice_toque_circulo = -1
	# Snap primeiro: ao encostar no gabarito, o circulo fixa no ponto exato.
	if not _tentar_snap_gabarito(circulo):
		_atualizar_posicao_circulo(circulo)
	_atualizar_hud()
	_reposicionar_ui_dinamica()
	_botao_enviar.visible = true
	if _todos_colocados():
		_ativar_feedback_enviar()
	else:
		_desativar_feedback_enviar()


# Tenta fixar o circulo no ponto do gabarito mais proximo dentro do limiar.
# Pontos já ocupados por outros círculos são ignorados para não gerar duplicata.
func _tentar_snap_gabarito(circulo: Panel) -> bool:
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	if rect_errada.size.x <= 0.0 or rect_errada.size.y <= 0.0:
		return false
	var centro: Vector2 = circulo.global_position + Vector2(_raio_efetivo, _raio_efetivo)
	var limiar: float = maxf(distancia_acerto * 1.5, _raio_efetivo)
	var melhor: int = -1
	var menor_dist: float = INF
	for i in range(_pontos_gabarito.size()):
		if _ponto_gabarito_ocupado(i, circulo):
			continue
		var ponto: Vector2 = rect_errada.position + _pontos_gabarito[i] * rect_errada.size
		var dist: float = centro.distance_to(ponto)
		if dist < menor_dist and dist <= limiar:
			menor_dist = dist
			melhor = i
	if melhor < 0:
		return false
	var alvo: Vector2 = rect_errada.position + _pontos_gabarito[melhor] * rect_errada.size
	circulo.global_position = alvo - Vector2(_raio_efetivo, _raio_efetivo)
	circulo.set_meta("colocado", true)
	circulo.set_meta("pos_norm", _pontos_gabarito[melhor])
	circulo.set_meta("pos_inicial", circulo.global_position)
	if circulo.has_meta("dica"):
		circulo.remove_meta("dica")
	_atualizar_cor_circulo(circulo, Color(0.2, 0.7, 1.0, 1.0), Color(0.2, 0.7, 1.0, 0.25))
	if not (circulo in _circulos_colocados):
		_circulos_colocados.append(circulo)
	_tocar_som(som_colocar)
	return true


func _ponto_gabarito_ocupado(indice: int, ignorar: Panel) -> bool:
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	if rect_errada.size.x <= 0.0:
		return false
	var alvo: Vector2 = rect_errada.position + _pontos_gabarito[indice] * rect_errada.size
	for circulo in _circulos_colocados:
		if circulo == ignorar or not is_instance_valid(circulo):
			continue
		var pos_norm: Vector2 = circulo.get_meta("pos_norm", Vector2(-1, -1))
		if pos_norm.x < 0.0 or pos_norm.y < 0.0:
			continue
		var centro: Vector2 = rect_errada.position + pos_norm * rect_errada.size
		if centro.distance_to(alvo) <= distancia_acerto * 0.5:
			return true
	return false


# Feedback quente/frio: laranja ao se aproximar e ciano muito perto do alvo.
func _atualizar_feedback_arrasto(circulo: Panel) -> void:
	if not is_instance_valid(circulo):
		return
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	if rect_errada.size.x <= 0.0:
		return
	var centro: Vector2 = circulo.global_position + Vector2(_raio_efetivo, _raio_efetivo)
	var menor_dist: float = INF
	for ponto_norm in _pontos_gabarito:
		var ponto: Vector2 = rect_errada.position + ponto_norm * rect_errada.size
		menor_dist = minf(menor_dist, centro.distance_to(ponto))
	var cor_borda: Color = Color(1.0, 0.85, 0.1, 1.0)
	var cor_fundo: Color = Color(1.0, 0.85, 0.1, 0.25)
	if menor_dist <= distancia_acerto * FATOR_LIMIAR_CIANO:
		cor_borda = Color(0.2, 0.95, 1.0, 1.0)
		cor_fundo = Color(0.2, 0.95, 1.0, 0.3)
	elif menor_dist <= distancia_acerto * FATOR_LIMIAR_QUENTE:
		cor_borda = Color(1.0, 0.55, 0.1, 1.0)
		cor_fundo = Color(1.0, 0.55, 0.1, 0.25)
	if circulo.get_meta("cor_feedback", Color(-1.0, -1.0, -1.0, -1.0)) == cor_borda:
		return
	_atualizar_cor_circulo(circulo, cor_borda, cor_fundo)


func _atualizar_posicao_circulo(circulo: Panel) -> void:
	var centro: Vector2 = circulo.global_position + Vector2(_raio_efetivo, _raio_efetivo)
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

func _ao_clicar_enviar() -> void:
	if fase_encerrada or _tutorial_ativo:
		return
	fase_encerrada = true
	_botao_enviar.visible = false
	_btn_dica.visible = false
	_desativar_feedback_enviar()
	
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	var pontos_usados: Array[int] = []
	var acertos_na_imagem: int = 0

	# Círculos revelados pela dica são avaliados primeiro, garantindo que o
	# ponto revelado seja reservado antes dos chutes do jogador.
	var circulos_avaliar: Array[Panel] = []
	for c in _circulos_colocados:
		if c.get_meta("dica", false):
			circulos_avaliar.append(c)
	for c in _circulos_colocados:
		if not c.get_meta("dica", false):
			circulos_avaliar.append(c)

	for circulo in circulos_avaliar:
		var centro: Vector2 = circulo.global_position + Vector2(_raio_efetivo, _raio_efetivo)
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

# Revela um erro ainda nao encontrado, colocando um circulo automaticamente
# sobre um ponto do gabarito nao coberto. Usado pelo botao DICA.
func _ao_clicar_dica() -> void:
	if fase_encerrada or _tutorial_ativo:
		return
	var rect_errada: Rect2 = _obter_retangulo_real_desenho(_img_errada_ativa)
	if rect_errada.size.x <= 0.0 or rect_errada.size.y <= 0.0:
		return
	for i in range(_pontos_gabarito.size()):
		var pos_g: Vector2 = rect_errada.position + (_pontos_gabarito[i] * rect_errada.size)
		var ja_coberto: bool = false
		for c in _circulos_colocados:
			var centro: Vector2 = c.global_position + Vector2(_raio_efetivo, _raio_efetivo)
			if centro.distance_to(pos_g) <= distancia_acerto:
				ja_coberto = true
				break
		if ja_coberto:
			continue

		var circulo: Panel = _obter_circulo_para_dica(rect_errada)
		circulo.global_position = pos_g - Vector2(_raio_efetivo, _raio_efetivo)
		circulo.set_meta("colocado", true)
		circulo.set_meta("pos_norm", _pontos_gabarito[i])
		circulo.set_meta("pos_inicial", pos_g - Vector2(_raio_efetivo, _raio_efetivo))
		circulo.set_meta("dica", true)
		circulo.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_atualizar_cor_circulo(circulo, Color(0.3, 0.6, 1.0, 1.0), Color(0.3, 0.6, 1.0, 0.3))
		if not (circulo in _circulos_colocados):
			_circulos_colocados.append(circulo)
		_destacar_regiao_dica(circulo)
		_atualizar_hud()
		_tocar_som(som_acerto)
		if _todos_colocados():
			_ativar_feedback_enviar()
		return


# Reaproveita um circulo ainda livre. Quando todos ja estao na imagem, desloca
# o mais distante de qualquer ponto do gabarito para nao criar circulo extra.
func _obter_circulo_para_dica(rect_errada: Rect2) -> Panel:
	for c in _circulos_bandeja:
		if is_instance_valid(c) and not (c in _circulos_colocados) and c != _circulo_arrastando:
			return c

	var mais_longe: Panel = null
	var maior_dist: float = -1.0
	for c in _circulos_colocados:
		if not is_instance_valid(c):
			continue
		var centro: Vector2 = c.global_position + Vector2(_raio_efetivo, _raio_efetivo)
		var menor_dist: float = INF
		for p in _pontos_gabarito:
			menor_dist = minf(menor_dist, centro.distance_to(rect_errada.position + p * rect_errada.size))
		if menor_dist > maior_dist:
			maior_dist = menor_dist
			mais_longe = c
	if mais_longe != null:
		return mais_longe

	var circulo := _fabricar_circulo(Color(0.3, 0.6, 1.0, 1.0), Color(0.3, 0.6, 1.0, 0.3))
	circulo.gui_input.connect(_ao_interagir_circulo.bind(circulo))
	_camada_ui.add_child(circulo)
	_circulos_bandeja.append(circulo)
	return circulo


# Pulso breve para chamar a atencao ao ponto revelado pela dica.
func _destacar_regiao_dica(circulo: Panel) -> void:
	if not is_instance_valid(circulo):
		return
	circulo.pivot_offset = Vector2(_raio_efetivo, _raio_efetivo)
	var tween := create_tween()
	tween.set_loops(2)
	tween.tween_property(circulo, "scale", Vector2(1.4, 1.4), 0.18)
	tween.tween_property(circulo, "scale", Vector2.ONE, 0.18)

func _exibir_opcoes_fase(acertou_tudo: bool, acertos: int, erros: int) -> void:
	# Permite avançar para a próxima imagem mesmo sem acertar todos
	_btn_avancar.visible = true
	_btn_repetir.text = "Repetir"
	_btn_repetir.visible = true
	_btn_sair.visible = true
	_btn_pular.visible = true
	_btn_dica.visible = false
	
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
	_btn_pular.visible = false
	_btn_dica.visible = false
	
	_label_resultado.text = "MINIGAME CONCLUÍDO!\n\nTotal de Acertos: %d de %d\nAproveitamento: %.0f%%" % [
		soma_acertos, soma_totais, porcentagem
	]
	Jogo.marcar_gatilho_concluido("minigame_7erros")
	_centralizar_painel_resultado()

func _posicao_centralizada(tam: Vector2, tela: Vector2, margem_extra: Vector2) -> Vector2:
	var minimo: Vector2 = Vector2(_margens_seguras.x, _margens_seguras.y) + margem_extra
	var maximo: Vector2 = Vector2(tela.x - _margens_seguras.z, tela.y - _margens_seguras.w) - margem_extra
	var centro: Vector2 = (minimo + maximo) * 0.5
	return (centro - tam * 0.5).clamp(minimo, (maximo - tam).max(minimo))


func _centralizar_painel_resultado() -> void:
	_painel_resultado.visible = true
	await get_tree().process_frame
	if not is_instance_valid(_painel_resultado):
		return
	var tela: Vector2 = get_viewport_rect().size
	var tam: Vector2 = _painel_resultado.size
	if tam.x <= 0.0 or tam.y <= 0.0:
		tam = _painel_resultado.get_combined_minimum_size()
	_painel_resultado.position = _posicao_centralizada(tam, tela, Vector2(8.0, 8.0))


func _reposicionar_ui_dinamica() -> void:
	var tela: Vector2 = get_viewport_rect().size
	var fundo: float = tela.y - _margens_seguras.w - PADDING_BORDA
	var esquerda: float = _margens_seguras.x + PADDING_BORDA
	var direita: float = tela.x - _margens_seguras.z - PADDING_BORDA
	var centro_x: float = (esquerda + direita) * 0.5

	var compacto: bool = _dica_empilhada(tela.x)
	# Em tela estreita os botoes encolhem e ficam na mesma linha, sem empilhar:
	# isso devolve toda a altura da bandeja para os circulos.
	var largura_enviar: float = 190.0 if compacto else LARGURA_ENVIAR
	var largura_dica: float = 108.0 if compacto else LARGURA_DICA
	var altura_enviar: float = 60.0 if compacto else 64.0
	var altura_dica: float = 52.0 if compacto else ALTURA_DICA

	if is_instance_valid(_botao_enviar):
		_botao_enviar.custom_minimum_size = Vector2(largura_enviar, altura_enviar)
		var tamanho_botao: Vector2 = Vector2(largura_enviar, altura_enviar)
		_botao_enviar.position = Vector2(
			clampf(direita - tamanho_botao.x, esquerda, maxf(esquerda, direita - tamanho_botao.x)),
			fundo - tamanho_botao.y
		)

	if is_instance_valid(_btn_dica):
		_btn_dica.custom_minimum_size = Vector2(largura_dica, altura_dica)
		var tamanho_dica: Vector2 = Vector2(largura_dica, altura_dica)
		var x_dica: float = esquerda
		var y_dica: float = fundo - tamanho_dica.y - (altura_enviar - altura_dica) * 0.5
		_btn_dica.position = Vector2(x_dica, y_dica)

	if is_instance_valid(_painel_resultado) and _painel_resultado.visible:
		var tam: Vector2 = _painel_resultado.size
		if tam.x <= 0.0 or tam.y <= 0.0:
			tam = _painel_resultado.get_combined_minimum_size()
		_painel_resultado.position = _posicao_centralizada(tam, tela, Vector2(8.0, 8.0))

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
	if _circulo_arrastando != null:
		_atualizar_feedback_arrasto(_circulo_arrastando)
	tempo_restante -= delta
	if tempo_restante <= 0.0:
		tempo_restante = 0.0
		_ao_clicar_enviar()
	_atualizar_hud()
	_atualizar_aviso_tempo(delta)

# Pisca o label de tempo e toca um aviso discreto nos ultimos 30 segundos.
func _atualizar_aviso_tempo(delta: float) -> void:
	if label_tempo == null:
		return
	if tempo_restante <= 30.0 and tempo_restante > 0.0:
		if not _aviso_30s_ativo:
			_aviso_30s_ativo = true
			if som_erro != null and _player_som != null:
				_player_som.stream = som_erro
				_player_som.play()
		_acumulador_flash_tempo += delta
		if _acumulador_flash_tempo >= 0.4:
			_acumulador_flash_tempo = 0.0
			var cor_atual: Color = label_tempo.get_theme_color("font_color")
			label_tempo.add_theme_color_override("font_color", Color.RED if cor_atual == Color.WHITE else Color.WHITE)
	else:
		_aviso_30s_ativo = false
		_acumulador_flash_tempo = 0.0
		label_tempo.add_theme_color_override("font_color", Color.WHITE)

func _ativar_feedback_enviar() -> void:
	if not is_instance_valid(_botao_enviar) or _tween_enviar != null:
		return
	_botao_enviar.add_theme_color_override("font_color", Color(1, 0.9, 0.3, 1))
	_tween_enviar = create_tween()
	# O tween já alterna modulate entre os dois valores; loops infinitos geram o vai-e-vem.
	_tween_enviar.set_loops(0)
	_tween_enviar.tween_property(_botao_enviar, "modulate", Color(1, 1, 0.6, 1), 0.7)
	_tween_enviar.tween_property(_botao_enviar, "modulate", Color(1, 1, 1, 1), 0.7)

func _desativar_feedback_enviar() -> void:
	if _tween_enviar != null:
		_tween_enviar.kill()
		_tween_enviar = null
	if is_instance_valid(_botao_enviar):
		_botao_enviar.modulate = Color.WHITE
		_botao_enviar.add_theme_color_override("font_color", Color(1, 1, 1, 1))

func _atualizar_cor_circulo(circulo: Panel, cor_borda: Color, cor_fundo: Color) -> void:
	var estilo: StyleBoxFlat = circulo.get_theme_stylebox("panel").duplicate()
	estilo.border_color = cor_borda
	estilo.bg_color = cor_fundo
	circulo.add_theme_stylebox_override("panel", estilo)
	circulo.set_meta("cor_feedback", cor_borda)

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
	var tamanho: Vector2 = get_viewport_rect().size
	_margens_seguras = _obter_margens_seguras(tamanho)
	_retrato_ativo = _eh_retrato(tamanho)
	_sincronizar_raio_efetivo()
	_atualizar_orientacao_containers()
	_aplicar_offsets_containers()
	if not _fila_fases.is_empty():
		var ativo: Container = _container_layout(container_em_pe if _modo_em_pe else container_deitada)
		var inativo: Container = _container_layout(container_deitada if _modo_em_pe else container_em_pe)
		ativo.visible = true
		inativo.visible = false
	_definir_zoom(_zoom_atual)
	_posicionar_painel_zoom()
	_posicionar_titulos_imagens()
	_reposicionar_ui_dinamica()
	_reposicionar_circulos_bandeja()
	if is_instance_valid(_painel_resultado) and _painel_resultado.visible:
		_centralizar_painel_resultado()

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
		circulo.global_position = rect_errada.position + pos_norm * rect_errada.size - Vector2(_raio_efetivo, _raio_efetivo)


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
	# Círculos já marcados acompanham a imagem; os da bandeja ficam parados.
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

	# Checkbox "Não mostrar novamente".
	var hbox_check := HBoxContainer.new()
	hbox_check.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox_check.add_theme_constant_override("separation", 8)
	vbox.add_child(hbox_check)

	var check_nao_mostrar := CheckBox.new()
	check_nao_mostrar.text = "Não mostrar novamente"
	check_nao_mostrar.add_theme_font_size_override("font_size", 20)
	if fonte_personalizada != null:
		check_nao_mostrar.add_theme_font_override("font", fonte_personalizada)
	check_nao_mostrar.pressed.connect(func():
		tutorial_nao_mostrar_novamente = check_nao_mostrar.button_pressed
	)
	hbox_check.add_child(check_nao_mostrar)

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
	var margem: Vector2 = Vector2(16.0, 16.0)
	var minimo: Vector2 = Vector2(_margens_seguras.x, _margens_seguras.y) + margem
	var maximo: Vector2 = Vector2(tela.x - _margens_seguras.z, tela.y - _margens_seguras.w) - margem
	var tamanho_max: Vector2 = (maximo - minimo).max(Vector2.ONE)
	var tamanho: Vector2 = painel.get_combined_minimum_size()
	tamanho.x = clampf(tamanho.x, 0.0, tamanho_max.x)
	tamanho.y = clampf(tamanho.y, 0.0, tamanho_max.y)
	var deslocamento: Vector2 = (minimo + maximo) * 0.5 - tela * 0.5
	painel.offset_left = -tamanho.x * 0.5 + deslocamento.x
	painel.offset_right = tamanho.x * 0.5 + deslocamento.x
	painel.offset_top = -tamanho.y * 0.5 + deslocamento.y
	painel.offset_bottom = tamanho.y * 0.5 + deslocamento.y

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
