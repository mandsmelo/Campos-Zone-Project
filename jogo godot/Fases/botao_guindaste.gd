extends Area2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_quadro: AudioStream

@export_group("Referências")
@export var guindaste: Node2D
@export var player_teste: CharacterBody2D
@export var camera: Camera2D

@export_group("Interação")
@export var acao_interagir: StringName = &"interagir"
@export var grupo_players: StringName = &"player"
@export var distancia_interacao: float = 40.0

@export_group("Câmera do golpe")
# Menor valor = câmera mais afastada.
@export_range(0.1, 1.0, 0.05)
var fator_zoom: float = 0.5

@export var tempo_afastar: float = 0.4
@export var tempo_mostrar_resultado: float = 0.6
@export var tempo_retornar: float = 0.4

# Opcional: Marker2D colocado no centro da região da batalha.
# Vazio: enquadra entre o player e a área de impacto.
@export var centro_enquadramento: Marker2D

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

var ocupado: bool = false
var camera_em_uso: Camera2D = null
var camera_capturada: bool = false

var zoom_original: Vector2 = Vector2.ONE
var posicao_original: Vector2 = Vector2.ZERO
var suavizacao_original: bool = false

var tween_camera: Tween


func _ready() -> void:
	monitoring = true


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("BOTÃO: ", texto)


func _process(_delta: float) -> void:
	if ocupado:
		return

	for jogador in obter_jogadores():
		if not is_instance_valid(jogador):
			continue

		if not Cooperativo.pode_interagir(jogador):
			continue

		if not jogador.is_physics_processing():
			continue

		var perto: bool = overlaps_body(jogador)

		if not perto:
			perto = global_position.distance_to(
				jogador.global_position
			) <= maxf(distancia_interacao, 0.0)

		if not perto:
			continue

		var acao: StringName = acao_interagir

		if jogador.has_method("acao_local"):
			acao = StringName(
				jogador.call("acao_local", acao_interagir)
			)

		if not InputMap.has_action(acao):
			continue

		if Input.is_action_just_pressed(acao):
			executar_sequencia(jogador)
			return


func obter_jogadores() -> Array[CharacterBody2D]:
	var resultado: Array[CharacterBody2D] = []

	if is_instance_valid(player_teste):
		resultado.append(player_teste)

	for corpo in get_overlapping_bodies():
		var jogador := corpo as CharacterBody2D

		if jogador == null:
			continue

		if not jogador.has_method("acao_local"):
			continue

		if not resultado.has(jogador):
			resultado.append(jogador)

	for no in get_tree().get_nodes_in_group(grupo_players):
		var jogador := no as CharacterBody2D

		if jogador != null and not resultado.has(jogador):
			resultado.append(jogador)

	return resultado


func executar_sequencia(jogador: CharacterBody2D) -> void:
	if ocupado:
		return

	if not is_instance_valid(guindaste):
		push_warning("Botão: preencha Guindaste no Inspector.")
		return

	if not guindaste.has_method("acionar_descida"):
		push_warning("Botão: confira o script do guindaste.")
		return

	if not guindaste.has_signal("golpe_finalizado"):
		push_warning("Botão: falta o sinal golpe_finalizado.")
		return

	if guindaste.get("configurado") != true:
		diagnosticar("Guindaste ainda não está configurado.")
		return

	if guindaste.get("ocupado") == true:
		diagnosticar("O guindaste já está executando um golpe.")
		return

	# O outro jogador pode acionar a descida enquanto o painel
	# continua sendo operado. A câmera do painel tem prioridade.
	ocupado = true

	preparar_camera()

	if camera_capturada:
		diagnosticar("Afastando a câmera.")

		var destino: Vector2 = obter_centro(jogador)

		tween_camera = create_tween()
		tween_camera.set_parallel(true)

		tween_camera.tween_property(
			camera_em_uso,
			"zoom",
			zoom_original * fator_zoom,
			maxf(tempo_afastar, 0.01)
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		tween_camera.tween_property(
			camera_em_uso,
			"global_position",
			destino,
			maxf(tempo_afastar, 0.01)
		).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

		await tween_camera.finished

	if not is_instance_valid(guindaste):
		await retornar_camera()
		ocupado = false
		return

	# O golpe só começa depois que a câmera afastou.
	var iniciou: bool = bool(
		guindaste.call("acionar_descida")
	)

	if not iniciou:
		diagnosticar("O guindaste não conseguiu iniciar o golpe.")
		await retornar_camera()
		ocupado = false
		return

	diagnosticar("Mostrando a descida e o impacto.")

	# Aguarda a descida, o impacto e a subida completos.
	await Signal(guindaste, "golpe_finalizado")

	# Mantém o enquadramento um pouco para mostrar o resultado.
	await get_tree().create_timer(
		maxf(tempo_mostrar_resultado, 0.01)
	).timeout

	await retornar_camera()

	ocupado = false
	diagnosticar("Câmera devolvida ao player.")


func preparar_camera() -> void:
	if not Cooperativo.adquirir_camera(self):
		return
	if is_instance_valid(camera):
		camera_em_uso = camera
	else:
		camera_em_uso = get_viewport().get_camera_2d()

	if not is_instance_valid(camera_em_uso):
		Cooperativo.liberar_camera(self)
		diagnosticar("Nenhuma câmera encontrada; golpe sem zoom.")
		return

	interromper_tween()

	zoom_original = camera_em_uso.zoom
	posicao_original = camera_em_uso.position
	suavizacao_original = camera_em_uso.position_smoothing_enabled
	camera_capturada = true

	camera_em_uso.make_current()
	camera_em_uso.position_smoothing_enabled = false
	camera_em_uso.reset_smoothing()


func obter_centro(jogador: CharacterBody2D) -> Vector2:
	if is_instance_valid(centro_enquadramento):
		return centro_enquadramento.global_position

	var ponto_garra: Vector2 = guindaste.global_position
	var area := guindaste.get_node_or_null("AreaImpacto") as Node2D

	if is_instance_valid(area):
		ponto_garra = area.global_position

	return (jogador.global_position + ponto_garra) / 2.0


func retornar_camera() -> void:
	if not camera_capturada:
		return

	if not is_instance_valid(camera_em_uso):
		camera_capturada = false
		Cooperativo.liberar_camera(self)
		return

	interromper_tween()

	tween_camera = create_tween()
	tween_camera.set_parallel(true)

	# Retorna à posição local original.
	# Se a câmera é filha do player, volta a acompanhá-lo.
	tween_camera.tween_property(
		camera_em_uso,
		"position",
		posicao_original,
		maxf(tempo_retornar, 0.01)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween_camera.tween_property(
		camera_em_uso,
		"zoom",
		zoom_original,
		maxf(tempo_retornar, 0.01)
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await tween_camera.finished

	if is_instance_valid(camera_em_uso):
		camera_em_uso.position_smoothing_enabled = suavizacao_original
		camera_em_uso.reset_smoothing()

	camera_capturada = false
	Cooperativo.liberar_camera(self)


func interromper_tween() -> void:
	if tween_camera != null and tween_camera.is_valid():
		tween_camera.kill()

	tween_camera = null


func _exit_tree() -> void:
	Cooperativo.liberar_camera(self)
	interromper_tween()

	if camera_capturada and is_instance_valid(camera_em_uso):
		camera_em_uso.zoom = zoom_original
		camera_em_uso.position = posicao_original
		camera_em_uso.position_smoothing_enabled = suavizacao_original
		camera_em_uso.reset_smoothing()

	camera_capturada = false
