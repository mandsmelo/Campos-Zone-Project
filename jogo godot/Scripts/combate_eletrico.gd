extends Node2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_choque: AudioStream
@export var som_erro: AudioStream

@export_group("Referências")
@export var player: CharacterBody2D
@export var lanterna: Node

@export_group("Jogador")
@export var identificador_jogador: StringName = &"jogador_1"
@export var acao_atirar: StringName = &"atirar"

@export_group("Taser")
@export var alcance_taser: float = 100.0
@export var dano_taser: float = 50.0
@export var consumo_taser: float = 12.0
@export var intervalo_taser: float = 0.5

@export_group("Arma de choque")
@export var alcance_arma: float = 180.0
@export var dano_arma: float = 100.0
@export var consumo_arma: float = 25.0
@export var intervalo_arma: float = 1.0

@export_group("Raio")
@export var cor_raio: Color = Color(0.3, 0.85, 1.0)
@export var largura_raio: float = 2.0
@export var duracao_raio: float = 0.15

@export_group("Obstáculos")
# Marque somente as camadas físicas usadas como obstáculos.
@export_flags_2d_physics var mascara_obstaculos: int = 1

@export_group("Depuração")
@export var mostrar_diagnostico: bool = false

var tempo_ate_disparo: float = 0.0
var configurado: bool = false


func _ready() -> void:
	if not is_instance_valid(player):
		player = get_parent() as CharacterBody2D

	if not is_instance_valid(player):
		push_error(
			"CombateEletrico: coloque este nó dentro do player "
			+ "ou preencha a referência Player."
		)
		return

	if not is_instance_valid(lanterna):
		lanterna = player.get_node_or_null("Lanterna")

	if not is_instance_valid(lanterna):
		push_error("CombateEletrico: preencha Lanterna.")
		return

	if lanterna.get("bateria_atual") == null:
		push_error(
			"CombateEletrico: a Lanterna precisa de bateria_atual."
		)
		return

	if not InputMap.has_action(acao_atirar):
		push_error(
			"CombateEletrico: a ação de atirar não existe "
			+ "no Mapa de Entrada."
		)
		return

	identificador_jogador = Cooperativo.id_jogador(player)
	configurado = true


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("COMBATE: ", texto)


func _physics_process(delta: float) -> void:
	tempo_ate_disparo = maxf(tempo_ate_disparo - delta, 0.0)

	if not configurado:
		return

	if not is_instance_valid(player):
		return

	# Não dispara durante diálogos, cutscenes ou morte.
	if not player.is_physics_processing():
		return

	if player.get("morto") == true or player.get_meta(&"operando_guindaste", false):
		return

	var acao: StringName = acao_atirar

	# Usa o comando do jogador correto no cooperativo.
	if player.has_method("acao_local"):
		acao = StringName(player.call("acao_local", acao_atirar))

	if not InputMap.has_action(acao):
		return

	if Input.is_action_just_pressed(acao):
		tentar_disparar()


func tentar_disparar() -> void:
	if not configurado:
		return

	if not is_instance_valid(player):
		return

	if tempo_ate_disparo > 0.0:
		diagnosticar("Aguardando o próximo disparo.")
		return

	var arma: Dictionary = InventarioJogo.obter_arma(
		identificador_jogador
	)

	if arma.is_empty():
		diagnosticar("Nenhuma arma equipada.")
		return

	var tipo: String = String(arma.get("tipo", ""))

	var alcance: float = 0.0
	var dano: float = 0.0
	var consumo: float = 0.0
	var intervalo: float = 0.0
	var limite_alvos: int = 1

	match tipo:
		"taser":
			alcance = alcance_taser
			dano = dano_taser
			consumo = consumo_taser
			intervalo = intervalo_taser
			limite_alvos = 2

		"arma_choque":
			alcance = alcance_arma
			dano = dano_arma
			consumo = consumo_arma
			intervalo = intervalo_arma
			limite_alvos = 1

		_:
			diagnosticar("Tipo de arma desconhecido: " + tipo)
			return

	if not is_instance_valid(lanterna):
		return

	var custo: float = maxf(consumo, 0.0)
	var bateria: float = float(lanterna.get("bateria_atual"))

	if bateria < custo:
		AudioJogo.tocar(&"erro", som_erro)
		diagnosticar("Bateria insuficiente.")
		return

	var alvos: Array[Node2D] = obter_alvos(
		maxf(alcance, 0.0),
		limite_alvos
	)

	if alvos.is_empty():
		diagnosticar(
			"Nenhum alvo disponível ao alcance e sem obstáculos."
		)
		return

	# O custo é por disparo, mesmo quando atinge dois alvos.
	lanterna.set(
		"bateria_atual",
		maxf(bateria - custo, 0.0)
	)

	if lanterna.has_method("atualizar_indicador_bateria"):
		lanterna.call("atualizar_indicador_bateria")

	AudioJogo.tocar(&"choque", som_choque)
	tempo_ate_disparo = maxf(intervalo, 0.05)

	for alvo in alvos:
		if not alvo_disponivel(alvo):
			continue

		var ponto: Node2D = obter_ponto_alvo(alvo)

		if not is_instance_valid(ponto):
			continue

		criar_raio(
			player.global_position,
			ponto.global_position
		)

		if alvo.has_method("receber_choque"):
			# Tentáculo: esconde temporariamente.
			# Não aplica o dano elétrico dos zumbis.
			alvo.call("receber_choque")

			diagnosticar(
				"Choque aplicado em: " + String(alvo.name)
			)
		else:
			# Mantém o comportamento dos zumbis.
			alvo.call(
				"receber_dano_eletrico",
				maxf(dano, 0.0)
			)

	diagnosticar(
		"Disparo realizado. Alvos: %s | Bateria: %s"
		% [
			alvos.size(),
			lanterna.get("bateria_atual")
		]
	)


func alvo_disponivel(alvo: Node2D) -> bool:
	if not is_instance_valid(alvo):
		return false

	if alvo.is_queued_for_deletion():
		return false

	# Tentáculo do script que já montamos.
	if alvo.has_method("receber_choque"):
		if alvo.has_method("pode_ser_destruido"):
			# Essa função retorna true apenas quando
			# o tentáculo está parado ou atacando.
			return bool(alvo.call("pode_ser_destruido"))

		# Permite futuramente outros alvos com reação ao choque.
		if alvo.has_method("pode_receber_disparo"):
			return bool(alvo.call("pode_receber_disparo"))

		return false

	# Alvos elétricos antigos dos zumbis.
	if not alvo.has_method("receber_dano_eletrico"):
		return false

	if not alvo.has_method("pode_receber_disparo"):
		return false

	return bool(alvo.call("pode_receber_disparo"))


func obter_ponto_alvo(alvo: Node2D) -> Node2D:
	if not is_instance_valid(alvo):
		return null

	if alvo.has_method("receber_choque"):
		# O tentáculo é um Node2D, não um CharacterBody2D.
		return alvo

	# Os alvos dos zumbis guardam a referência ao corpo.
	return alvo.get("zumbi") as Node2D


func obter_alvos(
	alcance: float,
	limite: int
) -> Array[Node2D]:
	var candidatos: Array[Node2D] = []

	for no in get_tree().get_nodes_in_group("alvos_eletricos"):
		var alvo := no as Node2D

		if not alvo_disponivel(alvo):
			continue

		var ponto: Node2D = obter_ponto_alvo(alvo)

		if not is_instance_valid(ponto):
			continue

		var distancia: float = player.global_position.distance_to(
			ponto.global_position
		)

		if distancia > alcance:
			continue

		if caminho_bloqueado(ponto):
			continue

		candidatos.append(alvo)

	# Os alvos mais próximos têm prioridade.
	candidatos.sort_custom(
		func(a: Node2D, b: Node2D) -> bool:
			var ponto_a: Node2D = obter_ponto_alvo(a)
			var ponto_b: Node2D = obter_ponto_alvo(b)

			return player.global_position.distance_squared_to(
				ponto_a.global_position
			) < player.global_position.distance_squared_to(
				ponto_b.global_position
			)
	)

	var resultado: Array[Node2D] = []

	for alvo in candidatos:
		if resultado.size() >= limite:
			break

		resultado.append(alvo)

	return resultado


func caminho_bloqueado(ponto: Node2D) -> bool:
	var consulta := PhysicsRayQueryParameters2D.create(
		player.global_position,
		ponto.global_position,
		mascara_obstaculos
	)

	var excluidos: Array[RID] = [player.get_rid()]

	# Zumbis têm corpo físico; tentáculos podem ser só Node2D.
	if ponto is CollisionObject2D:
		var corpo := ponto as CollisionObject2D
		excluidos.append(corpo.get_rid())

	consulta.exclude = excluidos
	consulta.collide_with_areas = false
	consulta.collide_with_bodies = true

	var resultado: Dictionary = (
		player.get_world_2d().direct_space_state.intersect_ray(
			consulta
		)
	)

	return not resultado.is_empty()


func criar_raio(inicio: Vector2, fim: Vector2) -> void:
	var linha := Line2D.new()

	linha.width = maxf(largura_raio, 0.5)
	linha.default_color = cor_raio
	linha.z_index = 20
	linha.top_level = true

	add_child(linha)
	linha.global_transform = Transform2D.IDENTITY

	var diferenca: Vector2 = fim - inicio
	var lateral: Vector2 = (
		diferenca.normalized().orthogonal()
	)

	var pontos := PackedVector2Array()
	pontos.append(inicio)

	for indice in range(1, 6):
		var proporcao: float = float(indice) / 6.0
		var ponto: Vector2 = inicio.lerp(fim, proporcao)

		ponto += lateral * randf_range(-5.0, 5.0)
		pontos.append(ponto)

	pontos.append(fim)
	linha.points = pontos

	var tween := create_tween()

	tween.tween_property(
		linha,
		"modulate:a",
		0.0,
		maxf(duracao_raio, 0.02)
	)

	tween.tween_callback(linha.queue_free)
