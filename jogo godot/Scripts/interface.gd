extends CanvasLayer

@export_group("Referências")
@export var player: CharacterBody2D
@export var coracao_modelo: AnimatedSprite2D

@export_group("Animações dos corações")
@export var animacao_cheio: StringName = &"Normal"
@export var animacao_vazio: StringName = &"semvida"

@export_group("Posição na tela")
@export var posicao_inicial: Vector2 = Vector2(24, 32)
@export var espacamento: float = 40.0
@export var escala_coracao: float = 1.0
@export var distancia_stamina: float = 40.0
@export var distancia_bateria: float = 76.0

var tela_hud: Control
var player2: CharacterBody2D

var coracoes: Array[AnimatedSprite2D] = []
var coracoes_p2: Array[AnimatedSprite2D] = []

var stamina_p1: AnimatedSprite2D
var stamina_p2: AnimatedSprite2D
var bateria_p1: AnimatedSprite2D
var bateria_p2: AnimatedSprite2D

var modelo_stamina: AnimatedSprite2D
var modelo_bateria: AnimatedSprite2D
var frames_coracao: SpriteFrames

var rotulo_p1: Label
var rotulo_p2: Label

var pronta: bool = false


func _ready() -> void:
	layer = 30
	follow_viewport_enabled = false
	transform = Transform2D.IDENTITY
	configurar_interface.call_deferred()


func configurar_interface() -> void:
	if not is_instance_valid(player):
		player = get_parent().get_node_or_null(
			"Player"
		) as CharacterBody2D

	if not is_instance_valid(coracao_modelo):
		coracao_modelo = get_node_or_null(
			"Hub/Margem/Barras/Vida/CoracaoModelo/AnimatedSprite2D"
		) as AnimatedSprite2D

	if not is_instance_valid(player):
		push_error("Interface: preencha a referência Player.")
		return

	if not is_instance_valid(coracao_modelo):
		push_error("Interface: preencha Coracao Modelo.")
		return

	if coracao_modelo.sprite_frames == null:
		push_error("Interface: o coração está sem SpriteFrames.")
		return

	if (
		not coracao_modelo.sprite_frames.has_animation(animacao_cheio)
		or not coracao_modelo.sprite_frames.has_animation(animacao_vazio)
	):
		push_error("Interface: confira as animações dos corações.")
		return

	modelo_stamina = get_node_or_null(
		"Hub/Margem/Barras/IndicadorStamina/AnimatedSprite2D"
	) as AnimatedSprite2D

	modelo_bateria = get_node_or_null(
		"Hub/Margem/Barras/IndicadorBateria/AnimatedSprite2D"
	) as AnimatedSprite2D

	# Caso o indicador tenha outro caminho, procura pelo método.
	if not is_instance_valid(modelo_stamina):
		modelo_stamina = encontrar_indicador(
			self,
			&"definir_stamina"
		)

	if not is_instance_valid(modelo_bateria):
		modelo_bateria = encontrar_indicador(
			self,
			&"definir_bateria"
		)

	frames_coracao = preparar_frames_coracao()

	tela_hud = Control.new()
	tela_hud.name = "HUDTela"
	tela_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tela_hud)
	tela_hud.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	coracao_modelo.hide()

	criar_coracoes(
		coracoes,
		int(player.get("vida_maxima"))
	)

	stamina_p1 = criar_indicador(modelo_stamina, "StaminaP1")
	bateria_p1 = criar_indicador(modelo_bateria, "BateriaP1")

	rotulo_p1 = criar_rotulo("PLAYER 1")
	rotulo_p2 = criar_rotulo("PLAYER 2")

	pronta = true
	atualizar_hud()


func encontrar_indicador(
	raiz: Node,
	metodo: StringName
) -> AnimatedSprite2D:
	for filho in raiz.get_children():
		if filho is AnimatedSprite2D and filho.has_method(metodo):
			return filho as AnimatedSprite2D

		var encontrado: AnimatedSprite2D = encontrar_indicador(
			filho,
			metodo
		)

		if is_instance_valid(encontrado):
			return encontrado

	return null


func preparar_frames_coracao() -> SpriteFrames:
	var origem: SpriteFrames = coracao_modelo.sprite_frames
	var resultado := origem.duplicate(true) as SpriteFrames
	var recorte := Rect2i()
	var encontrou: bool = false

	for nome in origem.get_animation_names():
		for indice in range(origem.get_frame_count(nome)):
			var textura: Texture2D = origem.get_frame_texture(
				nome,
				indice
			)

			if textura == null:
				continue

			var imagem: Image = textura.get_image()

			if imagem == null:
				continue

			var area: Rect2i = imagem.get_used_rect()

			if not area.has_area():
				continue

			if encontrou:
				recorte = recorte.merge(area)
			else:
				recorte = area
				encontrou = true

	if not encontrou:
		return resultado

	for nome in origem.get_animation_names():
		for indice in range(origem.get_frame_count(nome)):
			var textura: Texture2D = origem.get_frame_texture(
				nome,
				indice
			)

			if textura == null:
				continue

			var limites := Rect2i(
				Vector2i.ZERO,
				Vector2i(textura.get_size())
			)

			var area: Rect2i = recorte.intersection(limites)

			if not area.has_area():
				continue

			var atlas := AtlasTexture.new()
			atlas.atlas = textura
			atlas.region = Rect2(
				Vector2(area.position),
				Vector2(area.size)
			)

			resultado.set_frame(
				nome,
				indice,
				atlas,
				origem.get_frame_duration(nome, indice)
			)

	return resultado


func criar_coracoes(
	lista: Array[AnimatedSprite2D],
	total: int
) -> void:
	for indice in range(maxi(total, 0)):
		var coracao := AnimatedSprite2D.new()
		coracao.sprite_frames = frames_coracao
		coracao.centered = false
		coracao.scale = Vector2.ONE * maxf(escala_coracao, 0.1)
		coracao.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tela_hud.add_child(coracao)
		lista.append(coracao)


func criar_indicador(
	modelo: AnimatedSprite2D,
	nome: String
) -> AnimatedSprite2D:
	if not is_instance_valid(modelo):
		push_error("Interface: não encontrou o modelo " + nome)
		return null

	var indicador := modelo.duplicate() as AnimatedSprite2D

	indicador.name = nome
	indicador.top_level = false
	indicador.transform = Transform2D.IDENTITY
	indicador.centered = false
	indicador.offset = Vector2.ZERO
	indicador.modulate = Color.WHITE
	indicador.self_modulate = Color.WHITE
	indicador.material = null
	indicador.visibility_layer = 1

	for grupo in indicador.get_groups():
		indicador.remove_from_group(grupo)

	tela_hud.add_child(indicador)
	indicador.show()
	modelo.hide()

	return indicador


func criar_rotulo(texto: String) -> Label:
	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rotulo.add_theme_font_size_override("font_size", 14)
	rotulo.add_theme_color_override(
		"font_shadow_color",
		Color.BLACK
	)
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	tela_hud.add_child(rotulo)

	return rotulo


func _process(_delta: float) -> void:
	if pronta:
		atualizar_hud()


func atualizar_hud() -> void:
	follow_viewport_enabled = false
	transform = Transform2D.IDENTITY
	show()
	tela_hud.show()

	var candidato: CharacterBody2D = null

	if Cooperativo.ativo and is_instance_valid(Cooperativo.segundo):
		candidato = Cooperativo.segundo

	if candidato != player2:
		remover_hud_p2()
		player2 = candidato

		if is_instance_valid(player2):
			criar_coracoes(
				coracoes_p2,
				int(player2.get("vida_maxima"))
			)

			stamina_p2 = criar_indicador(
				modelo_stamina,
				"StaminaP2"
			)

			bateria_p2 = criar_indicador(
				modelo_bateria,
				"BateriaP2"
			)

	atualizar_jogador(
		player,
		coracoes,
		stamina_p1,
		bateria_p1
	)

	atualizar_jogador(
		player2,
		coracoes_p2,
		stamina_p2,
		bateria_p2
	)

	rotulo_p1.visible = Cooperativo.ativo
	rotulo_p2.visible = (
		Cooperativo.ativo
		and is_instance_valid(player2)
	)

	posicionar_hud()


func atualizar_jogador(
	jogador: CharacterBody2D,
	lista: Array[AnimatedSprite2D],
	stamina: AnimatedSprite2D,
	bateria: AnimatedSprite2D
) -> void:
	if not is_instance_valid(jogador):
		return

	var vida: int = int(jogador.get("vida_atual"))

	for indice in range(lista.size()):
		var animacao: StringName = (
			animacao_cheio if indice < vida else animacao_vazio
		)

		if lista[indice].animation != animacao:
			lista[indice].play(animacao)

		lista[indice].show()

	if is_instance_valid(stamina):
		stamina.show()

		if stamina.has_method("definir_stamina"):
			stamina.call(
				"definir_stamina",
				float(jogador.get("stamina_atual")),
				float(jogador.get("stamina_maxima"))
			)

	if not is_instance_valid(bateria):
		return

	# O indicador da pilha permanece sempre na tela.
	bateria.show()

	var lanterna: Node = jogador.get_node_or_null("Lanterna")
	var atual: float = 0.0
	var maxima: float = 100.0

	if is_instance_valid(lanterna):
		var possui_lanterna: bool = true

		if lanterna.has_method("tem_lanterna"):
			possui_lanterna = (
				lanterna.call("tem_lanterna") == true
			)

		if lanterna.get("bateria_maxima") != null:
			maxima = maxf(
				float(lanterna.get("bateria_maxima")),
				1.0
			)

		if (
			possui_lanterna
			and lanterna.get("bateria_atual") != null
		):
			atual = float(lanterna.get("bateria_atual"))

	if bateria.has_method("definir_bateria"):
		bateria.call("definir_bateria", atual, maxima)


func tamanho_sprite(sprite: AnimatedSprite2D) -> Vector2:
	if not is_instance_valid(sprite):
		return Vector2.ZERO

	if sprite.sprite_frames == null:
		return Vector2.ZERO

	var textura: Texture2D = (
		sprite.sprite_frames.get_frame_texture(
			sprite.animation,
			sprite.frame
		)
	)

	if textura == null:
		return Vector2.ZERO

	return textura.get_size() * sprite.scale.abs()


func posicionar_hud() -> void:
	var tamanho: Vector2 = get_viewport().get_visible_rect().size
	var margem: float = maxf(posicao_inicial.x, 16.0)
	var topo: float = maxf(posicao_inicial.y, 32.0)
	var direita: float = tamanho.x - margem
	var passo: float = maxf(espacamento, 1.0)

	for indice in range(coracoes.size()):
		var coracao: AnimatedSprite2D = coracoes[indice]
		var largura: float = tamanho_sprite(coracao).x

		coracao.position = Vector2(
			margem + indice * maxf(passo, largura + 6.0),
			topo
		)

	for indice in range(coracoes_p2.size()):
		var coracao: AnimatedSprite2D = coracoes_p2[indice]
		var largura: float = tamanho_sprite(coracao).x

		coracao.position = Vector2(
			direita
			- largura
			- indice * maxf(passo, largura + 6.0),
			topo
		)

	if is_instance_valid(stamina_p1):
		stamina_p1.position = Vector2(
			margem,
			topo + distancia_stamina
		)

	if is_instance_valid(bateria_p1):
		bateria_p1.position = Vector2(
			margem,
			topo + distancia_bateria
		)

	if is_instance_valid(stamina_p2):
		stamina_p2.position = Vector2(
			direita - tamanho_sprite(stamina_p2).x,
			topo + distancia_stamina
		)

	if is_instance_valid(bateria_p2):
		bateria_p2.position = Vector2(
			direita - tamanho_sprite(bateria_p2).x,
			topo + distancia_bateria
		)

	rotulo_p1.position = Vector2(margem, topo - 25.0)

	rotulo_p2.position = Vector2(
		direita - rotulo_p2.get_minimum_size().x,
		topo - 25.0
	)


func remover_hud_p2() -> void:
	for coracao in coracoes_p2:
		if is_instance_valid(coracao):
			coracao.queue_free()

	coracoes_p2.clear()

	if is_instance_valid(stamina_p2):
		stamina_p2.queue_free()

	if is_instance_valid(bateria_p2):
		bateria_p2.queue_free()

	stamina_p2 = null
	bateria_p2 = null
