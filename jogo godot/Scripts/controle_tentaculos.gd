extends Node

signal quantidade_alterada(restantes: int)
signal todos_tentaculos_eliminados

@export_group("Referências")
@export var cena_tentaculo: PackedScene
@export var pontos_tentaculos: Node2D
@export var recipiente_tentaculos: Node2D

# Opcional: referência usada pelo script de detecção.
@export var player_teste: Node2D

@export_group("Troca de posições")
@export var intervalo_troca: float = 7.0
@export var atraso_primeiro_surgimento: float = 1.0
@export_range(1, 32, 1)
var maximo_expostos: int = 4

@export_group("Distância entre tentáculos expostos")
@export var distancia_minima: float = 70.0

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

var tentaculos: Array[Node2D] = []
var timer_troca: Timer
var restantes: int = 0


func _ready() -> void:
	if cena_tentaculo == null:
		push_error("ControleTentaculos: preencha Cena Tentaculo.")
		return

	if not is_instance_valid(pontos_tentaculos):
		push_error("ControleTentaculos: preencha Pontos Tentaculos.")
		return

	if not is_instance_valid(recipiente_tentaculos):
		push_error(
			"ControleTentaculos: preencha Recipiente Tentaculos."
		)
		return

	criar_buracos()

	if restantes == 0:
		push_warning(
			"ControleTentaculos: nenhum Marker2D válido encontrado."
		)
		return

	timer_troca = Timer.new()
	timer_troca.one_shot = true
	timer_troca.timeout.connect(_ao_trocar)
	add_child(timer_troca)

	timer_troca.start(maxf(atraso_primeiro_surgimento, 0.05))


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("TENTÁCULOS: ", texto)


func criar_buracos() -> void:
	for ponto in pontos_tentaculos.get_children():
		if not ponto is Marker2D:
			continue

		var instancia: Node = cena_tentaculo.instantiate()
		var tentaculo := instancia as Node2D

		if tentaculo == null:
			instancia.free()
			push_error("A cena do tentáculo precisa ter raiz Node2D.")
			continue

		if (
			not tentaculo.has_method("brotar")
			or not tentaculo.has_method("pode_brotar")
			or not tentaculo.has_method("recolher_por_troca")
			or not tentaculo.has_signal("destruido")
		):
			tentaculo.free()
			push_error(
				"Use tentaculo_aleatorio.gd na raiz "
				+ "da cena do tentáculo."
			)
			continue

		# Define a referência antes de executar o _ready.
		if is_instance_valid(player_teste):
			tentaculo.set("player_teste", player_teste)

		# Converte a posição do marcador para o recipiente.
		tentaculo.position = recipiente_tentaculos.to_local(
			ponto.global_position
		)

		recipiente_tentaculos.add_child(tentaculo)

		tentaculo.connect(
			"destruido",
			_ao_destruir_tentaculo.bind(tentaculo)
		)

		tentaculos.append(tentaculo)

	restantes = tentaculos.size()
	quantidade_alterada.emit(restantes)

	diagnosticar("Buracos criados: " + str(restantes))


func _ao_trocar() -> void:
	if restantes <= 0:
		return

	var candidatos: Array[Node2D] = []

	for tentaculo in tentaculos:
		if not is_instance_valid(tentaculo):
			continue

		if tentaculo.is_queued_for_deletion():
			continue

		if bool(tentaculo.call("pode_brotar")):
			candidatos.append(tentaculo)
		else:
			# Recolhe os expostos para trocar de posição.
			# A função ignora os que estão sendo destruídos.
			tentaculo.call("recolher_por_troca")

	candidatos.shuffle()

	var escolhidos: Array[Node2D] = []

	for candidato in candidatos:
		if escolhidos.size() >= maximo_expostos:
			break

		if not respeita_distancia(candidato, escolhidos):
			continue

		escolhidos.append(candidato)

	for tentaculo in escolhidos:
		tentaculo.call("brotar")

	diagnosticar(
		"Novos tentáculos surgindo: %s | Restantes: %s"
		% [escolhidos.size(), restantes]
	)

	# Lê o valor novamente a cada ciclo.
	timer_troca.start(maxf(intervalo_troca, 0.1))


func respeita_distancia(
	candidato: Node2D,
	escolhidos: Array[Node2D]
) -> bool:
	for outro in escolhidos:
		var distancia: float = candidato.global_position.distance_to(
			outro.global_position
		)

		if distancia < maxf(distancia_minima, 0.0):
			return false

	return true


func _ao_destruir_tentaculo(tentaculo: Node2D) -> void:
	if not tentaculos.has(tentaculo):
		return

	tentaculos.erase(tentaculo)
	restantes = tentaculos.size()

	quantidade_alterada.emit(restantes)
	diagnosticar("Restantes: " + str(restantes))

	if restantes == 0:
		if is_instance_valid(timer_troca):
			timer_troca.stop()

		preload("res://Scripts/narrativa_demo.gd").registrar("tentaculos_eliminados")
		todos_tentaculos_eliminados.emit()
		diagnosticar("Todos os tentáculos foram eliminados.")
