extends "res://tentaculo.gd"

@export_group("Buraco aberto")
@export var buraco_mata_instantaneamente: bool = true

@onready var area_buraco: Area2D = $Alvo

var liberado_para_surgir: bool = false
var bloqueado_ate: int = 0
var aviso_checkpoint_exibido: bool = false


func _ready() -> void:
	super._ready()

	if not configurado:
		return

	if area_buraco == null:
		push_error(
			"Tentáculo: falta a Area2D chamada Alvo."
		)
		configurado = false
		return

	area_buraco.monitoring = true
	area_buraco.monitorable = true

	estado = Estado.ESCONDIDO

	recarga.stop()
	espera.stop()
	sprite.stop()

	visual.hide()
	buraco.show()
	buraco.stop()
	buraco.animation = &"default"
	buraco.frame = 0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)

	if not configurado:
		return

	if not buraco_mata_instantaneamente:
		return

	# A queda só acontece enquanto o tentáculo está escondido.
	if estado != Estado.ESCONDIDO:
		return

	_verificar_queda()


func _verificar_queda() -> void:
	for corpo in area_buraco.get_overlapping_bodies():
		var jogador := corpo as CharacterBody2D

		if jogador == null:
			continue

		if not jogador.has_method("morrer"):
			continue

		if not jogador.has_method("receber_impacto"):
			continue

		if jogador.get("morto") == true:
			continue

		_matar_por_queda(jogador)


func _matar_por_queda(jogador: CharacterBody2D) -> void:
	if ProgressoJogo.checkpoint.is_empty():
		if not aviso_checkpoint_exibido:
			aviso_checkpoint_exibido = true

			push_error(
				"Buraco: registre um checkpoint com ChegadaSala "
				+ "para permitir a morte e o retorno do player."
			)

		return

	# A queda ignora a invulnerabilidade de golpes.
	jogador.set("vida_atual", 0)
	jogador.emit_signal("vida_alterada", 0)
	jogador.call("morrer")


func _surgir() -> void:
	# Somente o controlador pode autorizar o surgimento.
	if not liberado_para_surgir:
		return

	liberado_para_surgir = false
	super._surgir()


func pode_brotar() -> bool:
	return (
		configurado
		and not is_queued_for_deletion()
		and estado == Estado.ESCONDIDO
		and Time.get_ticks_msec() >= bloqueado_ate
	)


func brotar() -> void:
	if not pode_brotar():
		return

	liberado_para_surgir = true
	_surgir()


func recolher_por_troca() -> void:
	if not configurado:
		return

	if (
		estado != Estado.PARADO
		and estado != Estado.ATACANDO
		and estado != Estado.SURGINDO
	):
		return

	estado = Estado.RECOLHENDO
	_iniciar_recolhimento(false)


func receber_choque() -> void:
	if not configurado or not pode_ser_destruido():
		return

	bloqueado_ate = Time.get_ticks_msec() + int(
		maxf(tempo_escondido, 0.0) * 1000.0
	)

	estado = Estado.RECOLHENDO
	_iniciar_recolhimento(false)


func _ao_terminar_buraco() -> void:
	match estado:
		Estado.SURGINDO:
			_ficar_parado()

		Estado.RECOLHENDO:
			estado = Estado.ESCONDIDO

			_parar_piscada()
			espera.stop()

			visual.hide()
			buraco.show()
			buraco.stop()
			buraco.frame = 0

		Estado.DESTRUINDO:
			_finalizar_destruicao()
