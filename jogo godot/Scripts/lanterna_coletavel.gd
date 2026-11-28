extends Area2D

@export var player: CharacterBody2D

@export_enum("normal", "uv")
var tipo_lanterna: String = "uv"

@export var id_objeto: StringName = &"lanterna_uv_ti"
@export var imagem: Texture2D
@export var acao_interagir: StringName = &"interagir"

var e_descarte: bool = false
var configurado: bool = false


func _ready() -> void:
	if not is_instance_valid(player) or id_objeto == &"":
		push_error(
			"Lanterna coletável: preencha Player e Id Objeto."
		)
		return

	var recolhidas: Dictionary = ProgressoJogo.get_meta(
		&"lanternas_recolhidas",
		{}
	)

	if not e_descarte and recolhidas.has(String(id_objeto)):
		hide()
		queue_free()
		return

	if not InputMap.has_action(acao_interagir):
		push_error(
			"Lanterna coletável: confira Acao Interagir."
		)
		return

	# Cria o colisor de interação automaticamente.
	var forma := CollisionShape2D.new()
	var circulo := CircleShape2D.new()

	circulo.radius = 20.0
	forma.shape = circulo

	add_child(forma)

	if imagem != null:
		var desenho := Sprite2D.new()
		desenho.texture = imagem

		desenho.texture_filter = (
			CanvasItem.TEXTURE_FILTER_NEAREST
		)

		add_child(desenho)
	else:
		var nome := Label.new()

		nome.text = (
			"Lanterna UV"
			if tipo_lanterna == "uv"
			else "Lanterna"
		)

		add_child(nome)

	collision_layer = 0
	collision_mask = player.collision_layer
	monitoring = true

	configurado = true


func _unhandled_input(event: InputEvent) -> void:
	if not configurado:
		return
	var jogador: CharacterBody2D = Cooperativo.jogador_na_interacao(self, player, event, acao_interagir)
	if not is_instance_valid(jogador):
		return
	var luz: Node = jogador.get_node_or_null("Lanterna")
	if not is_instance_valid(luz) or not luz.has_method("trocar_lanterna"):
		return
	get_viewport().set_input_as_handled()
	if luz.call("trocar_lanterna", tipo_lanterna, id_objeto, imagem):
		if tipo_lanterna == "uv":
			preload("res://Scripts/narrativa_demo.gd").registrar("lanterna_uv")
		configurado = false
		hide()
		set_deferred("monitoring", false)
		queue_free()
