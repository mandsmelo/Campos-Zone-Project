extends Node2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_splash: AudioStream
@export var som_escorregar: AudioStream
# Visual e colisão dos ataques: nenhum arquivo de imagem necessário.
const U = preload("res://Scripts/Chefes/util_batalha.gd")
@export_enum("folha", "bola", "gota", "poca", "guiada", "tinta", "poca_tinta") var tipo: String = "folha"
@export var velocidade: float = 100.0
@export var tempo_vida: float = 5.0
@export var raio: float = 7.0
@export var quantidade_gotas: int = 8
@export var duracao_poca: float = 14.0
@export_flags_2d_physics var mascara_paredes: int = 1
@export var curva_guiada_graus: float = 110.0
var alvo_guiado: CharacterBody2D
@export_group("Cenas visuais opcionais — vazio usa desenho por código")
@export var usar_colisao_da_cena: bool = true
@export var cena_visual: PackedScene
@export var cena_gota: PackedScene
@export var cena_poca: PackedScene
@export_group("Tinta")
@export var distancia_impacto_tinta: float = 3.0
@export var velocidade_escorregao: float = 260.0
@export var tempo_maximo_escorregao: float = 0.9
@export var intervalo_escorregao: float = 1.5
var colisoes_visuais: Array[CollisionShape2D] = []
var forma_poca: ConvexPolygonShape2D
var raio_forma_poca: float = -1.0
var visual_personalizado: Node2D
var lula_origem: Node2D
var direcao := Vector2.RIGHT
var origem: Node2D
var idade: float = 0.0
var encerrado: bool = false

func _ready() -> void:
	add_to_group("ataques_ti")
	if tipo in ["poca", "poca_tinta"]:
		add_to_group("pocas_agua" if tipo == "poca" else "pocas_tinta")
		z_index = -1
	else:
		z_index = 5
	preparar_visual()

func _physics_process(delta: float) -> void:
	if encerrado or U.bloqueado(self):
		return
	idade += delta
	if tipo not in ["poca", "poca_tinta"]:
		if tipo == "guiada":
			if not is_instance_valid(alvo_guiado) or alvo_guiado.get("morto") == true:
				var lista := U.jogadores(self)
				alvo_guiado = lista.pick_random() if not lista.is_empty() else null
			if is_instance_valid(alvo_guiado):
				var destino_angulo: float = global_position.direction_to(alvo_guiado.global_position).angle()
				direcao = Vector2.RIGHT.rotated(rotate_toward(direcao.angle(), destino_angulo, deg_to_rad(curva_guiada_graus) * delta))
		mover_projetil(delta)
	elif tipo == "poca_tinta":
		verificar_escorregao()
	if idade >= tempo_vida and not encerrado:
		if tipo in ["bola", "guiada", "tinta"]:
			estourar(tipo == "bola")
		else:
			encerrar()
	if is_instance_valid(visual_personalizado) and tipo == "folha":
		var onda: float = sin(idade * 13.0)
		visual_personalizado.position = Vector2(0, onda * 2.0)
		visual_personalizado.rotation = direcao.angle() + onda * 0.25
		visual_personalizado.scale.x = 0.65 + absf(cos(idade * 7.0)) * 0.35
	queue_redraw()

func parede(inicio: Vector2, fim: Vector2) -> Dictionary:
	var consulta := PhysicsRayQueryParameters2D.create(inicio, fim, mascara_paredes)
	var ignorados: Array[RID] = U.exclusoes(self)
	if tipo == "tinta":
		for corpo in get_tree().get_nodes_in_group("ignorar_tinta_lula"):
			if corpo is CollisionObject2D: ignorados.append(corpo.get_rid())
		if is_instance_valid(lula_origem):
			var corpos: Variant = lula_origem.get("corpos_ignorados_pela_tinta")
			if corpos is Array:
				for corpo in corpos:
					if is_instance_valid(corpo): ignorados.append(corpo.get_rid())
	consulta.exclude = ignorados
	consulta.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_ray(consulta)

func mover_projetil(delta: float) -> void:
	var inicio: Vector2 = global_position
	var destino: Vector2 = inicio + direcao.normalized() * velocidade * delta
	var colisao: Dictionary = parede(inicio, destino)
	if not colisao.is_empty():
		destino = colisao["position"]
	for jogador in U.jogadores(self):
		var perto := Geometry2D.get_closest_point_to_segment(jogador.global_position, inicio, destino)
		var distancia_acerto: float = distancia_impacto_tinta if tipo == "tinta" else raio + 10.0
		if perto.distance_to(jogador.global_position) <= distancia_acerto:
			global_position = jogador.global_position if tipo == "tinta" else perto
			if tipo != "tinta":
				U.atingir(jogador, direcao)
			if tipo in ["bola", "guiada", "tinta"]:
				estourar(false)
			else:
				encerrar()
			return
	global_position = destino
	if not colisao.is_empty():
		if tipo in ["bola", "guiada", "tinta"]:
			global_position += (colisao["normal"] as Vector2) * 5.0
			estourar(tipo == "bola")
		else:
			encerrar()

func criar(novo_tipo: String, posicao: Vector2, sentido: Vector2) -> Node2D:
	var ataque: Node2D = get_script().new()
	ataque.set("tipo", novo_tipo)
	ataque.set("direcao", sentido)
	ataque.set("mascara_paredes", mascara_paredes)
	ataque.set("cena_gota", cena_gota)
	ataque.set("cena_poca", cena_poca)
	ataque.set("lula_origem", lula_origem)
	ataque.set("origem", origem)
	if novo_tipo == "gota":
		ataque.set("cena_visual", cena_gota)
	elif novo_tipo in ["poca", "poca_tinta"]:
		ataque.set("cena_visual", cena_poca)
	if novo_tipo in ["poca", "poca_tinta"]:
		ataque.set("raio", 34.0)
	elif novo_tipo == "gota":
		ataque.set("raio", 3.0)
	get_parent().add_child(ataque)
	ataque.global_position = posicao
	return ataque

func estourar(fragmentar: bool = true) -> void:
	if encerrado:
		return
	AudioJogo.tocar(&"splash", som_splash, global_position)
	encerrado = true
	if fragmentar:
		for i in range(maxi(quantidade_gotas, 1)):
			var sentido := Vector2.RIGHT.rotated(TAU * float(i) / float(maxi(quantidade_gotas, 1)))
			var gota := criar("gota", global_position + sentido * 5.0, sentido)
			gota.set("velocidade", 95.0)
			gota.set("tempo_vida", 2.5)
	var poca := criar("poca_tinta" if tipo == "tinta" else "poca", global_position, Vector2.ZERO)
	poca.set("tempo_vida", duracao_poca)
	queue_free()

func encerrar() -> void:
	encerrado = true
	queue_free()

func contem(ponto: Vector2) -> bool:
	return not encerrado and global_position.distance_to(ponto) <= raio

func consumir() -> void:
	encerrar()

func _draw() -> void:
	if is_instance_valid(visual_personalizado):
		return
	if tipo == "folha":
		# Só o desenho oscila; a trajetória de colisão permanece previsível.
		var ondulacao: float = sin(idade * 13.0)
		draw_set_transform(Vector2(0, ondulacao * 2.0), direcao.angle() + ondulacao * 0.25, Vector2(0.65 + absf(cos(idade * 7.0)) * 0.35, 1))
		draw_rect(Rect2(-7, -5, 14, 10), Color.WHITE)
		draw_rect(Rect2(-7, -5, 14, 10), Color(0.5, 0.55, 0.65), false, 1.0)
		for y in [-2, 1, 3]:
			draw_line(Vector2(-4, y), Vector2(3, y), Color(0.5, 0.6, 0.7), 1.0)
	elif tipo in ["poca", "poca_tinta"]:
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.6))
		draw_circle(Vector2.ZERO, raio, Color(0.17, 0.05, 0.25, minf(0.85, maxf(tempo_vida - idade, 0.0))) if tipo == "poca_tinta" else Color(0.1, 0.55, 0.85, minf(0.65, maxf(tempo_vida - idade, 0.0))))
		draw_arc(Vector2.ZERO, raio * 0.7, 0.2, 2.4, 16, Color(0.5, 0.9, 1, 0.8), 1.0)
	else:
		draw_circle(Vector2.ZERO, raio, Color(0.18, 0.04, 0.24, 0.95) if tipo == "tinta" else Color(0.1, 0.55, 1.0, 0.9))
		draw_circle(Vector2(-raio * 0.25, -raio * 0.25), raio * 0.4, Color(0.7, 0.95, 1.0))

func preparar_visual() -> void:
	if cena_visual == null:
		return
	var instancia: Node = cena_visual.instantiate()
	if not instancia is Node2D:
		instancia.free()
		push_warning("Ataque: use uma cena visual com raiz Node2D. Usando efeito padrão.")
		return
	visual_personalizado = instancia as Node2D
	add_child(visual_personalizado)
	# O controlador mantém movimento, colisão e dano. A cena fornece a arte.
	preparar_filho_visual(visual_personalizado)

func preparar_filho_visual(no: Node) -> void:
	if usar_colisao_da_cena and no is CollisionShape2D:
		var colisor := no as CollisionShape2D
		if colisor.shape != null and not colisor.disabled:
			colisoes_visuais.append(colisor)
			var tamanho: Vector2 = colisor.shape.get_rect().size * colisor.global_transform.get_scale().abs()
			raio = maxf(maxf(tamanho.x, tamanho.y) * 0.5, 1.0)
	if no is CollisionObject2D:
		no.set("collision_layer", 0)
		no.set("collision_mask", 0)
	if no is Area2D:
		no.set_deferred("monitoring", false)
		no.set_deferred("monitorable", false)
	if no is AnimatedSprite2D:
		var animado := no as AnimatedSprite2D
		if animado.sprite_frames != null and animado.sprite_frames.has_animation(animado.animation):
			animado.play()
	for filho in no.get_children():
		preparar_filho_visual(filho)

func verificar_escorregao() -> void:
	if not is_instance_valid(lula_origem) or not lula_origem.has_method("destino_escorregao"):
		return
	for jogador in U.jogadores(self):
		if not sobrepoe_pes(jogador):
			continue
		if jogador.get_meta(&"operando_guindaste", false) or jogador.get("tempo_recuo") > 0.0:
			continue
		var agora: int = Time.get_ticks_msec()
		if agora < int(jogador.get_meta(&"tinta_escorregao_ate", 0)):
			continue
		var destino: Vector2 = lula_origem.call("destino_escorregao", jogador)
		var diferenca: Vector2 = destino - jogador.global_position
		if diferenca.length() < 4:
			continue
		var velocidade: float = maxf(velocidade_escorregao, 1.0)
		AudioJogo.tocar(&"escorregar", som_escorregar, global_position)
		jogador.set("velocidade_recuo", diferenca.normalized() * velocidade)
		jogador.set("tempo_recuo", minf(diferenca.length() / velocidade, tempo_maximo_escorregao))
		jogador.set_meta(&"tinta_escorregao_ate", agora + int(intervalo_escorregao * 1000.0))

func sobrepoe_pes(jogador: CharacterBody2D) -> bool:
	# Usa as formas ativas do corpo, nunca o centro do sprite nem a cabeça.
	for filho in jogador.get_children():
		var pes := filho as CollisionShape2D
		if pes == null or pes.disabled or pes.shape == null:
			continue
		if not colisoes_visuais.is_empty():
			for colisor in colisoes_visuais:
				if is_instance_valid(colisor) and not colisor.disabled and colisor.shape != null:
					if pes.shape.collide(pes.global_transform, colisor.shape, colisor.global_transform):
						return true
		else:
			if forma_poca == null or not is_equal_approx(raio_forma_poca, raio):
				forma_poca = ConvexPolygonShape2D.new()
				var pontos := PackedVector2Array()
				# A poça desenhada tem altura 60% da largura.
				for i in range(32):
					var angulo: float = TAU * float(i) / 32.0
					pontos.append(Vector2(cos(angulo) * raio, sin(angulo) * raio * 0.6))
				forma_poca.points = pontos
				raio_forma_poca = raio
			if pes.shape.collide(pes.global_transform, forma_poca, global_transform):
				return true
	return false
