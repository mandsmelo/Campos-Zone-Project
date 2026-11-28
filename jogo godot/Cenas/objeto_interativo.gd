extends Node2D

@export_group("Informações do objeto")
@export var nome_objeto: String = "Caixa"
@export_multiline var descricao: String = "Não há nada nessa caixa."
@export var curiosidades: Array[String] = []
@export var interacao_habilitada: bool = true

@export_group("Referências")
@export var area_interacao: Area2D
@export var player: CharacterBody2D
@export var caixa_dialogo: Node

@export_group("Interação")
@export var acao_interagir: StringName = &"interagir"

var configurado: bool = false


func _ready() -> void:
	if not is_instance_valid(area_interacao):
		area_interacao = get_node_or_null("Interacao") as Area2D

	if not is_instance_valid(area_interacao):
		area_interacao = get_node_or_null("Area2D") as Area2D

	if not is_instance_valid(area_interacao):
		for filho in get_children():
			if filho is Area2D:
				area_interacao = filho as Area2D
				break

	if not is_instance_valid(area_interacao):
		push_error(
			"Objeto '%s': arraste a Area2D para Area Interacao."
			% name
		)
		return

	area_interacao.monitoring = true

	add_to_group("objetos_inspecionaveis")
	add_to_group("profundidade_objeto")

	configurado = true


func _resolver_referencias() -> void:
	var cena: Node = get_tree().current_scene

	if not is_instance_valid(cena):
		return

	if not is_instance_valid(player):
		player = cena.get_node_or_null("Player") as CharacterBody2D

	if not is_instance_valid(caixa_dialogo):
		caixa_dialogo = cena.get_node_or_null(
			"InterfaceDialogo/CaixaDialogo"
		)


func _unhandled_input(event: InputEvent) -> void:
	if not configurado or not interacao_habilitada:
		return

	if event.is_echo():
		return

	_resolver_referencias()

	if not is_instance_valid(caixa_dialogo):
		return

	if not caixa_dialogo.has_method("iniciar_dialogo"):
		return

	if (
		caixa_dialogo.get("configurado") != true
		or caixa_dialogo.get("ativo") == true
	):
		return

	var cooperativo: Node = get_node_or_null("/root/Cooperativo")

	if not is_instance_valid(cooperativo):
		return

	var jogador := cooperativo.call(
		"jogador_na_interacao",
		area_interacao,
		player,
		event,
		acao_interagir
	) as CharacterBody2D

	if not is_instance_valid(jogador):
		return

	if not _mais_proximo(jogador):
		return

	get_viewport().set_input_as_handled()

	var falas: Array[Dictionary] = []

	if not descricao.strip_edges().is_empty():
		falas.append({
			"nome": nome_objeto,
			"texto": descricao,
			"tipo": 2
		})

	for curiosidade in curiosidades:
		if not curiosidade.strip_edges().is_empty():
			falas.append({
				"nome": nome_objeto,
				"texto": curiosidade,
				"tipo": 2
			})

	if falas.is_empty():
		falas.append({
			"nome": nome_objeto,
			"texto": "Você encontrou: " + nome_objeto + ".",
			"tipo": 2
		})

	caixa_dialogo.call("iniciar_dialogo", falas)


func _mais_proximo(jogador: CharacterBody2D) -> bool:
	var distancia: float = jogador.global_position.distance_squared_to(
		global_position
	)

	for objeto in get_tree().get_nodes_in_group(
		"objetos_inspecionaveis"
	):
		if (
			objeto == self
			or not objeto is Node2D
			or objeto.is_queued_for_deletion()
		):
			continue

		if objeto.get("configurado") != true:
			continue

		if objeto.get("interacao_habilitada") != true:
			continue

		var area := objeto.get("area_interacao") as Area2D

		if not is_instance_valid(area):
			continue

		if not area.overlaps_body(jogador):
			continue

		var outra: float = (
			jogador.global_position.distance_squared_to(
				objeto.global_position
			)
		)

		if outra < distancia:
			return false

		if (
			is_equal_approx(outra, distancia)
			and objeto.get_instance_id() < get_instance_id()
		):
			return false

	return true
