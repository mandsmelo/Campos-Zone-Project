extends Node2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_guindaste: AudioStream
@export var som_impacto: AudioStream

signal golpe_finalizado

@export_group("Movimento")
@export var velocidade: float = 80.0

@export_group("Limites na sala")
@export var limite_superior_esquerdo: Marker2D
@export var limite_inferior_direito: Marker2D

@export_group("Animações")
@export var animacao_parado: StringName = &"parado"
@export var animacao_ataque: StringName = &"ataque"

@export_group("Tempo do golpe")
@export var tempo_descida: float = 0.35
@export var tempo_no_chao: float = 0.15
@export var tempo_subida: float = 0.45

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var area_impacto: Area2D = $AreaImpacto
@onready var forma_impacto: CollisionShape2D = \
	$AreaImpacto/CollisionShape2D

var operador: CharacterBody2D = null
var ocupado: bool = false
var configurado: bool = false

var ultimo_frame: int = 0
var tween_golpe: Tween


func _ready() -> void:
	if sprite == null or area_impacto == null or forma_impacto == null:
		push_error("Guindaste: confira os nomes dos nós.")
		return

	if forma_impacto.shape == null:
		push_error("Guindaste: configure a forma de AreaImpacto.")
		return

	if sprite.sprite_frames == null:
		push_error("Guindaste: configure os SpriteFrames.")
		return

	if not sprite.sprite_frames.has_animation(animacao_parado):
		push_error("Guindaste: falta a animação 'parado'.")
		return

	if not sprite.sprite_frames.has_animation(animacao_ataque):
		push_error("Guindaste: falta a animação 'ataque'.")
		return

	if sprite.sprite_frames.get_frame_count(animacao_parado) == 0:
		push_error("Guindaste: a animação 'parado' está vazia.")
		return

	var quantidade: int = sprite.sprite_frames.get_frame_count(
		animacao_ataque
	)

	if quantidade < 2:
		push_error("Guindaste: ataque precisa de pelo menos 2 frames.")
		return

	ultimo_frame = quantidade - 1

	configurado = true
	mostrar_parado()


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("GUINDASTE: ", texto)


func mostrar_parado() -> void:
	sprite.stop()
	sprite.animation = animacao_parado
	sprite.frame = 0


func _physics_process(delta: float) -> void:
	if not configurado or ocupado:
		return

	if not is_instance_valid(operador):
		operador = null
		return

	if operador.get("morto") == true:
		operador = null
		return

	var direcao: Vector2 = Input.get_vector(
		acao_do_operador(&"move_left"),
		acao_do_operador(&"move_right"),
		acao_do_operador(&"move_up"),
		acao_do_operador(&"move_down")
	)

	_tempo_motor -= delta
	if not direcao.is_zero_approx() and _tempo_motor <= 0.0:
		_tempo_motor = 0.4
		AudioJogo.tocar(&"guindaste", som_guindaste)
	global_position += direcao * maxf(velocidade, 0.0) * delta
	aplicar_limites()


func acao_do_operador(nome: StringName) -> StringName:
	if is_instance_valid(operador):
		if operador.has_method("acao_local"):
			return StringName(operador.call("acao_local", nome))

	return nome


func iniciar_controle(jogador: CharacterBody2D) -> bool:
	if not configurado or ocupado:
		return false

	if not is_instance_valid(jogador):
		return false

	if is_instance_valid(operador):
		return false

	if jogador.get("morto") == true:
		return false

	if not limites_configurados():
		push_warning("Guindaste: preencha os dois limites.")
		return false

	operador = jogador
	return true


func encerrar_controle(jogador: CharacterBody2D) -> void:
	if operador == jogador:
		operador = null


func limites_configurados() -> bool:
	return (
		is_instance_valid(limite_superior_esquerdo)
		and is_instance_valid(limite_inferior_direito)
	)


func aplicar_limites() -> void:
	if not limites_configurados():
		return

	var a: Vector2 = limite_superior_esquerdo.global_position
	var b: Vector2 = limite_inferior_direito.global_position

	global_position = Vector2(
		clampf(
			global_position.x,
			minf(a.x, b.x),
			maxf(a.x, b.x)
		),
		clampf(
			global_position.y,
			minf(a.y, b.y),
			maxf(a.y, b.y)
		)
	)


func acionar_descida() -> bool:
	if not configurado or ocupado:
		return false

	AudioJogo.tocar(&"guindaste", som_guindaste)
	ocupado = true

	sprite.stop()
	sprite.animation = animacao_ataque
	sprite.frame = 0

	diagnosticar("Descendo.")

	tween_golpe = create_tween()
	tween_golpe.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	# Descida: 0 → 1 → 2.
	tween_golpe.tween_method(
		_atualizar_frame,
		0.0,
		float(ultimo_frame),
		maxf(tempo_descida, 0.05)
	)

	tween_golpe.tween_callback(_atingir_alvos)
	tween_golpe.tween_interval(maxf(tempo_no_chao, 0.0))

	# Subida: 2 → 1 → 0.
	tween_golpe.tween_method(
		_atualizar_frame,
		float(ultimo_frame),
		0.0,
		maxf(tempo_subida, 0.05)
	)

	tween_golpe.tween_callback(_finalizar_golpe)

	return true


func _atualizar_frame(valor: float) -> void:
	sprite.frame = clampi(roundi(valor), 0, ultimo_frame)


func _atingir_alvos() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	sprite.frame = ultimo_frame

	var consulta := PhysicsShapeQueryParameters2D.new()
	consulta.shape = forma_impacto.shape
	consulta.transform = forma_impacto.global_transform
	consulta.collision_mask = area_impacto.collision_mask

	# Somente áreas: não procura corpos físicos.
	consulta.collide_with_areas = true
	consulta.collide_with_bodies = false

	var resultados: Array[Dictionary] = (
		get_world_2d().direct_space_state.intersect_shape(
			consulta, 128
		)
	)

	var atingidos: Array[Node] = []
	var total_golpes: int = 0

	for resultado in resultados:
		var colisor := resultado.get("collider") as Area2D

		if not is_instance_valid(colisor):
			continue

		# Ignora Deteccao, AreaAtaque e qualquer outra área.
		if colisor.name != &"Alvo":
			continue

		# A área Alvo precisa ser filha direta do tentáculo.
		var tentaculo: Node = colisor.get_parent()

		if not is_instance_valid(tentaculo):
			continue

		if tentaculo.is_queued_for_deletion():
			continue

		if not tentaculo.has_method("receber_guindaste"):
			continue

		if not tentaculo.has_method("pode_ser_destruido"):
			continue

		if atingidos.has(tentaculo):
			continue

		atingidos.append(tentaculo)

		# Escondido, surgindo ou recolhendo não pode ser eliminado.
		if not bool(tentaculo.call("pode_ser_destruido")):
			continue

		total_golpes += 1

		diagnosticar(
			"Acertou a área Alvo de: " + String(tentaculo.name)
		)

		tentaculo.call("receber_guindaste")

	if total_golpes == 0:
		diagnosticar(
			"Nenhuma área Alvo de tentáculo vulnerável atingida."
		)


func _finalizar_golpe() -> void:
	mostrar_parado()
	ocupado = false

	diagnosticar("Recolhida e pronta.")
	golpe_finalizado.emit()


func _exit_tree() -> void:
	if tween_golpe != null and tween_golpe.is_valid():
		tween_golpe.kill()

var _tempo_motor: float = 0.0
