extends Node2D

const ID_CUTSCENE_INICIAL: String = "cutscene_july_inicial"

@export_group("Referências da Fase")
@export var spell: CharacterBody2D
@export var july: CharacterBody2D
@export var cutscene_player: AnimationPlayer

@onready var som_fala: AudioStreamPlayer = $SomFala
@onready var hud_dialogo: CanvasLayer = $HUD_Dialogo
@onready var caixa_dialogo: PanelContainer = $HUD_Dialogo/CaixaDialogo
@onready var retrato: TextureRect = $HUD_Dialogo/CaixaDialogo/HBoxContainer/Retrato
@onready var texto_fala: RichTextLabel = $HUD_Dialogo/CaixaDialogo/HBoxContainer/TextoFala
@onready var barra_topo: ColorRect = $HUD_Dialogo/BarraTopo
@onready var barra_base: ColorRect = $HUD_Dialogo/BarraBase
@onready var texto_prosseguir: Label = get_node_or_null("HUD_Dialogo/CaixaDialogo/CamadaAviso/TextoProsseguir") as Label

# =========================
# ROSTOS DA JULY
# =========================
@export_group("Expressões da July")
@export var rosto_july_normal: Texture2D
@export var rosto_july_assustada: Texture2D
@export var rosto_july_feliz: Texture2D
@export var rosto_july_megaF: Texture2D
@export var rosto_july_passifica: Texture2D
@export var rosto_july_pistola: Texture2D
@export var rosto_july_preocupada: Texture2D
@export var rosto_july_zangada: Texture2D

# =========================
# FALAS DA CUTSCENE INICIAL
# =========================
@export_group("Cutscene Inicial")
@export var tocar_intro_ao_iniciar: bool = true
@export_multiline var textos_intro: Array[String] = [
	"Ai! Que susto!",
	"O que é você?",
	"Você, não tem nome?",
	"Já SEI!!, vou te chamar de SPELL.",
	"Gostou?, que bom."
]
@export var expressoes_intro: Array[String] = [
	"assustada",
	"normal",
	"normal",
	"feliz",
	"megaF"
]



# =========================
# CONFIGURAÇÕES DE PULO, VOZ E CÂMERA FAROESTE
# =========================
@export_group("Configurações de Diálogo")
@export var tempo_segurar_pular_tudo: float = 0.65
@export var sons_voz: Array[AudioStream] = []
@export_range(-40.0, 6.0) var volume_voz_db: float = -22.0
@export_range(1, 10) var toques_min_por_dialogo: int = 2
@export_range(1, 10) var toques_max_por_dialogo: int = 3

@export_group("Câmera e Cinema (Faroeste)")
@export var zoom_cutscene: Vector2 = Vector2(1.1, 1.1)
@export var intensidade_balanco: float = 4.5
@export var velocidade_balanco: float = 2.2
@export_range(0.0, 0.35, 0.005) var proporcao_altura_barra_cinema: float = 0.111

@export_group("Encontro com a July")
@export var margem_fora_camera: float = 80.0
@export var distancia_parada_spell: float = 300.0
@export var velocidade_chegada_july: float = 220.0

@export_group("Tutorial Movimento (ap?s intro)")
@export var mostrar_tutorial_movimento: bool = true
@export var textura_tecla_a: Texture2D
@export var textura_tecla_d: Texture2D
@export var textura_seta_verificado: Texture2D
@export_multiline var texto_tutorial_movimento: String = "Use A e D para se mover"

@export_group("Toque (Celular)")
@export_multiline var texto_tutorial_movimento_toque: String = "Use os botões da tela para se mover"
@export var rotulo_esquerda_toque: String = "ESQ"
@export var rotulo_direita_toque: String = "DIR"

var falas: Array[Dictionary] = []
var indice_fala: int = 0
var falando: bool = false
var _em_cutscene_ativa: bool = false
var _em_cutscene_animada: bool = false

# Controle do botão Espaço (clique vs segurar)
var _espaco_pressionado_antes: bool = false
var _tempo_segurando_espaco: float = 0.0
var _ja_pulou_neste_aperto: bool = false

# Controle do toque na tela (avançar vs segurar para pular)
var _toque_pressionado: bool = false
var _toque_indice: int = -1
var _tempo_segurando_toque: float = 0.0
var _ja_pulou_neste_toque: bool = false
# O toque também gera um clique de mouse emulado (emulate_mouse_from_touch).
# Esta guarda evita avançar duas falas com o mesmo toque.
var _bloquear_mouse_ate_ms: int = 0
const GUARDA_MOUSE_EMULADO_MS: int = 100

# Controle de digitação e som
var _ultimo_char_som: int = -1
var _tween_digitacao: Tween = null
var _digitando: bool = false
var _dialogo_ativo_voz: bool = false
var _total_chars_dialogo: int = 0
var _chars_revelados_dialogo: int = 0
var _alvos_toque: Array[int] = []
var _proximo_alvo: int = 0
var _ultimo_som_voz: AudioStream = null
# Blips por fala: 1 obrigatório, no máximo 3, até o fim de cada fala
var _alvos_fala_atual: Array[int] = []
var _proximo_alvo_fala: int = 0


# Elementos de cinema e câmera
var _pos_topo_visivel: Vector2 = Vector2.ZERO
var _pos_base_visivel: Vector2 = Vector2.ZERO
var _altura_barra_cinema: float = 120.0
var _camera_spell: Camera2D
var _zoom_original: Vector2 = Vector2(0.8, 0.8)
var _offset_original: Vector2 = Vector2.ZERO
var _tempo_balanco: float = 0.0

# Tutorial de movimento
var _tutorial_movimento_ativo: bool = false
var _camada_tutorial_mov: CanvasLayer
var _check_a: Control
var _check_d: Control
var _moveu_a: bool = false
var _moveu_d: bool = false

func _ready() -> void:
	caixa_dialogo.visible = false
	add_to_group("gerenciador_dialogo")
	_configurar_barras_cinema()
	_preparar_barras_cinema()
	_configurar_dica_toque()
	if not get_viewport().size_changed.is_connected(_ao_redimensionar_tela):
		get_viewport().size_changed.connect(_ao_redimensionar_tela)
	
	if spell != null and spell.has_node("Camera2D"):
		_camera_spell = spell.get_node("Camera2D")
		_zoom_original = _camera_spell.zoom
		_offset_original = _camera_spell.offset

	if cutscene_player != null and not cutscene_player.animation_finished.is_connected(_on_cutscene_animation_finished):
		cutscene_player.animation_finished.connect(_on_cutscene_animation_finished)

	# A abertura animada só acontece uma vez, mesmo depois de sair e voltar à fase.
	if cutscene_player != null and spell != null and (Jogo.tocar_intro_principal or (tocar_intro_ao_iniciar and not Jogo.gatilho_foi_concluido(ID_CUTSCENE_INICIAL))):
		spell.em_cutscene = true
		spell.sprite.flip_h = false
		_em_cutscene_animada = true
		ativar_modo_cinema(true)
		cutscene_player.play("intro_july")
		Jogo.tocar_intro_principal = false

func _on_cutscene_animation_finished(nome_animacao: StringName) -> void:
	if nome_animacao == &"intro_july":
		Jogo.marcar_gatilho_concluido(ID_CUTSCENE_INICIAL)
		if july != null:
			july.iniciar_espera_movimento()
		_tentar_mostrar_tutorial_movimento()


func _process(delta: float) -> void:
	if _tutorial_movimento_ativo:
		_atualizar_tutorial_movimento()

	if _em_cutscene_ativa and _camera_spell != null:
		_tempo_balanco += delta * velocidade_balanco
		var balanco_x: float = sin(_tempo_balanco) * intensidade_balanco
		var balanco_y: float = cos(_tempo_balanco * 1.4) * (intensidade_balanco * 0.6)
		_camera_spell.offset = _offset_original + Vector2(balanco_x, balanco_y)

	if not _em_cutscene_ativa:
		return

	if _toque_pressionado and falando:
		_tempo_segurando_toque += delta
		if _tempo_segurando_toque >= tempo_segurar_pular_tudo and not _ja_pulou_neste_toque:
			_ja_pulou_neste_toque = true
			pular_toda_a_cena()

	var espaco_atual: bool = Input.is_action_pressed("ui_accept") or Input.is_physical_key_pressed(KEY_SPACE)

	if espaco_atual:
		if not _espaco_pressionado_antes:
			_tempo_segurando_espaco = 0.0
			_ja_pulou_neste_aperto = false
		else:
			_tempo_segurando_espaco += delta
			if _tempo_segurando_espaco >= tempo_segurar_pular_tudo and not _ja_pulou_neste_aperto:
				_ja_pulou_neste_aperto = true
				pular_toda_a_cena()
	else:
		if _espaco_pressionado_antes and not _ja_pulou_neste_aperto and falando:
			_tratar_clique_avancar_fala()
		_tempo_segurando_espaco = 0.0

	_espaco_pressionado_antes = espaco_atual

func _unhandled_input(event: InputEvent) -> void:
	# No celular, um toque avança a fala; segurar pula a cena inteira.
	if event is InputEventScreenTouch:
		if not _em_cutscene_ativa or not falando:
			return
		if event.pressed:
			_toque_pressionado = true
			_toque_indice = event.index
			_tempo_segurando_toque = 0.0
			_ja_pulou_neste_toque = false
			_bloquear_mouse_ate_ms = Time.get_ticks_msec() + GUARDA_MOUSE_EMULADO_MS
			_tratar_clique_avancar_fala()
		else:
			if event.index == _toque_indice:
				_toque_pressionado = false
				_toque_indice = -1
		get_viewport().set_input_as_handled()
		return

	# No PC, o clique do mouse também avança.
	if not _em_cutscene_ativa or not falando:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# Ignora o clique de mouse emulado que o toque gera no celular.
		if Time.get_ticks_msec() < _bloquear_mouse_ate_ms:
			return
		_tratar_clique_avancar_fala()
		get_viewport().set_input_as_handled()

func _tratar_clique_avancar_fala() -> void:
	if _digitando and _tween_digitacao != null and _tween_digitacao.is_valid():
		_tween_digitacao.kill()
		_dialogo_ativo_voz = false
		_revelar_ate(texto_fala.get_total_character_count())
		_digitando = false
		return

	indice_fala += 1
	if indice_fala < falas.size():
		mostrar_fala_atual()
	else:
		encerrar_dialogo()

func pular_toda_a_cena() -> void:
	if _em_cutscene_animada:
		Jogo.marcar_gatilho_concluido(ID_CUTSCENE_INICIAL)
	if _tween_digitacao != null and _tween_digitacao.is_valid():
		_tween_digitacao.kill()

	if falando and caixa_dialogo.visible:
		_dialogo_ativo_voz = false
		_revelar_ate(texto_fala.get_total_character_count())
	_dialogo_ativo_voz = false
	_alvos_toque.clear()
	_alvos_fala_atual.clear()
	_proximo_alvo_fala = 0

	falando = false
	_digitando = false
	caixa_dialogo.visible = false
	
	var era_intro_animada := _em_cutscene_animada
	if _em_cutscene_animada and cutscene_player != null:
		var fim_animacao: float = cutscene_player.current_animation_length
		cutscene_player.seek(fim_animacao, true)
		cutscene_player.stop()
	
	_em_cutscene_animada = false
	ativar_modo_cinema(false)
	
	if spell != null:
		spell.em_cutscene = false
	if july != null:
		july.cancelar_caminhada()
		july.em_cutscene = false
		july.velocity = Vector2.ZERO
		july.tocar_animacao("idle")
	if era_intro_animada:
		call_deferred("_tentar_mostrar_tutorial_movimento")

func _configurar_barras_cinema() -> void:
	var tela: Vector2 = get_viewport().get_visible_rect().size
	_altura_barra_cinema = tela.y * proporcao_altura_barra_cinema
	if barra_topo != null:
		barra_topo.scale = Vector2.ONE
		barra_topo.anchor_left = 0.0
		barra_topo.anchor_right = 1.0
		barra_topo.anchor_top = 0.0
		barra_topo.anchor_bottom = 0.0
		barra_topo.offset_left = 0.0
		barra_topo.offset_right = 0.0
		barra_topo.offset_top = 0.0
		barra_topo.offset_bottom = _altura_barra_cinema
	if barra_base != null:
		barra_base.scale = Vector2.ONE
		barra_base.anchor_left = 0.0
		barra_base.anchor_right = 1.0
		barra_base.anchor_top = 1.0
		barra_base.anchor_bottom = 1.0
		barra_base.offset_left = 0.0
		barra_base.offset_right = 0.0
		barra_base.offset_top = -_altura_barra_cinema
		barra_base.offset_bottom = 0.0
	# A caixa de diálogo acompanha a barra de cima, sem ficar coberta por ela.
	if caixa_dialogo != null:
		caixa_dialogo.offset_top = _altura_barra_cinema + 1.0
		caixa_dialogo.offset_bottom = caixa_dialogo.offset_top + 220.0

func _ao_redimensionar_tela() -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return
	_configurar_barras_cinema()
	_preparar_barras_cinema()
	if _em_cutscene_ativa:
		if barra_topo != null:
			barra_topo.visible = true
			barra_topo.position = _pos_topo_visivel
		if barra_base != null:
			barra_base.visible = true
			barra_base.position = _pos_base_visivel

func _preparar_barras_cinema() -> void:
	var tela: Vector2 = get_viewport().get_visible_rect().size
	_pos_topo_visivel = Vector2.ZERO
	_pos_base_visivel = Vector2(0.0, tela.y - _altura_barra_cinema)
	if barra_topo != null:
		barra_topo.position.y = _pos_topo_visivel.y - _altura_barra_cinema
		barra_topo.visible = false
		
	if barra_base != null:
		barra_base.position.y = _pos_base_visivel.y + _altura_barra_cinema
		barra_base.visible = false

func ativar_modo_cinema(ativar: bool) -> void:
	_em_cutscene_ativa = ativar
	var tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	
	if ativar:
		if barra_topo != null:
			barra_topo.visible = true
			barra_topo.modulate.a = 1.0
			tween.tween_property(barra_topo, "position:y", _pos_topo_visivel.y, 0.4)
		if barra_base != null:
			barra_base.visible = true
			barra_base.modulate.a = 1.0
			tween.tween_property(barra_base, "position:y", _pos_base_visivel.y, 0.4)
		if _camera_spell != null:
			tween.tween_property(_camera_spell, "zoom", zoom_cutscene, 0.6)
	else:
		if barra_topo != null:
			tween.tween_property(barra_topo, "position:y", _pos_topo_visivel.y - _altura_barra_cinema, 0.4)
			tween.tween_property(barra_topo, "modulate:a", 0.0, 0.4)
		if barra_base != null:
			tween.tween_property(barra_base, "position:y", _pos_base_visivel.y + _altura_barra_cinema, 0.4)
			tween.tween_property(barra_base, "modulate:a", 0.0, 0.4)
		if _camera_spell != null:
			tween.tween_property(_camera_spell, "zoom", _zoom_original, 0.5)
			tween.tween_property(_camera_spell, "offset", _offset_original, 0.3)
		
		tween.chain().tween_callback(func():
			if not _em_cutscene_ativa:
				if barra_topo != null: barra_topo.visible = false
				if barra_base != null: barra_base.visible = false
		)
func obter_rosto(nome_expressao: String) -> Texture2D:
	var mapa_rostos: Dictionary = {
		"normal": rosto_july_normal,
		"assustada": rosto_july_assustada,
		"feliz": rosto_july_feliz,
		"megaF": rosto_july_megaF,
		"passifica": rosto_july_passifica,
		"pistola": rosto_july_pistola,
		"preocupada": rosto_july_preocupada,
		"zangada": rosto_july_zangada
	}
	return mapa_rostos.get(nome_expressao, rosto_july_normal)

func montar_lista_falas(textos: Array[String], expressoes: Array[String]) -> Array[Dictionary]:
	var lista_formatada: Array[Dictionary] = []
	for i in range(textos.size()):
		var exp_nome: String = expressoes[i] if i < expressoes.size() else "normal"
		lista_formatada.append({
			"rosto": obter_rosto(exp_nome),
			"texto": textos[i]
		})
	return lista_formatada

func iniciar_conversa_july() -> void:
	if falando or not _em_cutscene_ativa:
		return
	if cutscene_player != null:
		cutscene_player.pause()
	falas = montar_lista_falas(textos_intro, expressoes_intro)
	abrir_caixa()

func _calcular_borda_esquerda_camera() -> float:
	var largura_tela: float = get_viewport_rect().size.x
	if _camera_spell != null:
		# Usa o menor zoom entre o atual e o da cutscene para garantir que ela nasça fora mesmo antes do zoom terminar
		var zoom_ref: float = minf(_camera_spell.zoom.x, zoom_cutscene.x)
		var centro_x: float = _camera_spell.get_screen_center_position().x
		var metade_visivel: float = (largura_tela * 0.5) / maxf(zoom_ref, 0.1)
		return centro_x - metade_visivel - margem_fora_camera
	return spell.global_position.x - (largura_tela * 0.6) - margem_fora_camera

func iniciar_encontro_area(novas_falas: Array[Dictionary], _vir_da_esquerda: bool = true) -> void:
	if spell == null or july == null:
		return
		
	_em_cutscene_animada = false
	spell.em_cutscene = true
	july.em_cutscene = true
	july.velocity = Vector2.ZERO
	ativar_modo_cinema(true)
	
	# Nasce fora da borda esquerda real da câmera e para a 100px à esquerda do Spell
	var pos_inicial_x: float = _calcular_borda_esquerda_camera()
	var pos_final_x: float = spell.global_position.x - distancia_parada_spell
	
	# Garante que o ponto inicial fique sempre à esquerda do ponto de parada
	if pos_inicial_x > pos_final_x - 150.0:
		pos_inicial_x = pos_final_x - 150.0
	
	var pos_inicial_y: float = _encontrar_y_chao(pos_inicial_x, spell.global_position.y)
	
	july.global_position = Vector2(pos_inicial_x, pos_inicial_y)
	july.olhar_para_direita()
	spell.sprite.flip_h = true # Spell vira para a esquerda para olhar para ela
	
	# Manda a July caminhar usando física e colisão de chão até parar a 100px do Spell
	july.caminhar_ate_x(pos_final_x, velocidade_chegada_july)
	await july.chegou_ao_destino
	
	if not _em_cutscene_ativa:
		return
		
	july.tocar_animacao("idle")
	# A July fica parada no ponto de chegada até o jogador pressionar A ou D
	# (igual ao comportamento após a animação de intro).
	if july != null:
		july.iniciar_espera_movimento()
	falas = novas_falas
	abrir_caixa()

func _encontrar_y_chao(pos_x: float, y_referencia: float) -> float:
	var espaco: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var de := Vector2(pos_x, y_referencia - 400.0)
	var ate := Vector2(pos_x, y_referencia + 600.0)
	var consulta := PhysicsRayQueryParameters2D.create(de, ate)
	if july != null:
		consulta.exclude = [july.get_rid()]
	if spell != null:
		consulta.exclude.append(spell.get_rid())
	
	var resultado: Dictionary = espaco.intersect_ray(consulta)
	if not resultado.is_empty():
		return resultado.position.y - 2.0
	return y_referencia

func abrir_caixa() -> void:
	indice_fala = 0
	falando = true
	_iniciar_plano_sons_dialogo()
	caixa_dialogo.visible = true
	mostrar_fala_atual()

func _iniciar_plano_sons_dialogo() -> void:
	# Planejamento global antigo removido: os blips agora são planejados por fala
	# em mostrar_fala_atual() (1 obrigatório, no máximo 3, até o fim de cada fala).
	_dialogo_ativo_voz = false
	_chars_revelados_dialogo = 0
	_alvos_toque.clear()
	_proximo_alvo = 0
	_total_chars_dialogo = 0
	_ultimo_som_voz = null
	_alvos_fala_atual.clear()
	_proximo_alvo_fala = 0

func mostrar_fala_atual() -> void:
	var dados = falas[indice_fala]
	retrato.texture = dados["rosto"]
	texto_fala.text = dados["texto"]
	
	var total_letras: int = texto_fala.get_total_character_count()
	texto_fala.visible_characters = 0
	_ultimo_char_som = -1
	_digitando = true

	# Planeja os blips desta fala: 1 obrigatório, no máximo 3, até o fim da fala.
	_alvos_fala_atual.clear()
	_proximo_alvo_fala = 0
	_dialogo_ativo_voz = false
	if not sons_voz.is_empty() and total_letras > 0:
		var parsed: String = texto_fala.get_parsed_text()
		var candidatos: Array[int] = []
		for i in range(total_letras):
			var ch: String = ""
			if i < parsed.length():
				ch = parsed.substr(i, 1)
			if not ch.strip_edges().is_empty():
				candidatos.append(i + 1)
		if not candidatos.is_empty():
			var max_blips: int = mini(3, candidatos.size())
			var min_blips: int = 1
			var qtd: int = randi_range(min_blips, max_blips)
			var pool: Array[int] = candidatos.duplicate()
			var escolhidos: Array[int] = []
			while escolhidos.size() < qtd and not pool.is_empty():
				var idx: int = randi() % pool.size()
				escolhidos.append(pool[idx])
				pool.remove_at(idx)
			escolhidos.sort()
			_alvos_fala_atual = escolhidos
			_dialogo_ativo_voz = true
	
	if _tween_digitacao != null and _tween_digitacao.is_valid():
		_tween_digitacao.kill()
		
	var duracao: float = clampf(total_letras * 0.03, 0.3, 1.2)
	_tween_digitacao = create_tween()
	_tween_digitacao.tween_method(_atualizar_digitacao_com_som, 0, total_letras, duracao)
	_tween_digitacao.finished.connect(func(): _digitando = false)

func _atualizar_digitacao_com_som(qtd_atual: int) -> void:
	_revelar_ate(qtd_atual)


func _revelar_ate(qtd_atual: int) -> void:
	var total: int = texto_fala.get_total_character_count()
	qtd_atual = clampi(qtd_atual, 0, total)
	texto_fala.visible_characters = qtd_atual

	while _dialogo_ativo_voz and _proximo_alvo_fala < _alvos_fala_atual.size() and qtd_atual >= _alvos_fala_atual[_proximo_alvo_fala]:
		_tocar_bip_voz()
		_proximo_alvo_fala += 1
		if _proximo_alvo_fala >= _alvos_fala_atual.size():
			_dialogo_ativo_voz = false

	_ultimo_char_som = maxi(_ultimo_char_som, qtd_atual - 1)

func _tocar_bip_voz() -> void:
	if som_fala == null or sons_voz.is_empty():
		return
	var stream: AudioStream = sons_voz.pick_random()
	if stream == null:
		return
	if sons_voz.size() > 1:
		var tentativas: int = 0
		while stream == _ultimo_som_voz and tentativas < 8:
			stream = sons_voz.pick_random()
			tentativas += 1
	_ultimo_som_voz = stream
	som_fala.stream = stream
	som_fala.volume_db = volume_voz_db
	som_fala.pitch_scale = randf_range(0.95, 1.12)
	som_fala.play()

func encerrar_dialogo() -> void:
	_dialogo_ativo_voz = false
	_alvos_toque.clear()
	_alvos_fala_atual.clear()
	_proximo_alvo_fala = 0
	falando = false
	_digitando = false
	caixa_dialogo.visible = false
	ativar_modo_cinema(false)
	
	if _em_cutscene_animada and cutscene_player != null:
		cutscene_player.play()
	else:
		if spell != null: spell.em_cutscene = false
		if july != null: july.em_cutscene = false


func _tentar_mostrar_tutorial_movimento() -> void:
	if not mostrar_tutorial_movimento:
		return
	if Jogo.gatilho_foi_concluido("tutorial_movimento_concluido"):
		return
	if _tutorial_movimento_ativo:
		return
	# Aguarda um frame para garantir que o controle voltou ao jogador
	await get_tree().process_frame
	if spell != null and spell.em_cutscene:
		# espera a cutscene terminar de verdade
		var t := 0.0
		while spell.em_cutscene and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()
	_mostrar_tutorial_movimento()


func _mostrar_tutorial_movimento() -> void:
	if _tutorial_movimento_ativo:
		return
	_tutorial_movimento_ativo = true
	_moveu_a = false
	_moveu_d = false
	var em_toque: bool = _em_dispositivo_de_toque()

	_camada_tutorial_mov = CanvasLayer.new()
	_camada_tutorial_mov.name = "TutorialMovimento"
	_camada_tutorial_mov.layer = 120
	add_child(_camada_tutorial_mov)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camada_tutorial_mov.add_child(root)

	var painel := PanelContainer.new()
	painel.anchor_left = 0.5
	painel.anchor_right = 0.5
	painel.anchor_top = 1.0
	painel.anchor_bottom = 1.0
	painel.offset_left = -280
	painel.offset_right = 280
	# Fica acima dos controles virtuais (D-pad/botões ocupam a parte inferior).
	painel.offset_top = -560
	painel.offset_bottom = -340
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0, 0, 0, 0.62)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(16)
	painel.add_theme_stylebox_override("panel", estilo)
	root.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = texto_tutorial_movimento_toque if em_toque else texto_tutorial_movimento
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titulo.add_theme_font_size_override("font_size", 30)
	titulo.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(titulo)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 60)
	vbox.add_child(hbox)

	var letra_esq: String = rotulo_esquerda_toque if em_toque else "A"
	var letra_dir: String = rotulo_direita_toque if em_toque else "D"
	_check_a = _criar_slot_tecla(hbox, letra_esq, textura_tecla_a, em_toque)
	_check_d = _criar_slot_tecla(hbox, letra_dir, textura_tecla_d, em_toque)

	var dica := Label.new()
	dica.text = "Toque nos botões para continuar" if em_toque else "Mova-se para continuar"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 22)
	dica.add_theme_color_override("font_color", Color(0.9, 0.9, 0.7))
	vbox.add_child(dica)

	set_process(true)


func _em_dispositivo_de_toque() -> bool:
	if OS.get_environment("FORCAR_CONTROLES") == "1":
		return true
	return (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)


func _configurar_dica_toque() -> void:
	if texto_prosseguir == null:
		return
	if _em_dispositivo_de_toque():
		texto_prosseguir.text = "[Toque] Avançar  |  [Segure] Pular"
		texto_prosseguir.add_theme_font_size_override("font_size", 26)
	else:
		texto_prosseguir.text = "[Espaço] Avançar  |  [Segurar Espaço] Pular"


func _criar_slot_tecla(pai: Control, letra: String, tex: Texture2D, em_toque: bool = false) -> Control:
	var slot := VBoxContainer.new()
	slot.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.add_theme_constant_override("separation", 6)
	pai.add_child(slot)

	if tex != null:
		var img := TextureRect.new()
		img.texture = tex
		img.custom_minimum_size = Vector2(96, 96)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		slot.add_child(img)
	else:
		var lbl := Label.new()
		lbl.text = letra
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 44 if em_toque else 56)
		lbl.add_theme_color_override("font_color", Color.WHITE)
		slot.add_child(lbl)

	var marca := TextureRect.new()
	marca.name = "Marca"
	marca.custom_minimum_size = Vector2(32, 32)
	marca.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	marca.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	marca.modulate.a = 0.0
	if textura_seta_verificado != null:
		marca.texture = textura_seta_verificado
	slot.add_child(marca)

	# fallback de texto para check quando n?o houver imagem
	var check_lbl := Label.new()
	check_lbl.name = "CheckLbl"
	check_lbl.text = "OK"
	check_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	check_lbl.add_theme_font_size_override("font_size", 20)
	check_lbl.add_theme_color_override("font_color", Color(0.3, 1.0, 0.4))
	check_lbl.modulate.a = 0.0
	slot.add_child(check_lbl)

	return slot


func _marcar_tecla(slot: Control) -> void:
	if slot == null:
		return
	var marca := slot.get_node_or_null("Marca") as TextureRect
	if marca != null and marca.texture != null:
		marca.modulate.a = 1.0
	var check_lbl := slot.get_node_or_null("CheckLbl") as Label
	if check_lbl != null:
		# s? mostra texto se n?o houver textura de verificado
		if textura_seta_verificado == null:
			check_lbl.modulate.a = 1.0


func _atualizar_tutorial_movimento() -> void:
	if not _tutorial_movimento_ativo:
		return
	if Input.is_action_pressed("ui_left") or Input.is_physical_key_pressed(KEY_A):
		if not _moveu_a:
			_moveu_a = true
			_marcar_tecla(_check_a)
	if Input.is_action_pressed("ui_right") or Input.is_physical_key_pressed(KEY_D):
		if not _moveu_d:
			_moveu_d = true
			_marcar_tecla(_check_d)
	if _moveu_a and _moveu_d:
		_tutorial_movimento_ativo = false
		Jogo.marcar_gatilho_concluido("tutorial_movimento_concluido")
		if july != null:
			july.liberar_movimento()
		await get_tree().create_timer(0.6).timeout
		if is_instance_valid(_camada_tutorial_mov):
			_camada_tutorial_mov.queue_free()
