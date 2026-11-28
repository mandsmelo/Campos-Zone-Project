extends Area2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_coletar: AudioStream
signal recolhida(identificador: StringName, jogador: CharacterBody2D)
@export var identificador_chave: StringName = &"chave_lula"
@export var cena_visual: PackedScene
@export var acao_interagir: StringName = &"interagir"
var coletada: bool = false
var visual_personalizado: Node2D
func _ready() -> void:
	add_to_group("chaves_chefes")
	if ProgressoJogo.get_meta(identificador_chave, false) == true:
		queue_free()
		return
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	z_index = 8
	var colisor := CollisionShape2D.new()
	var forma := CircleShape2D.new()
	forma.radius = 20
	colisor.shape = forma
	add_child(colisor)
	if cena_visual != null:
		var instancia: Node = cena_visual.instantiate()
		if instancia is Node2D:
			visual_personalizado = instancia as Node2D
			add_child(visual_personalizado)
		else:
			instancia.free()
func _unhandled_input(event: InputEvent) -> void:
	if coletada or event.is_echo(): return
	var player: CharacterBody2D = Cooperativo.principal
	if not is_instance_valid(player):
		player = get_tree().current_scene.get_node_or_null("Player") as CharacterBody2D
	var jogador: CharacterBody2D = Cooperativo.jogador_na_interacao(self, player, event, acao_interagir)
	if not is_instance_valid(jogador): return
	get_viewport().set_input_as_handled()
	coletar(jogador)
func coletar(jogador: CharacterBody2D) -> void:
	AudioJogo.tocar(&"coletar", som_coletar)
	if coletada or ProgressoJogo.get_meta(identificador_chave, false) == true: return
	coletada = true
	ProgressoJogo.set_meta(identificador_chave, true)
	recolhida.emit(identificador_chave, jogador)
	queue_free()
func _draw() -> void:
	if visual_personalizado != null: return
	draw_arc(Vector2(-6,0), 5, 0, TAU, 16, Color(1,0.8,0.16), 3)
	draw_line(Vector2(-1,0), Vector2(12,0), Color(1,0.8,0.16), 3)
	draw_line(Vector2(8,0), Vector2(8,5), Color(1,0.8,0.16), 3)
	draw_line(Vector2(12,0), Vector2(12,4), Color(1,0.8,0.16), 3)
