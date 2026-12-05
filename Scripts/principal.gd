extends Node2D

@export var tempo_fade_musica_menu: float = 1.2
@export_file("*.tscn") var cena_menu: String = "res://Cenas/menu_principal.tscn"
@export_group("Cutscene Final")
@export var musica_cutscene_final: AudioStream
@export_range(-40.0, 6.0) var volume_musica_cutscene_final_db: float = -6.0
@export var delay_musica_cutscene_final: float = 1.5
@export var tempo_espera_tela_fim: float = 4.0

var _lixo_slow_configurado: bool = false
var _sequencia_final_iniciada: bool = false
var _posicao_spawn_spell: Vector2 = Vector2.ZERO

func _ready() -> void:
	# Abaixa o volume da musica do menu suavemente ate parar assim que a fase comeca
	AudioManager.parar_com_fade(tempo_fade_musica_menu)
	# Toca a musica de fundo do principal
	var sons: Node = get_node_or_null("Sons")
	if sons != null and sons.has_method("tocar"):
		var faixa: AudioStream = sons.get("som_mundo")
		if faixa != null:
			sons.tocar(faixa)

	var spell_node: Node2D = get_node_or_null("spell") as Node2D
	if spell_node != null:
		_posicao_spawn_spell = spell_node.global_position

	_configurar_lixo_slow()

	if Jogo.tocar_sequencia_final:
		Jogo.tocar_sequencia_final = false
		call_deferred("iniciar_sequencia_final")

func _configurar_lixo_slow() -> void:
	if _lixo_slow_configurado:
		return
	var mapa_node: Node = get_node_or_null("mapa")
	if mapa_node == null:
		return
	# Usa as Area2D j� existentes no mapa (ex.: "Lixos-gosma") em vez de criar em runtime.
	var areas: Array[Node] = []
	_coletar_areas_lixo(mapa_node, areas)
	for area in areas:
		if area is Area2D:
			var a: Area2D = area as Area2D
			if not a.body_entered.is_connected(_on_lixo_body_entered):
				a.body_entered.connect(_on_lixo_body_entered)
			if not a.body_exited.is_connected(_on_lixo_body_exited):
				a.body_exited.connect(_on_lixo_body_exited)
			a.collision_mask = 1
			a.monitoring = true
			# Garante que a área tenha collision shapes cobrindo seus sprites
			_garantir_shapes_area(a)
	_lixo_slow_configurado = true


func _coletar_areas_lixo(no: Node, out: Array[Node]) -> void:
	for filho in no.get_children():
		if filho is Area2D:
			var nome: String = str(filho.name).to_lower()
			var eh_area_lixo: bool = nome.contains("gosma") or nome.contains("lixo") or nome.contains("slow") or _area_contem_sprite_lixo(filho)
			if eh_area_lixo:
				out.append(filho)
		_coletar_areas_lixo(filho, out)

func _area_contem_sprite_lixo(area: Node) -> bool:
	for c in area.get_children():
		var n: String = str(c.name).to_lower()
		if n.contains("pilhad") or n.contains("lixeira") or n.contains("lixo"):
			return true
	return false

func _garantir_shapes_area(area: Area2D) -> void:
	# Se já existe um CollisionShape2D com shape válido, não faz nada
	var tem_shape_valido: bool = false
	for c in area.get_children():
		if c is CollisionShape2D:
			var cs: CollisionShape2D = c as CollisionShape2D
			if cs.shape != null:
				tem_shape_valido = true
				break
	if tem_shape_valido:
		return
	# Cria um shape por sprite filho, cobrindo sua área
	for c in area.get_children():
		if c is Sprite2D:
			var sp: Sprite2D = c as Sprite2D
			var cs := CollisionShape2D.new()
			var rs := RectangleShape2D.new()
			var base_size: Vector2 = Vector2(32, 32)
			if sp.texture != null:
				base_size = sp.texture.get_size()
				if sp.region_enabled:
					base_size = sp.region_rect.size
			rs.size = base_size * sp.scale.abs()
			cs.shape = rs
			cs.position = sp.position
			cs.rotation = sp.rotation
			area.add_child(cs)

func _on_lixo_body_entered(body: Node) -> void:
	if body != null and body.has_method("entrar_lixo"):
		body.entrar_lixo()

func _on_lixo_body_exited(body: Node) -> void:
	if body != null and body.has_method("sair_lixo"):
		body.sair_lixo()

func iniciar_sequencia_final() -> void:
	if _sequencia_final_iniciada:
		return
	_sequencia_final_iniciada = true
	var spell_node: CharacterBody2D = get_node_or_null("spell") as CharacterBody2D
	if spell_node == null:
		return

	# Desabilita o movimento do jogador
	spell_node.em_cutscene = true
	spell_node.velocity = Vector2.ZERO

	# Esconde os lixos e o mano da pixacao do mapa
	var mapa_node: Node = get_node_or_null("mapa")
	if mapa_node != null:
		for padrao in ["*Lixo*", "*lixo*", "*gosma*", "*Gosma*", "*pixacao*", "*pichacao*", "*Pixacao*", "*Pichacao*", "*mano*pix*", "*Mano*Pix*", "*pixa*", "*Pixa*"]:
			for n in mapa_node.find_children(padrao, "", true, false):
				if n is CanvasItem:
					(n as CanvasItem).visible = false
				for ap in n.find_children("*", "AudioStreamPlayer2D", true, false):
					ap.stop()
				for ap in n.find_children("*", "AudioStreamPlayer", true, false):
					ap.stop()
				if n is AudioStreamPlayer2D or n is AudioStreamPlayer:
					n.stop()
		# fallback: varre por nomes que contenham lixo/gosma/pixa
		_esconder_nos_por_nome(mapa_node, ["lixo", "gosma", "pixa", "pichac", "grafit", "mano"])

	var posicao_spell: Vector2 = spell_node.global_position
	var posicao_inicio: Vector2 = _posicao_spawn_spell
	if posicao_inicio == Vector2.ZERO:
		posicao_inicio = posicao_spell

	# Cria uma camera temporaria com o mesmo zoom da camera do spell
	var camera_final: Camera2D = Camera2D.new()
	camera_final.name = "CameraFinal"
	camera_final.position_smoothing_enabled = false
	var cam_spell: Camera2D = spell_node.get_node_or_null("Camera2D") as Camera2D
	if cam_spell != null:
		camera_final.zoom = cam_spell.zoom
	add_child(camera_final)
	camera_final.global_position = posicao_inicio
	camera_final.make_current()

	# Musica da cutscene (opcional - configure no Inspector)
	if musica_cutscene_final != null:
		if delay_musica_cutscene_final > 0.0:
			await get_tree().create_timer(delay_musica_cutscene_final).timeout
		_tocar_musica_cutscene_final()

	# Pan da posicao de spawn ate a barraca (onde o spell esta)
	var tween_camera: Tween = create_tween()
	tween_camera.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween_camera.tween_property(camera_final, "global_position", posicao_spell, 4.0)
	await tween_camera.finished

	await get_tree().create_timer(0.8).timeout

	# Tela preta com fade + texto final
	var canvas_final: CanvasLayer = CanvasLayer.new()
	canvas_final.name = "CanvasFinal"
	canvas_final.layer = 100
	add_child(canvas_final)

	var fundo_preto: ColorRect = ColorRect.new()
	fundo_preto.name = "FundoPreto"
	fundo_preto.color = Color(0.0, 0.0, 0.0, 0.0)
	fundo_preto.mouse_filter = Control.MOUSE_FILTER_STOP
	fundo_preto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas_final.add_child(fundo_preto)

	var texto_final: Label = Label.new()
	texto_final.name = "TextoFinal"
	texto_final.text = "FIM\nMesmo com pouco fazemos muito."
	texto_final.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto_final.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	texto_final.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texto_final.offset_left = 48.0
	texto_final.offset_right = -48.0
	texto_final.offset_top = 48.0
	texto_final.offset_bottom = -48.0
	texto_final.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto_final.add_theme_font_size_override("font_size", 48)
	texto_final.add_theme_color_override("font_color", Color.WHITE)
	texto_final.modulate.a = 0.0
	canvas_final.add_child(texto_final)

	var tween_fade: Tween = create_tween()
	tween_fade.set_parallel(true)
	tween_fade.tween_property(fundo_preto, "color:a", 1.0, 1.2)
	tween_fade.tween_property(texto_final, "modulate:a", 1.0, 1.2)
	await tween_fade.finished

	await get_tree().create_timer(maxf(0.5, tempo_espera_tela_fim)).timeout

	if cena_menu != "" and ResourceLoader.exists(cena_menu):
		await Jogo.trocar_cena(cena_menu, false)
	else:
		push_warning("Cena de menu nao configurada: %s" % cena_menu)


func _esconder_nos_por_nome(no: Node, padroes: Array[String]) -> void:
	var nome_lower: String = str(no.name).to_lower()
	for p in padroes:
		if nome_lower.contains(p):
			if no is CanvasItem:
				(no as CanvasItem).visible = false
			if no is AudioStreamPlayer or no is AudioStreamPlayer2D or no is AudioStreamPlayer3D:
				no.stop()
			# tamb?m para ?udio dentro do n? escondido
			for c in no.find_children("*", "AudioStreamPlayer2D", true, false):
				c.stop()
			for c in no.find_children("*", "AudioStreamPlayer", true, false):
				c.stop()
			break
	for filho in no.get_children():
		_esconder_nos_por_nome(filho, padroes)


func _tocar_musica_cutscene_final() -> void:
	var player := AudioStreamPlayer.new()
	player.name = "MusicaCutsceneFinal"
	player.stream = musica_cutscene_final
	player.volume_db = volume_musica_cutscene_final_db
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.play()
