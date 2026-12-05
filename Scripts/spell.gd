extends CharacterBody2D

# Movimento
@export var velocidade: float = 450.0
var velocidade_multiplicador: float = 1.0
var _lixo_count: int = 0
@export var aceleracao: float = 2500.0
@export var desaceleracao: float = 2800.0

# Pulo
@export var forca_pulo: float = -850.0
@export var coyote_time_max: float = 0.15
@export var jump_buffer_max: float = 0.12

# Gravidade
@export var gravidade: float = 2000.0
@export var gravidade_subida: float = 0.9
@export var gravidade_queda: float = 2.2

# Animação
@export var frame_pulo: int = 4
@export var frame_coleta: int = 4

# Sombra
# A sombra é forte onde existe cenário sólido atrás (paredes, muros, prédios)
# e some completamente na frente do parallax da cidade. Ao pular, ela encolhe
# e desaparece como uma sombra real.
@export var sombra_alpha_max: float = 0.49411765
@export var sombra_y_min: float = 620.0
@export var sombra_y_max: float = 1000.0
@export var sombra_banda: float = 150.0
@export var altura_salto_max: float = 160.0

# Câmera
# Zoom configurável: Vector2(1, 1) trava o modelo de design 1920x1080.
# Ajuste pelo Inspector (Export) para dar o feel de Hollow Knight / Dead Cells.

@export var camera_smoothing_speed: float = 8.0

# Cutscene
@export var em_cutscene: bool = false

# --- Passos (absorvido de player_audio.gd) ---
@export var intervalo_passo_andar: float = 0.35

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var sombra: AnimatedSprite2D = $Sombra
@onready var camera: Camera2D = $Camera2D
@onready var som_passo: AudioStreamPlayer2D = $SomPasso
@onready var timer_passo: Timer = $TimerPasso


var _sombra_cenario: SombraCenario = null
var _sombra_pos_base: Vector2 = Vector2.ZERO
var _sombra_escala_base: Vector2 = Vector2.ONE
var _dist_chao_parado: float = -1.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var esta_pulando: bool = false
var animacao_pulo_travada: bool = false
var animacao_atual: String = ""

# Coleta
var item_interacao_atual: Node = null
var item_do_pick: Node = null
var fazendo_pick: bool = false
var item_ja_coletado: bool = false

# Passos
var player: CharacterBody2D
var estava_no_ar: bool = false


func _ready() -> void:
	add_to_group("jogador")
	player = self  # este CharacterBody2D é o jogador
	if not sprite.animation_finished.is_connected(_on_animation_finished):
		sprite.animation_finished.connect(_on_animation_finished)

	_sombra_pos_base = sombra.position
	_sombra_escala_base = sombra.scale

	# Monta os intervalos de sombra a partir da arte sólida das paredes.
	_sombra_cenario = SombraCenario.new()
	_sombra_cenario.construir(
		get_tree().get_nodes_in_group("paredes_solidas"),
		sombra_y_min,
		sombra_y_max,
		sombra_banda
	)

	# --- Passos (absorvido de player_audio.gd) ---
	timer_passo.timeout.connect(_on_timer_passo_timeout)

	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = camera_smoothing_speed
	# Garante que a camera fique centralizada no eixo X do proprio personagem
	camera.position = Vector2.ZERO


# ============================================================
# PASSOS (absorvido de player_audio.gd)
# ============================================================
func _process(delta: float) -> void:
	if not player:
		return

	var direction = Input.get_axis("ui_left", "ui_right")
	# "correr" é opcional: só é usado se a ação existir no Input Map.
	var is_running = InputMap.has_action("correr") and Input.is_action_pressed("correr") and player.is_on_floor()
	
	if player.is_on_floor():
		if estava_no_ar:
			estava_no_ar = false
			if direction != 0:
				tocar_som_passo()
				timer_passo.start()
	else:
		estava_no_ar = true

	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_up"):
		if player.is_on_floor() or estava_no_ar:
			timer_passo.stop()
			som_passo.stop()

	gerenciar_loop_passos(direction, is_running)

func gerenciar_loop_passos(direction: float, _is_running: bool) -> void:
	if direction != 0 and player.is_on_floor():
		var intervalo_atual = intervalo_passo_andar
		
		if timer_passo.is_stopped() or timer_passo.wait_time != intervalo_atual:
			timer_passo.wait_time = intervalo_atual
			if timer_passo.is_stopped():
				tocar_som_passo()
			timer_passo.start()
	else:
		timer_passo.stop()

func tocar_som_passo() -> void:
	som_passo.pitch_scale = randf_range(0.9, 1.1)
	som_passo.play()

func _on_timer_passo_timeout() -> void:
	tocar_som_passo()


func _physics_process(delta: float) -> void:
	# Gravidade (funciona mesmo durante a cutscene)
	if not is_on_floor():
		if velocity.y < 0:
			velocity.y += gravidade * gravidade_subida * delta
		else:
			velocity.y += gravidade * gravidade_queda * delta

	# Bloqueia controles do jogador durante a cutscene
	if em_cutscene:
		velocity.x = 0
		move_and_slide()
		if is_on_floor():
			tocar_animacao("idle")
		sincronizar_sombra()
		atualizar_sombra()
		return

	# Coyote time
	if is_on_floor():
		coyote_timer = coyote_time_max
	else:
		coyote_timer -= delta

	# Pick em andamento bloqueia o resto
	if fazendo_pick:
		velocity.x = 0
		processar_pick()
		move_and_slide()
		sincronizar_sombra()
		atualizar_sombra()
		return

	# Jump buffer
	if Input.is_action_just_pressed("ui_accept"):
		jump_buffer_timer = jump_buffer_max
	else:
		jump_buffer_timer = max(jump_buffer_timer - delta, 0)

	# Executa pulo
	if jump_buffer_timer > 0 and coyote_timer > 0:
		velocity.y = forca_pulo
		jump_buffer_timer = 0
		coyote_timer = 0
		esta_pulando = true
		animacao_pulo_travada = false
		tocar_animacao("jump")
		sprite.frame = 0

	# Movimento horizontal
	var direcao := Input.get_axis("ui_left", "ui_right")
	var velocidade_alvo := direcao * velocidade * velocidade_multiplicador

	if direcao != 0:
		velocity.x = move_toward(velocity.x, velocidade_alvo, aceleracao * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, desaceleracao * delta)

	move_and_slide()

	# Interação com item
	if Input.is_action_just_pressed("interagir"):
		if item_interacao_atual != null:
			if is_instance_valid(item_interacao_atual):
				iniciar_pick(item_interacao_atual)
			else:
				item_interacao_atual = null

	update_animation(direcao)
	sincronizar_sombra()
	atualizar_sombra()


func sincronizar_sombra() -> void:
	sombra.animation = sprite.animation
	sombra.frame = sprite.frame
	sombra.flip_h = sprite.flip_h


# =========================
# SOMBRA - SOMBRA REAL
# =========================

# A sombra depende de duas coisas:
#   1) existe cenário sólido atrás do personagem? (paredes)
#   2) o personagem está no chão ou no ar? (sombra real que encolhe ao pular)
func atualizar_sombra() -> void:

	# 1) Fator de parede: 0 na frente da cidade, 1 sobre o cenário.
	var fator_parede: float = 1.0
	if _sombra_cenario != null:
		fator_parede = _sombra_cenario.alpha_em(global_position.x)

	# 2) Contato com o chão.
	var dist_chao: float = _distancia_ate_chao()

	# Guarda a distância de referência (personagem parado no chão) uma vez.
	if is_on_floor() and _dist_chao_parado < 0.0:
		_dist_chao_parado = dist_chao

	var referencia: float = dist_chao
	if _dist_chao_parado >= 0.0:
		referencia = _dist_chao_parado

	var altura: float = maxf(dist_chao - referencia, 0.0)
	var ar_t: float = clampf(altura / altura_salto_max, 0.0, 1.0)

	# 3) Aplica posição no chão, encolhimento e alpha.
	sombra.position = Vector2(_sombra_pos_base.x, _sombra_pos_base.y + altura)
	sombra.scale = _sombra_escala_base * lerpf(1.0, 0.45, ar_t)
	sombra.modulate.a = sombra_alpha_max * fator_parede * (1.0 - ar_t)


# Distância (em pixels) do personagem até o chão logo abaixo.
func _distancia_ate_chao() -> float:
	var espaco: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	var de: Vector2 = global_position
	var ate: Vector2 = global_position + Vector2(0, 600)

	var consulta := PhysicsRayQueryParameters2D.create(de, ate)
	consulta.exclude = [get_rid()]
	consulta.collision_mask = 16

	var resultado: Dictionary = espaco.intersect_ray(consulta)
	if resultado.is_empty():
		return 600.0

	return de.distance_to(resultado.position)


func tocar_animacao(nome: String) -> void:
	if fazendo_pick:
		return

	if animacao_atual != nome:
		sprite.play(nome)
		animacao_atual = nome


func update_animation(direcao: float) -> void:
	if fazendo_pick:
		return

	# No ar
	if not is_on_floor():
		if velocity.y < 0:
			tocar_animacao("jump")

			if not animacao_pulo_travada:
				if sprite.frame >= frame_pulo:
					sprite.frame = frame_pulo
					sprite.pause()
					animacao_pulo_travada = true
		else:
			if animacao_pulo_travada:
				animacao_pulo_travada = false
				sprite.play("jump")
				sprite.frame = frame_pulo
			else:
				tocar_animacao("jump")

		return

	# Aterrissou
	if esta_pulando:
		esta_pulando = false
		animacao_pulo_travada = false
		sprite.play()

	# Andando / parado
	if direcao != 0:
		tocar_animacao("walk")
		sprite.flip_h = direcao < 0
	else:
		tocar_animacao("idle")


func iniciar_pick(item: Node) -> void:
	if fazendo_pick or item == null or not is_instance_valid(item):
		return

	item_do_pick = item
	fazendo_pick = true
	item_ja_coletado = false
	velocity.x = 0

	animacao_atual = "pick"
	sprite.play("pick")
	sprite.frame = 0


func processar_pick() -> void:
	if item_ja_coletado:
		return

	if sprite.animation == "pick":
		if sprite.frame >= frame_coleta:
			if item_do_pick != null and is_instance_valid(item_do_pick):
				item_do_pick.coletar()

			item_ja_coletado = true


func _on_animation_finished() -> void:
	if sprite.animation != "pick":
		return

	fazendo_pick = false
	item_do_pick = null
	item_ja_coletado = false
	animacao_atual = ""

	var direcao := Input.get_axis("ui_left", "ui_right")
	update_animation(direcao)

func entrar_lixo() -> void:
	_lixo_count += 1
	_atualizar_multiplicador_lixo()

func sair_lixo() -> void:
	_lixo_count = max(0, _lixo_count - 1)
	_atualizar_multiplicador_lixo()

func _atualizar_multiplicador_lixo() -> void:
	velocidade_multiplicador = 0.5 if _lixo_count > 0 else 1.0
