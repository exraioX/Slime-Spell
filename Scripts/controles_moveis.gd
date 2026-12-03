extends CanvasLayer

# ============================================================
# CONTROLES DE TOQUE (CELULAR) + TECLADO/GAMEPAD (PC)
# ============================================================
# Este autoload cria botões virtuais desenhados na tela e converte o
# toque em InputEventAction nas ações que o jogo já usa:
#   ui_left / ui_right / ui_up / ui_down / ui_accept / interagir
#
# Por isso spell.gd, spell_minigame.gd e os menus continuam funcionando
# sem depender de teclas físicas.
#
# Os controles só aparecem quando existe um jogador na cena (nó no grupo
# "jogador" ou um nó chamado "spell"), e somem durante diálogos/cutscenes.
#
# Para testar no PC sem celular:
#   abra o jogo com a variável de ambiente FORCAR_CONTROLES=1
# ============================================================

const GRUPO_JOGADOR: String = "jogador"
const INTERVALO_CHECAGEM: float = 0.15

@export_group("Ativação")
@export var ativar_no_pc: bool = false :
	set(valor):
		ativar_no_pc = valor
		_atualizar_ativacao()

@export_group("Aparência")
@export_range(0.3, 1.0, 0.01) var opacidade: float = 0.82
@export var raio_stick_base: float = 130.0
@export var raio_stick_knob: float = 58.0
@export var zona_morta_stick: float = 0.22
@export var raio_acao: float = 100.0
@export var raio_secundaria: float = 74.0
@export var margem: float = 26.0

@export_group("Cores")
@export var cor_fundo: Color = Color(0.05, 0.07, 0.12, 0.62)
@export var cor_fundo_pressionado: Color = Color(0.25, 0.62, 0.95, 0.72)
@export var cor_borda: Color = Color(1, 1, 1, 0.35)
@export var cor_icone: Color = Color(1, 1, 1, 0.95)

@export_group("Sistema")
@export var mostrar_botao_interagir: bool = true
@export var mostrar_botao_pular: bool = true

var ativo: bool = false
var usar_mouse: bool = true

var _area: AreaToque
var _alvos: Array[Dictionary] = []
var _pressionados: Dictionary = {}
var _visivel: bool = false
var _tempo_checagem: float = 0.0
var _toque_nativo: bool = false
var _ultimo_toque_ms: int = -1000

# Analógico
var _stick_indice: int = -2
var _stick_centro: Vector2 = Vector2.ZERO
var _stick_raio_base_atual: float = 130.0
var _stick_raio_knob_atual: float = 58.0
var _stick_offset: Vector2 = Vector2.ZERO
var _stick_acoes: Dictionary = {
	"ui_left": false,
	"ui_right": false,
	"ui_up": false,
	"ui_down": false,
}


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_toque_nativo = (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)
	usar_mouse = not _toque_nativo

	_area = AreaToque.new()
	_area.name = "AreaToque"
	_area.pai = self
	_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_area.visible = false
	add_child(_area)

	if not get_viewport().size_changed.is_connected(_ao_redimensionar):
		get_viewport().size_changed.connect(_ao_redimensionar)

	_atualizar_ativacao()
	_recalcular_layout()


func _ao_redimensionar() -> void:
	_recalcular_layout()


func _atualizar_ativacao() -> void:
	var forcar: bool = OS.get_environment("FORCAR_CONTROLES") == "1"
	ativo = ativar_no_pc or forcar or _toque_nativo
	if is_instance_valid(_area) and not ativo:
		_liberar_todos()
		_visivel = false
		_area.visible = false


func _process(delta: float) -> void:
	if not ativo:
		return
	_tempo_checagem -= delta
	if _tempo_checagem > 0.0:
		return
	_tempo_checagem = INTERVALO_CHECAGEM
	var deve_mostrar: bool = _deve_mostrar()
	if deve_mostrar != _visivel:
		_visivel = deve_mostrar
		if not _visivel:
			_liberar_todos()
		_area.visible = _visivel
		_area.queue_redraw()


func _deve_mostrar() -> bool:
	if not ativo or not is_instance_valid(_area):
		return false
	if get_tree() == null or get_tree().paused:
		return false

	var jogador: Node = get_tree().get_first_node_in_group(GRUPO_JOGADOR)
	if jogador == null:
		var cena: Node = get_tree().current_scene
		if cena != null:
			var candidato: Node = cena.find_child("spell", true, false)
			if candidato is CharacterBody2D:
				jogador = candidato
	if jogador == null:
		return false

	# Bloqueado por diálogo/menu da barraca/cutscene.
	if jogador.get("em_cutscene") == true:
		return false

	var dialogo: Node = get_tree().get_first_node_in_group("gerenciador_dialogo")
	if dialogo != null and dialogo.get("falando") == true:
		return false

	return true


# ============================================================
# LAYOUT
# ============================================================
func _recalcular_layout() -> void:
	if not is_instance_valid(_area):
		return
	var tela: Vector2 = get_viewport().get_visible_rect().size
	if tela.x <= 0.0 or tela.y <= 0.0:
		return
	_alvos = _calcular_alvos(tela)
	_area.queue_redraw()


func _calcular_alvos(tela: Vector2) -> Array[Dictionary]:
	var s: float = clampf(tela.y / 1080.0, 0.8, 1.6)

	var r_base: float = raio_stick_base * s
	var r_knob: float = raio_stick_knob * s
	var r_acao: float = raio_acao * s
	var r_sec: float = raio_secundaria * s
	var m: float = margem * s

	_stick_raio_base_atual = r_base
	_stick_raio_knob_atual = r_knob
	_stick_centro = Vector2(m + r_base, tela.y - m - r_base)
	# Se o stick não está sendo usado, mantém o knob no centro.
	if _stick_indice == -2:
		_stick_offset = Vector2.ZERO

	var alvos: Array[Dictionary] = []

	if mostrar_botao_pular:
		alvos.append({
			"id": "acao",
			"acao": "ui_accept",
			"centro": Vector2(tela.x - m - r_acao, tela.y - m - r_acao * 0.95),
			"raio": r_acao,
			"icone": "pular",
		})

	if mostrar_botao_interagir:
		alvos.append({
			"id": "interagir",
			"acao": "interagir",
			"centro": Vector2(tela.x - m - r_acao - r_sec * 1.8, tela.y - m - r_acao - r_sec * 1.5),
			"raio": r_sec,
			"icone": "interagir",
		})

	return alvos


# ============================================================
# ENTRADA
# ============================================================
func _alvo_em(posicao: Vector2) -> Dictionary:
	for alvo in _alvos:
		var centro: Vector2 = alvo["centro"]
		var raio: float = alvo["raio"]
		if posicao.distance_to(centro) <= raio:
			return alvo
	return {}


func _pressionar(indice: int, alvo: Dictionary) -> void:
	if alvo.is_empty():
		return
	if _pressionados.has(indice):
		_soltar(indice)
	_pressionados[indice] = {
		"id": alvo["id"],
		"acao": alvo["acao"],
	}
	_disparar(str(alvo["acao"]), true)
	_area.queue_redraw()


func _soltar(indice: int) -> void:
	if not _pressionados.has(indice):
		return
	var dados: Dictionary = _pressionados[indice]
	_pressionados.erase(indice)
	# Só solta a ação se nenhum outro dedo estiver usando a mesma ação.
	for resto in _pressionados.values():
		if str(resto["acao"]) == str(dados["acao"]):
			_area.queue_redraw()
			return
	_disparar(str(dados["acao"]), false)
	_area.queue_redraw()


func _mover_toque(indice: int, posicao: Vector2) -> void:
	var alvo: Dictionary = _alvo_em(posicao)
	if alvo.is_empty():
		return
	if _pressionados.has(indice):
		var atual: Dictionary = _pressionados[indice]
		if str(atual["id"]) == str(alvo["id"]):
			return
	_soltar(indice)
	_pressionar(indice, alvo)


func _ponto_no_stick(posicao: Vector2) -> bool:
	return posicao.distance_to(_stick_centro) <= _stick_raio_base_atual * 1.35


func _iniciar_stick(indice: int, posicao: Vector2) -> void:
	_stick_indice = indice
	_mover_stick(indice, posicao)


func _mover_stick(indice: int, posicao: Vector2) -> void:
	if indice != _stick_indice:
		return
	var delta: Vector2 = posicao - _stick_centro
	var limite: float = _stick_raio_base_atual - _stick_raio_knob_atual * 0.35
	if delta.length() > limite and limite > 0.0:
		delta = delta.normalized() * limite
	_stick_offset = delta
	_atualizar_acoes_stick()
	if is_instance_valid(_area):
		_area.queue_redraw()


func _soltar_stick(indice: int) -> void:
	if indice != _stick_indice:
		return
	_stick_indice = -2
	_stick_offset = Vector2.ZERO
	_atualizar_acoes_stick()
	if is_instance_valid(_area):
		_area.queue_redraw()


func _atualizar_acoes_stick() -> void:
	var limite: float = maxf(_stick_raio_base_atual - _stick_raio_knob_atual * 0.35, 1.0)
	var dir: Vector2 = _stick_offset / limite
	var morto: float = zona_morta_stick
	var desejado := {
		"ui_left": dir.x < -morto,
		"ui_right": dir.x > morto,
		"ui_up": dir.y < -morto,
		"ui_down": dir.y > morto,
	}
	for acao in desejado.keys():
		var quer: bool = desejado[acao]
		var atual: bool = bool(_stick_acoes.get(acao, false))
		if quer == atual:
			continue
		_stick_acoes[acao] = quer
		_disparar(str(acao), quer)


func _disparar(acao: String, pressionado: bool) -> void:
	if acao.is_empty():
		return
	var evento := InputEventAction.new()
	evento.action = acao
	evento.pressed = pressionado
	evento.strength = 1.0 if pressionado else 0.0
	Input.parse_input_event(evento)


func _liberar_todos() -> void:
	var acoes: Array[String] = []
	for dados in _pressionados.values():
		var acao: String = str(dados["acao"])
		if not acao in acoes:
			acoes.append(acao)
	_pressionados.clear()

	# Libera analógico
	if _stick_indice != -2 or _stick_offset != Vector2.ZERO:
		_stick_indice = -2
		_stick_offset = Vector2.ZERO
		for acao in _stick_acoes.keys():
			if bool(_stick_acoes[acao]):
				_stick_acoes[acao] = false
				if not acao in acoes:
					acoes.append(str(acao))

	for acao in acoes:
		_disparar(acao, false)
	if is_instance_valid(_area):
		_area.queue_redraw()


func _notification(que: int) -> void:
	if que == NOTIFICATION_APPLICATION_FOCUS_OUT or que == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_liberar_todos()


# ============================================================
# DESENHO
# ============================================================
func _desenhar(ci: Control) -> void:
	var fonte: Font = ThemeDB.fallback_font
	var alvos_desenhados: Dictionary = {}
	for dados in _pressionados.values():
		alvos_desenhados[str(dados["id"])] = true

	# Analógico
	if _stick_raio_base_atual > 0.0:
		var stick_ativo: bool = _stick_indice != -2
		var fundo_base: Color = cor_fundo
		fundo_base.a *= opacidade
		ci.draw_circle(_stick_centro, _stick_raio_base_atual, fundo_base)
		ci.draw_arc(_stick_centro, _stick_raio_base_atual, 0.0, TAU, 56, cor_borda, maxf(2.0, _stick_raio_base_atual * 0.03), true)
		# guia interna
		var cor_guia: Color = Color(cor_borda.r, cor_borda.g, cor_borda.b, cor_borda.a * 0.35)
		ci.draw_arc(_stick_centro, _stick_raio_base_atual * 0.45, 0.0, TAU, 40, cor_guia, maxf(1.5, _stick_raio_base_atual * 0.02), true)
		var pos_knob: Vector2 = _stick_centro + _stick_offset
		var fundo_knob: Color = cor_fundo_pressionado if stick_ativo else Color(cor_fundo.r + 0.08, cor_fundo.g + 0.08, cor_fundo.b + 0.1, cor_fundo.a)
		fundo_knob.a *= opacidade
		ci.draw_circle(pos_knob, _stick_raio_knob_atual, fundo_knob)
		ci.draw_arc(pos_knob, _stick_raio_knob_atual, 0.0, TAU, 48, cor_icone, maxf(2.0, _stick_raio_knob_atual * 0.05), true)

	for alvo in _alvos:
		var centro: Vector2 = alvo["centro"]
		var raio: float = alvo["raio"]
		var pressionado: bool = alvos_desenhados.has(str(alvo["id"]))
		var fundo: Color = cor_fundo_pressionado if pressionado else cor_fundo
		fundo.a *= opacidade
		ci.draw_circle(centro, raio, fundo)
		ci.draw_arc(centro, raio, 0.0, TAU, 48, cor_borda, maxf(2.0, raio * 0.035), true)

		match str(alvo["icone"]):
			"esq":
				_desenhar_triangulo(ci, centro, raio, Vector2.LEFT)
			"dir":
				_desenhar_triangulo(ci, centro, raio, Vector2.RIGHT)
			"cima":
				_desenhar_triangulo(ci, centro, raio, Vector2.UP)
			"baixo":
				_desenhar_triangulo(ci, centro, raio, Vector2.DOWN)
			"pular":
				_desenhar_triangulo(ci, centro - Vector2(0, raio * 0.14), raio, Vector2.UP)
				var tam: int = int(maxf(18.0, raio * 0.26))
				ci.draw_string(
					fonte,
					centro + Vector2(-raio, raio * 0.62),
					"PULAR",
					HORIZONTAL_ALIGNMENT_CENTER,
					raio * 2.0,
					tam,
					cor_icone
				)
			"interagir":
				var tam_e: int = int(maxf(30.0, raio * 0.82))
				ci.draw_string(
					fonte,
					centro + Vector2(-raio, raio * 0.30),
					"E",
					HORIZONTAL_ALIGNMENT_CENTER,
					raio * 2.0,
					tam_e,
					cor_icone
				)
				var tam_lbl: int = int(maxf(15.0, raio * 0.24))
				ci.draw_string(
					fonte,
					centro + Vector2(-raio, raio * 0.66),
					"AÇÃO",
					HORIZONTAL_ALIGNMENT_CENTER,
					raio * 2.0,
					tam_lbl,
					Color(cor_icone.r, cor_icone.g, cor_icone.b, cor_icone.a * 0.8)
				)


func _desenhar_triangulo(ci: Control, centro: Vector2, raio: float, direcao: Vector2) -> void:
	var perp: Vector2 = direcao.orthogonal()
	var p1: Vector2 = centro + direcao * raio * 0.52
	var p2: Vector2 = centro - direcao * raio * 0.30 + perp * raio * 0.40
	var p3: Vector2 = centro - direcao * raio * 0.30 - perp * raio * 0.40
	ci.draw_colored_polygon(PackedVector2Array([p1, p2, p3]), cor_icone)


# ============================================================
# ÁREA QUE CAPTA OS TOQUES (multitouch)
# ============================================================
class AreaToque extends Control:
	var pai

	func _input(event: InputEvent) -> void:
		if pai == null or not pai.ativo or not pai._visivel:
			return

		if event is InputEventScreenTouch:
			pai._ultimo_toque_ms = Time.get_ticks_msec()
			# Se o mouse emulado do toque foi processado antes do toque em si,
			# descarta esse "fantasma" para nao prender a acao.
			pai._pressionados.erase(-1)
			if event.pressed:
				var alvo: Dictionary = pai._alvo_em(event.position)
				if not alvo.is_empty():
					pai._pressionar(event.index, alvo)
					get_viewport().set_input_as_handled()
				elif pai._stick_indice == -2 and pai._ponto_no_stick(event.position):
					pai._iniciar_stick(event.index, event.position)
					get_viewport().set_input_as_handled()
			else:
				var tratou: bool = false
				if pai._pressionados.has(event.index):
					pai._soltar(event.index)
					tratou = true
				if pai._stick_indice == event.index:
					pai._soltar_stick(event.index)
					tratou = true
				if tratou:
					get_viewport().set_input_as_handled()
			return

		if event is InputEventScreenDrag:
			var tratou_drag: bool = false
			if pai._pressionados.has(event.index):
				pai._mover_toque(event.index, event.position)
				tratou_drag = true
			if pai._stick_indice == event.index:
				pai._mover_stick(event.index, event.position)
				tratou_drag = true
			if tratou_drag:
				get_viewport().set_input_as_handled()
			return

		if not pai.usar_mouse:
			return

		# No celular o toque tambem gera mouse emulado; ignora esse mouse fantasma.
		if Time.get_ticks_msec() - pai._ultimo_toque_ms < 150:
			return

		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				# Nunca aceita mouse enquanto um dedo esta nos controles.
				for chave in pai._pressionados.keys():
					if int(chave) >= 0:
						return
				if pai._stick_indice >= 0:
					return
				var alvo: Dictionary = pai._alvo_em(event.position)
				if not alvo.is_empty():
					pai._pressionar(-1, alvo)
					get_viewport().set_input_as_handled()
				elif pai._stick_indice == -2 and pai._ponto_no_stick(event.position):
					pai._iniciar_stick(-1, event.position)
					get_viewport().set_input_as_handled()
			else:
				var tratou_soltar: bool = false
				if pai._pressionados.has(-1):
					pai._soltar(-1)
					tratou_soltar = true
				if pai._stick_indice == -1:
					pai._soltar_stick(-1)
					tratou_soltar = true
				if tratou_soltar:
					get_viewport().set_input_as_handled()
			return

		if event is InputEventMouseMotion:
			if pai._pressionados.has(-1):
				pai._mover_toque(-1, event.position)
			if pai._stick_indice == -1:
				pai._mover_stick(-1, event.position)

	func _draw() -> void:
		if pai != null:
			pai._desenhar(self)
