extends Node2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_tentaculo: AudioStream
@export var som_impacto: AudioStream

signal impacto(area: Area2D)
signal destruido

enum Estado {
	SURGINDO,
	PARADO,
	ATACANDO,
	RECOLHENDO,
	ESCONDIDO,
	DESTRUINDO,
	DESTRUIDO
}

@export_group("Detecção")
@export var grupo_players: StringName = &"player"
@export var player_teste: Node2D
@export var alcance_horizontal: float = 100.0
@export var tolerancia_vertical: float = 60.0

@export_group("Ataque")
@export var velocidade_ataque_fps: float = 18.0
@export var tempo_recarga: float = 0.8
@export var frame_impacto: int = 4

@export_group("Dano e recuo")
@export var forca_recuo: float = 150.0
@export var duracao_recuo: float = 0.18

@export_group("Recolhimento")
@export var tempo_escondido: float = 4.0

@export_group("Destruição")
@export var velocidade_destruicao: float = 1.0
@export var intervalo_piscada: float = 0.08

@export_group("Diagnóstico")
@export var mostrar_debug: bool = false

@onready var buraco: AnimatedSprite2D = $Buraco/AnimatedSprite2D
@onready var visual: Node2D = $Visual
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var pivo: Node2D = $PivoAtaque
@onready var area_ataque: Area2D = $PivoAtaque/Area2D
@onready var forma_ataque: CollisionShape2D = \
	$PivoAtaque/Area2D/CollisionShape2D

@onready var recarga: Timer = $RecargaAtaque
@onready var espera: Timer = $TempoEscondido

var estado: Estado = Estado.ESCONDIDO
var direcao: float = 1.0
var escala_visual_x: float = 1.0
var escala_pivo_x: float = 1.0

var impacto_executado: bool = false
var configurado: bool = false

var tempo_ataque: float = 0.0
var duracao_ataque: float = 0.0
var instante_impacto: float = 0.0
var numero_ataque: int = 0

var cor_original_buraco: Color
var tween_piscada: Tween


func _ready() -> void:
	if (
		buraco == null
		or visual == null
		or sprite == null
		or pivo == null
		or area_ataque == null
		or forma_ataque == null
		or recarga == null
		or espera == null
	):
		push_error("Tentáculo: confira os nomes dos nós.")
		return

	if buraco.sprite_frames == null or sprite.sprite_frames == null:
		push_error("Tentáculo: faltam os SpriteFrames.")
		return

	if not buraco.sprite_frames.has_animation(&"default"):
		push_error("Buraco: falta a animação 'default'.")
		return

	if not sprite.sprite_frames.has_animation(&"idel"):
		push_error("Visual: falta a animação 'idel'.")
		return

	if not sprite.sprite_frames.has_animation(&"ataque"):
		push_error("Visual: falta a animação 'ataque'.")
		return

	if buraco.sprite_frames.get_frame_count(&"default") != 4:
		push_error("Buraco: 'default' precisa ter 4 frames.")
		return

	if sprite.sprite_frames.get_frame_count(&"idel") == 0:
		push_error("Visual: a animação 'idel' está vazia.")
		return

	var quantidade: int = sprite.sprite_frames.get_frame_count(
		&"ataque"
	)

	if frame_impacto < 0 or frame_impacto >= quantidade:
		push_error("Tentáculo: Frame Impacto inválido.")
		return

	if forma_ataque.shape == null:
		push_error("Tentáculo: configure a forma da área de ataque.")
		return

	sprite.sprite_frames = (
		sprite.sprite_frames.duplicate() as SpriteFrames
	)
	buraco.sprite_frames = (
		buraco.sprite_frames.duplicate() as SpriteFrames
	)

	sprite.sprite_frames.set_animation_loop(&"idel", true)
	sprite.sprite_frames.set_animation_loop(&"ataque", false)
	buraco.sprite_frames.set_animation_loop(&"default", false)

	var fps: float = maxf(velocidade_ataque_fps, 1.0)
	sprite.sprite_frames.set_animation_speed(&"ataque", fps)

	for indice in range(quantidade):
		var duracao_frame: float = (
			sprite.sprite_frames.get_frame_duration(
				&"ataque", indice
			) / fps
		)

		duracao_ataque += duracao_frame

		if indice < frame_impacto:
			instante_impacto += duracao_frame

	escala_visual_x = absf(visual.scale.x)
	escala_pivo_x = absf(pivo.scale.x)
	cor_original_buraco = buraco.modulate

	recarga.one_shot = true
	recarga.ignore_time_scale = false
	recarga.stop()

	espera.one_shot = true
	espera.ignore_time_scale = false
	espera.stop()

	buraco.speed_scale = 1.0
	sprite.speed_scale = 1.0

	buraco.animation_finished.connect(_ao_terminar_buraco)
	sprite.animation_finished.connect(_ao_terminar_visual)
	sprite.frame_changed.connect(_ao_mudar_frame)
	espera.timeout.connect(_surgir)

	configurado = true
	_aplicar_direcao(1.0)
	_surgir()


func _physics_process(delta: float) -> void:
	if not configurado:
		return

	if estado == Estado.ATACANDO:
		tempo_ataque += delta

		if tempo_ataque >= instante_impacto:
			_solicitar_impacto()

		if tempo_ataque >= duracao_ataque:
			_finalizar_ataque()

		return

	if estado != Estado.PARADO:
		return

	if not recarga.is_stopped():
		return

	var alvo: Node2D = _buscar_player()

	if alvo != null:
		_atacar(alvo)


func _obter_players() -> Array[Node]:
	var players: Array[Node] = get_tree().get_nodes_in_group(
		grupo_players
	)

	if is_instance_valid(player_teste):
		if not players.has(player_teste):
			players.append(player_teste)

	return players


func _buscar_player() -> Node2D:
	var escolhido: Node2D = null
	var menor_distancia: float = INF

	for candidato in _obter_players():
		var player := candidato as Node2D

		if player == null or player.is_queued_for_deletion():
			continue

		if player.get("morto") == true:
			continue

		var diferenca: Vector2 = (
			player.global_position - global_position
		)

		if absf(diferenca.x) > alcance_horizontal:
			continue

		if absf(diferenca.y) > tolerancia_vertical:
			continue

		var distancia: float = diferenca.length_squared()

		if distancia < menor_distancia:
			menor_distancia = distancia
			escolhido = player

	return escolhido


func _aplicar_direcao(lado: float) -> void:
	direcao = lado
	visual.scale.x = escala_visual_x * direcao
	pivo.scale.x = escala_pivo_x * direcao
	buraco.flip_h = direcao < 0.0


func _surgir() -> void:
	AudioJogo.tocar(&"tentaculo", som_tentaculo)
	if estado != Estado.ESCONDIDO:
		return

	estado = Estado.SURGINDO

	_parar_piscada()
	visual.hide()
	buraco.show()
	buraco.speed_scale = 1.0
	buraco.stop()
	buraco.play(&"default", 1.0, false)
	buraco.set_frame_and_progress(0, 0.0)


func _ficar_parado() -> void:
	estado = Estado.PARADO

	buraco.hide()
	visual.show()

	sprite.stop()
	sprite.speed_scale = 1.0
	sprite.play(&"idel")
	sprite.set_frame_and_progress(0, 0.0)


func _atacar(alvo: Node2D) -> void:
	estado = Estado.ATACANDO
	impacto_executado = false
	tempo_ataque = 0.0
	numero_ataque += 1

	var lado: float = 1.0

	if alvo.global_position.x < global_position.x:
		lado = -1.0

	_aplicar_direcao(lado)

	sprite.stop()
	sprite.speed_scale = 1.0
	sprite.play(&"ataque")
	sprite.set_frame_and_progress(0, 0.0)


func _ao_mudar_frame() -> void:
	if estado != Estado.ATACANDO:
		return

	if sprite.animation == &"ataque" and sprite.frame == frame_impacto:
		_solicitar_impacto()


func _solicitar_impacto() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	if impacto_executado:
		return

	impacto_executado = true
	_aplicar_impacto.call_deferred(numero_ataque)


func _aplicar_impacto(identificador: int) -> void:
	if identificador != numero_ataque:
		return

	if estado != Estado.ATACANDO and estado != Estado.PARADO:
		return

	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma_ataque.shape
	consulta.transform = forma_ataque.global_transform
	consulta.collision_mask = area_ataque.collision_mask
	consulta.collide_with_bodies = true
	consulta.collide_with_areas = false

	var resultados: Array[Dictionary] = (
		get_world_2d().direct_space_state.intersect_shape(
			consulta, 128
		)
	)

	var players: Array[Node] = _obter_players()
	var atingidos: Array[Node] = []

	for resultado in resultados:
		var corpo := resultado.get("collider") as Node2D

		if not is_instance_valid(corpo):
			continue

		if not players.has(corpo) or atingidos.has(corpo):
			continue

		atingidos.append(corpo)

		if corpo.get("morto") == true:
			continue

		if corpo.has_method("receber_impacto"):
			corpo.call(
				"receber_impacto",
				Vector2(direcao, 0.0),
				maxf(forca_recuo, 0.0),
				maxf(duracao_recuo, 0.0)
			)

	impacto.emit(area_ataque)


func _ao_terminar_visual() -> void:
	if estado == Estado.ATACANDO and sprite.animation == &"ataque":
		_finalizar_ataque()


func _finalizar_ataque() -> void:
	if estado != Estado.ATACANDO:
		return

	_solicitar_impacto()
	recarga.start(maxf(tempo_recarga, 0.01))
	_ficar_parado()


func receber_choque() -> void:
	if not configurado or not pode_ser_destruido():
		return

	# Choque: recolhe e reaparece depois.
	estado = Estado.RECOLHENDO
	_iniciar_recolhimento(false)


func pode_ser_destruido() -> bool:
	return (
		estado == Estado.PARADO
		or estado == Estado.ATACANDO
	)


func receber_guindaste() -> void:
	if not configurado or not pode_ser_destruido():
		return

	# Garra: recolhe piscando e é removido definitivamente.
	estado = Estado.DESTRUINDO
	_iniciar_recolhimento(true)


func _iniciar_recolhimento(definitivo: bool) -> void:
	# Cancela qualquer impacto pendente do tentáculo.
	numero_ataque += 1
	recarga.stop()
	espera.stop()

	sprite.stop()
	visual.hide()

	_parar_piscada()

	buraco.show()
	buraco.stop()
	buraco.speed_scale = 1.0

	var velocidade: float = 1.0

	if definitivo:
		velocidade = maxf(velocidade_destruicao, 0.1)

	# Frame 3 → 2 → 1 → 0.
	buraco.play(&"default", -velocidade, true)
	buraco.set_frame_and_progress(3, 1.0)

	if definitivo:
		_iniciar_piscada()


func _iniciar_piscada() -> void:
	var cor_fraca: Color = cor_original_buraco
	cor_fraca.a *= 0.25

	tween_piscada = create_tween()
	tween_piscada.set_loops()

	tween_piscada.tween_property(
		buraco,
		"modulate",
		cor_fraca,
		maxf(intervalo_piscada, 0.02)
	)

	tween_piscada.tween_property(
		buraco,
		"modulate",
		cor_original_buraco,
		maxf(intervalo_piscada, 0.02)
	)


func _parar_piscada() -> void:
	if tween_piscada != null and tween_piscada.is_valid():
		tween_piscada.kill()

	tween_piscada = null
	buraco.modulate = cor_original_buraco


func _ao_terminar_buraco() -> void:
	match estado:
		Estado.SURGINDO:
			_ficar_parado()

		Estado.RECOLHENDO:
			estado = Estado.ESCONDIDO
			buraco.stop()
			buraco.frame = 0
			espera.start(maxf(tempo_escondido, 0.01))

		Estado.DESTRUINDO:
			_finalizar_destruicao()


func _finalizar_destruicao() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	estado = Estado.DESTRUIDO
	_parar_piscada()

	visual.hide()
	buraco.hide()

	# Só avisa que foi destruído após terminar a animação.
	destruido.emit()
	queue_free()


func _exit_tree() -> void:
	if tween_piscada != null and tween_piscada.is_valid():
		tween_piscada.kill()
