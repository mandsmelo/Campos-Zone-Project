extends RefCounted

static func jogadores(no: Node) -> Array[CharacterBody2D]:
	var lista: Array[CharacterBody2D] = []
	for item in no.get_tree().get_nodes_in_group("player"):
		var jogador := item as CharacterBody2D
		if is_instance_valid(jogador) and jogador.get("morto") != true:
			lista.append(jogador)
	return lista

static func bloqueado(no: Node) -> bool:
	for caixa in no.get_tree().get_nodes_in_group("caixas_dialogo"):
		if caixa.get("ativo") == true:
			return true
	var lista := jogadores(no)
	return lista.is_empty() or not lista[0].is_physics_processing()

static func exclusoes(no: Node) -> Array[RID]:
	var lista: Array[RID] = []
	for jogador in jogadores(no):
		lista.append(jogador.get_rid())
	for chefe in no.get_tree().get_nodes_in_group("chefes_ti"):
		if chefe is CollisionObject2D:
			lista.append(chefe.get_rid())
	return lista

static func atingir(jogador: CharacterBody2D, direcao: Vector2) -> void:
	if jogador.has_method("receber_impacto"):
		jogador.call("receber_impacto", direcao, 140.0, 0.18)

static func duracao(sprite: AnimatedSprite2D, nome: StringName) -> float:
	if not sprite.sprite_frames.has_animation(nome):
		return 0.2
	var frames := sprite.sprite_frames
	var total: float = 0.0
	for i in range(frames.get_frame_count(nome)):
		total += frames.get_frame_duration(nome, i)
	return total / maxf(frames.get_animation_speed(nome) * absf(sprite.speed_scale), 0.01)
