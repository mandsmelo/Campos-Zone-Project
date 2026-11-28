extends Area2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_quadro: AudioStream

@export_group("Referências")
@export var guindaste: Node2D
@export var camera: Camera2D
@export var player_teste: CharacterBody2D

@export_group("Interação")
@export var acao_interagir: StringName = &"interagir"
@export var grupo_players: StringName = &"player"

# Alternativa à detecção por colisão.
# Funciona com Player Teste ou players do grupo.
@export var distancia_interacao: float = 45.0

@export_group("Câmera")
@export_range(0.1, 1.0, 0.05)
var fator_zoom: float = 0.55
@export var duracao_transicao: float = 0.35

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

var operador: CharacterBody2D = null
var restaurar_movimento: bool = false

var camera_em_uso: Camera2D = null
var camera_capturada: bool = false
var zoom_original: Vector2 = Vector2.ONE
var posicao_original: Vector2 = Vector2.ZERO
var suavizacao_original: bool = false
var tween_camera: Tween


func _ready() -> void:
	monitoring = true
	diagnosticar("Painel ativo: " + String(get_path()))


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("PAINEL: ", texto)


func _process(_delta: float) -> void:
	if Cooperativo.bloqueado() or ProgressoJogo.reinicio_em_andamento:
		return
	if is_instance_valid(operador):
		if operador.get("morto") == true:
			encerrar_controle()
			return

		if not is_instance_valid(guindaste):
			encerrar_controle()
			return

		if interacao_pressionada(operador):
			encerrar_controle()
			return

		atualizar_camera()
		return

	# Restaura a câmera se o operador foi removido da cena.
	if camera_capturada:
		encerrar_controle()

	var candidatos: Array[CharacterBody2D] = obter_candidatos()

	for jogador in candidatos:
		if not jogador_disponivel(jogador):
			continue

		if not jogador_perto(jogador):
			continue

		if interacao_pressionada(jogador):
			tentar_iniciar(jogador)
			return


func obter_candidatos() -> Array[CharacterBody2D]:
	var resultado: Array[CharacterBody2D] = []

	if is_instance_valid(player_teste):
		resultado.append(player_teste)

	# Detecta também players que estejam fisicamente na área.
	for corpo in get_overlapping_bodies():
		var jogador := corpo as CharacterBody2D

		if jogador == null:
			continue

		if not jogador.has_method("acao_local"):
			continue

		if not resultado.has(jogador):
			resultado.append(jogador)

	# Alternativa por grupo, caso a máscara da área esteja errada.
	for no in get_tree().get_nodes_in_group(grupo_players):
		var jogador := no as CharacterBody2D

		if jogador == null:
			continue

		if not resultado.has(jogador):
			resultado.append(jogador)

	return resultado


func jogador_disponivel(jogador: CharacterBody2D) -> bool:
	return Cooperativo.pode_interagir(jogador)


func jogador_perto(jogador: CharacterBody2D) -> bool:
	if overlaps_body(jogador):
		return true

	return global_position.distance_to(
		jogador.global_position
	) <= maxf(distancia_interacao, 0.0)


func interacao_pressionada(jogador: CharacterBody2D) -> bool:
	var acao: StringName = acao_interagir

	if jogador.has_method("acao_local"):
		acao = StringName(
			jogador.call("acao_local", acao_interagir)
		)

	if not InputMap.has_action(acao):
		return false

	return Input.is_action_just_pressed(acao)


func tentar_iniciar(jogador: CharacterBody2D) -> void:
	diagnosticar("Botão recebido perto do painel.")

	if not is_instance_valid(guindaste):
		push_warning(
			"Painel: arraste o Guindaste para o campo "
			+ "Guindaste no Inspector da sala."
		)
		return

	if not guindaste.has_method("iniciar_controle"):
		push_warning(
			"Painel: o nó selecionado como Guindaste "
			+ "não possui o script guindaste.gd."
		)
		return

	var iniciou: bool = bool(
		guindaste.call("iniciar_controle", jogador)
	)

	if not iniciou:
		diagnosticar(
			"Guindaste recusou o controle. Confira os dois "
			+ "Marker2D de limite e se já existe um operador."
		)
		return

	operador = jogador
	restaurar_movimento = jogador.is_physics_processing()

	jogador.velocity = Vector2.ZERO

	if jogador.has_method("animacao_parado"):
		jogador.call("animacao_parado")

	jogador.set_meta(&"operando_guindaste", true)

	preparar_camera()

	diagnosticar(
		"CONTROLE ATIVO. Use os comandos de andar "
		+ "para mover a garra. Interaja novamente para sair."
	)


func preparar_camera() -> void:
	AudioJogo.tocar(&"quadro", som_quadro)
	if not Cooperativo.adquirir_camera(self):
		return
	if is_instance_valid(camera):
		camera_em_uso = camera
	else:
		camera_em_uso = get_viewport().get_camera_2d()

	if not is_instance_valid(camera_em_uso):
		Cooperativo.liberar_camera(self)
		diagnosticar("Controle ativo, mas nenhuma câmera encontrada.")
		return

	interromper_tween()

	zoom_original = camera_em_uso.zoom
	posicao_original = camera_em_uso.position
	suavizacao_original = camera_em_uso.position_smoothing_enabled
	camera_capturada = true

	camera_em_uso.make_current()
	camera_em_uso.position_smoothing_enabled = false

	atualizar_camera()
	camera_em_uso.reset_smoothing()

	tween_camera = create_tween()
	tween_camera.tween_property(
		camera_em_uso,
		"zoom",
		zoom_original * fator_zoom,
		maxf(duracao_transicao, 0.01)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func atualizar_camera() -> void:
	if not camera_capturada:
		return

	if not is_instance_valid(camera_em_uso):
		return

	if not is_instance_valid(operador):
		return

	if not is_instance_valid(guindaste):
		return

	camera_em_uso.global_position = (
		operador.global_position + guindaste.global_position
	) / 2.0


func interromper_tween() -> void:
	if tween_camera != null and tween_camera.is_valid():
		tween_camera.kill()

	tween_camera = null


func restaurar_camera(animar: bool) -> void:
	if not camera_capturada:
		return

	camera_capturada = false
	interromper_tween()

	if not is_instance_valid(camera_em_uso):
		return

	camera_em_uso.position = posicao_original
	camera_em_uso.position_smoothing_enabled = suavizacao_original
	camera_em_uso.reset_smoothing()

	if animar:
		tween_camera = create_tween()
		tween_camera.tween_property(
			camera_em_uso,
			"zoom",
			zoom_original,
			maxf(duracao_transicao, 0.01)
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		camera_em_uso.zoom = zoom_original


func encerrar_controle() -> void:
	AudioJogo.tocar(&"quadro", som_quadro)
	var jogador: CharacterBody2D = operador
	operador = null

	if is_instance_valid(guindaste):
		if guindaste.has_method("encerrar_controle"):
			guindaste.call("encerrar_controle", jogador)

	if is_instance_valid(jogador):
		if jogador.get("morto") != true:
			jogador.set_meta(&"operando_guindaste", false)

	restaurar_movimento = false
	restaurar_camera(true)
	if tween_camera != null and tween_camera.is_valid():
		tween_camera.finished.connect(func(): Cooperativo.liberar_camera(self))
	else:
		Cooperativo.liberar_camera(self)

	diagnosticar("Controle encerrado.")


func _exit_tree() -> void:
	Cooperativo.liberar_camera(self)
	if is_instance_valid(guindaste):
		if guindaste.has_method("encerrar_controle"):
			guindaste.call("encerrar_controle", operador)

	if is_instance_valid(operador):
		if operador.get("morto") != true:
			operador.set_meta(&"operando_guindaste", false)

	restaurar_camera(false)
	interromper_tween()

	if is_instance_valid(camera_em_uso):
		camera_em_uso.zoom = zoom_original
