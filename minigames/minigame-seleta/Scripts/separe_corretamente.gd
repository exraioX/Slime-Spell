extends Node2D

@export_group("Cenas e Transição")
@export var cena_material: PackedScene = preload("res://minigames/minigame-seleta/Cenas/material_reciclavel.tscn")
@export_file("*.tscn") var cena_mundo_principal: String = "res://Cenas/principal.tscn"

@export_group("Áudio")
@export var musica_fundo: AudioStream
@export_range(-40.0, 6.0) var volume_musica_fundo_db: float = -8.0
@export var som_acerto: AudioStream
@export var som_erro: AudioStream
@export_range(-40.0, 6.0) var volume_som_db: float = 0.0

@export_group("Tutorial")
@export_multiline var texto_tutorial: String = "Separe os materiais recicláveis na lixeira correta.\nUse E para pegar e depositar na lixeira certa.\nAtenção ao pedido na tela!"
@export_multiline var texto_tutorial_toque: String = "Separe os materiais recicláveis na lixeira correta.\nToque no botão E para pegar o lixo e para colocar na lixeira certa.\nAtenção ao pedido na tela!"
@export var imagem_tutorial: Texture2D

@export_group("Regras das Fases")
@export var total_fases: int = 3
@export var pedidos_por_fase: int = 3

@export_group("Câmera (tela travada)")
@export var largura_referencia: float = 1920.0
@export var altura_referencia: float = 1080.0

@onready var spell: CharacterBody2D = $spell
@onready var ponto_spawn: Marker2D = $PontoSpawnEsteira
@onready var esteira_animada: ColorRect = $Esteira/EsteiraAnimada
@onready var timer_spawn: Timer = $Esteira/TimerSpawn
@onready var label_pedidos: Label = $HUD/LabelPedidos
@onready var label_tempo: Label = $HUD/LabelTempo
@onready var box_inventario: HBoxContainer = $HUD/InventarioVisual
@onready var camera: Camera2D = $Camera2D
@onready var no_lixeiras: Node2D = $Lixeiras

const PASTA_BASE: String = "res://lixos/lixos-minigame/"
# Largura visível da esteira em px; converte a velocidade do jogo em UV/s no shader.
const LARGURA_ESTEIRA: float = 1917.0
const NOMES_BONITOS: Dictionary = {
	"plastico": "Plástico",
	"papel": "Papel",
	"metal": "Metal",
	"vidro": "Vidro"
}

var _banco_texturas: Dictionary = {
	"plastico": [],
	"papel": [],
	"metal": [],
	"vidro": []
}

var fase_atual: int = 1
var pedidos_concluidos_na_fase: int = 0
var pedidos_restantes: Dictionary = {}
var pontuacao_total: int = 0

var tempo_restante: float = 240.0
var velocidade_esteira_atual: float = 180.0
var pausado_entre_fases: bool = false
var jogo_finalizado: bool = false

var _player_musica: AudioStreamPlayer
var _player_som: AudioStreamPlayer
var _material_esteira: ShaderMaterial
var _offset_esteira: float = 0.0

func _ready() -> void:
	_carregar_texturas_das_pastas()
	_conectar_todas_lixeiras()

	_garantir_fundo_preto()
	if not get_viewport().size_changed.is_connected(_ajustar_camera):
		get_viewport().size_changed.connect(_ajustar_camera)
	_ajustar_camera()

	if esteira_animada != null:
		_material_esteira = esteira_animada.material as ShaderMaterial

	if musica_fundo != null:
		_player_musica = AudioStreamPlayer.new()
		_player_musica.stream = musica_fundo
		_player_musica.volume_db = volume_musica_fundo_db
		add_child(_player_musica)
		_player_musica.finished.connect(_repetir_musica_fundo)
		_player_musica.play()

	_player_som = AudioStreamPlayer.new()
	_player_som.volume_db = volume_som_db
	add_child(_player_som)

	if spell != null and spell.has_signal("inventario_atualizado"):
		spell.inventario_atualizado.connect(_atualizar_hud_inventario)

	timer_spawn.timeout.connect(_gerar_material)
	_mostrar_tutorial()

func _repetir_musica_fundo() -> void:
	if _player_musica != null and _player_musica.stream != null:
		_player_musica.play()

func _conectar_todas_lixeiras() -> void:
	# Busca tanto pelo grupo quanto percorrendo os filhos de "Lixeiras" para nunca falhar
	var candidatas: Array[Node] = []
	candidatas.append_array(get_tree().get_nodes_in_group("lixeira"))
	if has_node("Lixeiras"):
		candidatas.append_array($Lixeiras.get_children())

	for no in candidatas:
		if no.has_signal("material_despejado"):
			if not no.material_despejado.is_connected(_ao_despejar_na_lixeira):
				no.material_despejado.connect(_ao_despejar_na_lixeira)

func _iniciar_fase(numero_fase: int) -> void:
	fase_atual = numero_fase
	pedidos_concluidos_na_fase = 0
	pausado_entre_fases = false

	# Dificuldade progressiva a cada fase
	match fase_atual:
		1:
			tempo_restante = 240.0
			velocidade_esteira_atual = 180.0
			timer_spawn.wait_time = 1.8
		2:
			tempo_restante = 180.0
			velocidade_esteira_atual = 240.0
			timer_spawn.wait_time = 1.4
		_:
			tempo_restante = 140.0
			velocidade_esteira_atual = 310.0
			timer_spawn.wait_time = 1.1

	_sortear_novo_pedido()
	_atualizar_hud_pedidos()
	timer_spawn.start()
	_gerar_material()

func _process(delta: float) -> void:
	# Scroll UV linear e contínuo: a esteira nunca para, nem no tutorial/entre fases.
	# A velocidade é lida a cada quadro, então acompanha as melhorias de dificuldade.
	_offset_esteira = fposmod(_offset_esteira + (velocidade_esteira_atual * delta) / LARGURA_ESTEIRA, 1.0)
	if _material_esteira != null:
		_material_esteira.set_shader_parameter("offset_uv", _offset_esteira)

	if jogo_finalizado or pausado_entre_fases:
		return

	tempo_restante -= delta
	if tempo_restante <= 0.0:
		tempo_restante = 0.0
		_encerrar_por_tempo()

	var minutos: int = int(tempo_restante) / 60
	var segundos: int = int(tempo_restante) % 60
	if label_tempo != null:
		label_tempo.text = "Fase %d/%d | Tempo: %02d:%02d | Pts: %d" % [
			fase_atual, total_fases, minutos, segundos, pontuacao_total
		]

func _sortear_novo_pedido() -> void:
	pedidos_restantes.clear()
	var categorias: Array = ["plastico", "papel", "metal", "vidro"]
	categorias.shuffle()
	
	# Quantidade aumenta progressivamente conforme a fase
	var min_qtd: int = 1 + fase_atual
	var max_qtd: int = 3 + fase_atual
	
	for i in range(2):
		var cat: String = categorias[i]
		pedidos_restantes[cat] = randi_range(min_qtd, max_qtd)

func _carregar_texturas_das_pastas() -> void:
	for categoria in _banco_texturas.keys():
		var caminho_pasta: String = PASTA_BASE + str(categoria)
		var arquivos: PackedStringArray = PackedStringArray()

		# Em export (web), DirAccess pode não listar como no editor.
		if ResourceLoader.has_method("list_directory"):
			arquivos = ResourceLoader.list_directory(caminho_pasta)
		if arquivos.is_empty():
			var dir := DirAccess.open(caminho_pasta)
			if dir != null:
				dir.list_dir_begin()
				var arquivo: String = dir.get_next()
				while arquivo != "":
					if not dir.current_is_dir():
						arquivos.append(arquivo)
					arquivo = dir.get_next()
				dir.list_dir_end()

		for arquivo in arquivos:
			if arquivo == "" or arquivo.ends_with(".import") or arquivo.ends_with(".remap"):
				continue
			var nome: String = arquivo.get_file()
			# Pula diretórios (list_directory pode incluir com /)
			if nome.is_empty():
				continue
			var caminho: String = caminho_pasta.path_join(nome)
			if not ResourceLoader.exists(caminho):
				# Tenta sem extensão original se for recurso importado
				var base: String = caminho.get_basename()
				if ResourceLoader.exists(base):
					caminho = base
				else:
					continue
			var tex = ResourceLoader.load(caminho)
			if tex is Texture2D and not _banco_texturas[categoria].has(tex):
				_banco_texturas[categoria].append(tex)

func _gerar_material() -> void:
	if jogo_finalizado or pausado_entre_fases or cena_material == null:
		return

	var pendentes: Array = []
	for cat in pedidos_restantes.keys():
		if pedidos_restantes[cat] > 0:
			pendentes.append(cat)

	var tipo_sorteado: String = ""
	if not pendentes.is_empty() and randf() < 0.75:
		tipo_sorteado = pendentes.pick_random()
	else:
		tipo_sorteado = _banco_texturas.keys().pick_random()

	var lista_tex: Array = _banco_texturas[tipo_sorteado]
	var textura_sorteada: Texture2D = lista_tex.pick_random() if not lista_tex.is_empty() else null

	var novo_item = cena_material.instantiate()
	add_child(novo_item)
	novo_item.global_position = ponto_spawn.global_position
	novo_item.configurar(tipo_sorteado, textura_sorteada, velocidade_esteira_atual)

func _ao_despejar_na_lixeira(acertou: bool, tipo_lixeira: String, quantidade: int) -> void:
	if jogo_finalizado or pausado_entre_fases:
		return

	if acertou:
		pontuacao_total += quantidade * 50
		if pedidos_restantes.has(tipo_lixeira) and pedidos_restantes[tipo_lixeira] > 0:
			pedidos_restantes[tipo_lixeira] = max(0, pedidos_restantes[tipo_lixeira] - quantidade)
		_atualizar_hud_pedidos()
		_verificar_pedido_completo()
		_tocar_som(som_acerto)
	else:
		pontuacao_total = max(0, pontuacao_total - 25)
		tempo_restante = maxf(0.0, tempo_restante - 5.0)
		_tocar_som(som_erro)

func _verificar_pedido_completo() -> void:
	for cat in pedidos_restantes.keys():
		if pedidos_restantes[cat] > 0:
			return

	# Completou o pedido atual!
	pedidos_concluidos_na_fase += 1
	pontuacao_total += 150 * fase_atual

	_aplicar_melhoria()

	if pedidos_concluidos_na_fase < pedidos_por_fase:
		_sortear_novo_pedido()
		_atualizar_hud_pedidos()
	else:
		_concluir_fase_atual()

func _aplicar_melhoria() -> void:
	# +velocidade do spell (player) e da esteira a cada pedido
	velocidade_esteira_atual = min(450.0, velocidade_esteira_atual + 30.0)
	timer_spawn.wait_time = max(0.6, timer_spawn.wait_time - 0.1)
	if spell != null:
		spell.velocidade = min(400.0, spell.velocidade + 20.0)
		spell.intervalo_coleta = max(0.15, spell.intervalo_coleta - 0.05)
	_mostrar_melhoria("+velocidade\n+vel. de coleta")

func _mostrar_melhoria(texto: String) -> void:
	var label := Label.new()
	label.text = texto
	label.add_theme_font_size_override("font_size", 30)
	label.modulate = Color(0.2, 1.0, 0.2, 1.0)
	label.position = Vector2(get_viewport_rect().size.x / 2.0 - 80.0, get_viewport_rect().size.y / 2.0 - 40.0)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "modulate:a", 0.0, 1.0)
	tween.tween_callback(label.queue_free)

func _concluir_fase_atual() -> void:
	pausado_entre_fases = true
	timer_spawn.stop()
	
	# Limpa os materiais que sobraram na esteira
	for item in get_tree().get_nodes_in_group("reciclavel"):
		item.queue_free()

	# Bônus pelo tempo restante
	var bonus_tempo: int = int(tempo_restante) * 5
	pontuacao_total += bonus_tempo

	if fase_atual < total_fases:
		if label_pedidos != null:
			label_pedidos.text = "FASE %d CONCLUÍDA!\nBônus de tempo: +%d\nPontuação: %d pts\nPreparando Fase %d..." % [
				fase_atual, bonus_tempo, pontuacao_total, fase_atual + 1
			]
		await get_tree().create_timer(3.5).timeout
		_iniciar_fase(fase_atual + 1)
	else:
		jogo_finalizado = true
		if label_pedidos != null:
			label_pedidos.text = "PARABÉNS! VOCÊ PASSOU!\nPontuação Final: %d pts\nVoltando ao mapa..." % pontuacao_total
		Jogo.marcar_gatilho_concluido("minigame_separacao")
		await get_tree().create_timer(4.0).timeout
		_voltar_mundo_principal()

func _encerrar_por_tempo() -> void:
	jogo_finalizado = true
	timer_spawn.stop()
	if label_pedidos != null:
		label_pedidos.text = "TEMPO ESGOTADO!\nPontuação: %d pts\nTentando novamente..." % pontuacao_total
	await get_tree().create_timer(3.0).timeout
	get_tree().reload_current_scene()

func _voltar_mundo_principal() -> void:
	Jogo.marcar_gatilho_concluido("minigame_separacao")
	if Jogo.gatilho_foi_concluido("minigame_7erros") and Jogo.gatilho_foi_concluido("minigame_separacao"):
		Jogo.tocar_sequencia_final = true
	if cena_mundo_principal != "" and ResourceLoader.exists(cena_mundo_principal):
		await Jogo.trocar_cena(cena_mundo_principal, false)

func _atualizar_hud_inventario(inventario_atual: Dictionary) -> void:
	if box_inventario == null:
		return

	for filho in box_inventario.get_children():
		filho.queue_free()

	for tipo in inventario_atual.keys():
		var qtd: int = inventario_atual[tipo]
		if qtd <= 0:
			continue

		var slot := HBoxContainer.new()
		var icone := TextureRect.new()
		var lista_tex: Array = _banco_texturas.get(tipo, [])
		if not lista_tex.is_empty():
			icone.texture = lista_tex[0]
		icone.custom_minimum_size = Vector2(48, 48)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED

		var texto_qtd := Label.new()
		texto_qtd.text = "%s x%d" % [NOMES_BONITOS.get(tipo, tipo), qtd]
		texto_qtd.add_theme_font_size_override("font_size", 28)

		slot.add_child(icone)
		slot.add_child(texto_qtd)
		box_inventario.add_child(slot)

func _tocar_som(audio: AudioStream) -> void:
	if audio != null and _player_som != null:
		_player_som.stream = audio
		_player_som.play()

func _atualizar_hud_pedidos() -> void:
	if label_pedidos == null:
		return
	var linhas: Array[String] = ["Pedido (%d/%d):" % [pedidos_concluidos_na_fase + 1, pedidos_por_fase]]
	for cat in pedidos_restantes.keys():
		var nome_exibicao: String = NOMES_BONITOS.get(cat, cat)
		var falta: int = pedidos_restantes[cat]
		linhas.append("- %s: faltam %d" % [nome_exibicao, falta] if falta > 0 else "- %s: OK!" % nome_exibicao)
	label_pedidos.text = "\n".join(linhas)


var _tutorial_ativo: bool = false
var _camada_tutorial: CanvasLayer

func _mostrar_tutorial() -> void:
	if texto_tutorial.strip_edges().is_empty() and imagem_tutorial == null:
		_iniciar_fase(1)
		return
	_tutorial_ativo = true
	pausado_entre_fases = true
	timer_spawn.stop()
	_camada_tutorial = CanvasLayer.new()
	_camada_tutorial.name = "CamadaTutorial"
	_camada_tutorial.layer = 200
	add_child(_camada_tutorial)

	var overlay := ColorRect.new()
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
	estilo.set_content_margin_all(24)
	painel.add_theme_stylebox_override("panel", estilo)
	_camada_tutorial.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "COMO JOGAR"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 36)
	titulo.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(titulo)

	if imagem_tutorial != null:
		var img := TextureRect.new()
		img.texture = imagem_tutorial
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(0, 220)
		img.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(img)

	var lbl := Label.new()
	lbl.text = texto_tutorial_toque if _em_dispositivo_de_toque() else texto_tutorial
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(lbl)

	var dica := Label.new()
	dica.text = "Toque na tela para começar" if _em_dispositivo_de_toque() else "Clique ou pressione ENTER para começar"
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dica.add_theme_font_size_override("font_size", 26)
	dica.add_theme_color_override("font_color", Color(0.9, 0.9, 0.6, 1))
	vbox.add_child(dica)

	overlay.gui_input.connect(_on_tutorial_input)


func _em_dispositivo_de_toque() -> bool:
	if OS.get_environment("FORCAR_CONTROLES") == "1":
		return true
	return (
		DisplayServer.is_touchscreen_available()
		or OS.has_feature("mobile")
		or OS.has_feature("android")
		or OS.has_feature("ios")
	)


func _unhandled_input(event: InputEvent) -> void:
	if not _tutorial_ativo:
		return
	var fechar := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_accept"):
			fechar = true
	if event is InputEventAction and event.pressed and event.action == "ui_accept":
		fechar = true
	if event is InputEventScreenTouch and event.pressed:
		fechar = true
	if fechar:
		_fechar_tutorial()
		get_viewport().set_input_as_handled()


func _on_tutorial_input(event: InputEvent) -> void:
	if not _tutorial_ativo:
		return
	if event is InputEventMouseButton and event.pressed:
		_fechar_tutorial()
	elif event is InputEventScreenTouch and event.pressed:
		_fechar_tutorial()


func _fechar_tutorial() -> void:
	if not _tutorial_ativo:
		return
	_tutorial_ativo = false
	if is_instance_valid(_camada_tutorial):
		_camada_tutorial.queue_free()
	pausado_entre_fases = false
	_iniciar_fase(1)


func _ajustar_camera() -> void:
	if camera == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	# Tela travada: mesma área visível em todos os dispositivos (letterbox/pillarbox).
	var fator: float = minf(vp.x / largura_referencia, vp.y / altura_referencia)
	var zoom_novo := Vector2(fator * 0.95, fator * 0.8)
	camera.zoom = zoom_novo

	var centro_x: float = 968.0 * scale.x + global_position.x
	var centro_y: float = 590.0 * scale.y + global_position.y
	camera.global_position = Vector2(centro_x, centro_y)


func _garantir_fundo_preto() -> void:
	if get_node_or_null("FundoPretoBarras") != null:
		return
	var camada := CanvasLayer.new()
	camada.name = "FundoPretoBarras"
	camada.layer = -10
	add_child(camada)
	var fundo := ColorRect.new()
	fundo.name = "Fundo"
	fundo.color = Color.BLACK
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(fundo)
