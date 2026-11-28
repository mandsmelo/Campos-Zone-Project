extends Node2D

signal jogo_iniciado
signal cooperativo_solicitado
signal continuar_solicitado
signal opcoes_solicitadas

@export_group("Áudio — vazio usa o som padrão")
@export var som_menu_mover: AudioStream
@export var som_iniciar: AudioStream
@export var som_continuar: AudioStream
@export var som_menu_confirmar: AudioStream

@export_group("Referências do menu")
@export var player: CharacterBody2D
@export var interface_menu: CanvasLayer
@export var sprite_menu: AnimatedSprite2D
@export var interface_jogo: CanvasLayer

@export_group("Referências das opções")
@export var interface_opcoes: CanvasLayer
@export var sprite_opcoes: AnimatedSprite2D
@export var indicador_estado_opcoes: Label

@export_group("Menu")
@export var nome_animacao_menu: StringName = &"default"
@export_range(0, 4, 1) var selecao_inicial: int = 0

@export_group("Opções")
@export var nome_animacao_opcoes: StringName = &"default"

@export_group("Movimento de apresentação")
@export var movimentar_personagem: bool = true
@export var raio_movimento: float = 120.0
@export var duracao_minima_acao: float = 0.8
@export var duracao_maxima_acao: float = 2.2

enum Acao {
	PARADO,
	ANDANDO,
	CORRENDO,
	RASTEJANDO,
	GIRANDO,
	PULANDO
}

# Índice da seleção -> frame da sua arte.
#
# 0 = nenhuma seleção
# 1 = silenciar música         -> frame 6
# 2 = silenciar efeitos        -> frame 5
# 3 = chefes solo              -> frame 4
# 4 = chefes cooperativo       -> frame 3
# 5 = continuar campanha       -> frame 2
# 6 = continuar chefes         -> frame 1
# 7 = voltar                  -> frame 7
const FRAMES_OPCOES: Array[int] = [
	0,
	6,
	5,
	4,
	3,
	2,
	1,
	7
]

var menu_aberto: bool = true
var configurado: bool = false
var selecao: int = 0

var opcoes_visiveis: bool = false
var opcoes_configuradas: bool = false
var selecao_opcoes: int = 0
var bloqueio_navegacao: float = 0.0

var acao_atual: Acao = Acao.PARADO
var direcao_atual: Vector2 = Vector2.DOWN
var origem_movimento: Vector2

var tempo_acao: float = 0.0
var tempo_giro: float = 0.0

var direcoes: Array[Vector2] = [
	Vector2.RIGHT,
	Vector2.DOWN,
	Vector2.LEFT,
	Vector2.UP
]


func _ready() -> void:
	if is_instance_valid(interface_opcoes):
		interface_opcoes.hide()

	if not is_instance_valid(player):
		push_error("Menu: preencha Player.")
		return

	if not is_instance_valid(interface_menu):
		push_error("Menu: preencha Interface Menu.")
		return

	# Não abre o menu ao restaurar uma partida.
	if (
		SessaoJogo.carregando
		or ProgressoJogo.restaurando_checkpoint
	):
		menu_aberto = false
		interface_menu.hide()
		player.set_physics_process(true)

		if is_instance_valid(interface_jogo):
			interface_jogo.show()

		configurado = true
		return

	if not is_instance_valid(sprite_menu):
		push_error("Menu: preencha Sprite Menu.")
		return

	if sprite_menu.sprite_frames == null:
		push_error("Menu: o sprite está sem SpriteFrames.")
		return

	if not sprite_menu.sprite_frames.has_animation(
		nome_animacao_menu
	):
		push_error("Menu: confira a animação do menu.")
		return

	if sprite_menu.sprite_frames.get_frame_count(
		nome_animacao_menu
	) < 5:
		push_error("Menu: precisa dos frames 0 até 4.")
		return

	var metodos: Array[StringName] = [
		&"animacao_parado",
		&"animacao_andando",
		&"animacao_rastejando",
		&"atualizar_colisor",
		&"pular"
	]

	for metodo in metodos:
		if not player.has_method(metodo):
			push_error(
				"Menu: falta no player a função " + str(metodo)
			)
			return

	origem_movimento = player.global_position

	# O script do menu conduz o personagem na apresentação.
	player.set_physics_process(false)
	player.velocity = Vector2.ZERO

	interface_menu.layer = 10
	interface_menu.follow_viewport_enabled = false
	interface_menu.show()

	sprite_menu.show()
	sprite_menu.stop()
	sprite_menu.animation = nome_animacao_menu

	if is_instance_valid(interface_jogo):
		interface_jogo.hide()

	selecao = selecao_inicial
	atualizar_selecao()

	preparar_interface_opcoes()

	configurado = true
	player.call("animacao_parado")


func preparar_interface_opcoes() -> void:
	opcoes_configuradas = false

	if not is_instance_valid(interface_opcoes):
		return

	interface_opcoes.layer = 20
	interface_opcoes.follow_viewport_enabled = false
	interface_opcoes.hide()

	if not is_instance_valid(sprite_opcoes):
		return

	if sprite_opcoes == sprite_menu:
		push_error(
			"Opções: Sprite Opcoes deve apontar para o sprite "
			+ "da janela de opções, não para MenuAnimado."
		)
		return

	if sprite_opcoes.sprite_frames == null:
		return

	if not sprite_opcoes.sprite_frames.has_animation(
		nome_animacao_opcoes
	):
		return

	if sprite_opcoes.sprite_frames.get_frame_count(
		nome_animacao_opcoes
	) < 8:
		return

	sprite_opcoes.stop()
	sprite_opcoes.animation = nome_animacao_opcoes
	sprite_opcoes.frame = 0

	opcoes_configuradas = true


func _physics_process(delta: float) -> void:
	if not configurado or not menu_aberto:
		return

	if not is_instance_valid(player):
		return

	bloqueio_navegacao = maxf(
		bloqueio_navegacao - delta,
		0.0
	)

	# Continua andando mesmo enquanto as opções estão abertas.
	if movimentar_personagem:
		atualizar_apresentacao(delta)

	# Compatibilidade com algum painel antigo ainda aberto.
	if SessaoJogo.opcoes_abertas:
		return

	if bloqueio_navegacao > 0.0:
		return

	if opcoes_visiveis:
		processar_comandos_opcoes()
		return

	if Input.is_action_just_pressed("ui_down"):
		mudar_selecao(1)

	elif Input.is_action_just_pressed("ui_up"):
		mudar_selecao(-1)

	if Input.is_action_just_pressed("ui_accept"):
		confirmar_selecao()


func mudar_selecao(sentido: int) -> void:
	AudioJogo.tocar(&"menu_mover", som_menu_mover)

	if selecao == 0:
		selecao = 1 if sentido > 0 else 4
	else:
		selecao = wrapi(
			selecao - 1 + sentido,
			0,
			4
		) + 1

	atualizar_selecao()


func atualizar_selecao() -> void:
	sprite_menu.frame = selecao


func confirmar_selecao() -> void:
	match selecao:
		0:
			selecao = 1
			atualizar_selecao()

		1:
			Cooperativo.definir_modo(false)
			iniciar_jogo()

		2:
			cooperativo_solicitado.emit()

			if Cooperativo.definir_modo(true):
				iniciar_jogo()

		3:
			continuar_solicitado.emit()

			if SessaoJogo.continuar_partida(
				null,
				som_continuar
			):
				preparar_troca_de_cena()

		4:
			abrir_opcoes()


func abrir_opcoes() -> void:
	if opcoes_visiveis:
		return

	if not opcoes_configuradas:
		push_error(
			"Opções: preencha Interface Opcoes e Sprite Opcoes. "
			+ "A animação precisa dos frames 0 até 7."
		)
		return

	AudioJogo.tocar(
		&"menu_confirmar",
		som_menu_confirmar
	)

	opcoes_visiveis = true
	selecao_opcoes = 0

	# Oculta o menu principal até sair das opções.
	interface_menu.hide()

	# Mostra a janela feita em pixel art.
	interface_opcoes.show()
	sprite_opcoes.show()

	atualizar_selecao_opcoes()
	bloqueio_navegacao = 0.15

	opcoes_solicitadas.emit()


func fechar_opcoes(tocar_som: bool = true) -> void:
	opcoes_visiveis = false
	selecao_opcoes = 0

	if is_instance_valid(interface_opcoes):
		interface_opcoes.hide()

	# Só mostra o menu se ainda estamos na apresentação.
	if menu_aberto and is_instance_valid(interface_menu):
		interface_menu.show()

	if tocar_som:
		AudioJogo.tocar(
			&"menu_confirmar",
			som_menu_confirmar
		)

	bloqueio_navegacao = 0.15


func processar_comandos_opcoes() -> void:
	var voltar: bool = Input.is_action_just_pressed("ui_cancel")

	if InputMap.has_action("voltar_menu"):
		voltar = voltar or Input.is_action_just_pressed(
			"voltar_menu"
		)

	if voltar:
		fechar_opcoes()
		return

	if Input.is_action_just_pressed("ui_down"):
		mudar_selecao_opcoes(1)

	elif Input.is_action_just_pressed("ui_up"):
		mudar_selecao_opcoes(-1)

	if Input.is_action_just_pressed("ui_accept"):
		confirmar_opcao()


func mudar_selecao_opcoes(sentido: int) -> void:
	AudioJogo.tocar(
		&"menu_mover",
		som_menu_mover
	)

	if selecao_opcoes == 0:
		selecao_opcoes = 1 if sentido > 0 else 7
	else:
		selecao_opcoes = wrapi(
			selecao_opcoes - 1 + sentido,
			0,
			7
		) + 1

	atualizar_selecao_opcoes()


func atualizar_selecao_opcoes() -> void:
	sprite_opcoes.stop()
	sprite_opcoes.animation = nome_animacao_opcoes
	sprite_opcoes.frame = FRAMES_OPCOES[selecao_opcoes]

	atualizar_estado_audio()


func atualizar_estado_audio() -> void:
	if not is_instance_valid(indicador_estado_opcoes):
		return

	var musica: String = (
		"silenciada"
		if AudioJogo.esta_mutado("Musica")
		else "ligada"
	)

	var efeitos: String = (
		"silenciados"
		if AudioJogo.esta_mutado("Efeitos")
		else "ligados"
	)

	indicador_estado_opcoes.text = (
		"Música: %s | Efeitos: %s"
		% [musica, efeitos]
	)


func confirmar_opcao() -> void:
	match selecao_opcoes:
		0:
			# Confirmar sem seleção apenas destaca a primeira.
			selecao_opcoes = 1
			atualizar_selecao_opcoes()

		1:
			AudioJogo.mutar(
				"Musica",
				not AudioJogo.esta_mutado("Musica")
			)

			AudioJogo.tocar(
				&"menu_confirmar",
				som_menu_confirmar
			)

			atualizar_estado_audio()

		2:
			AudioJogo.mutar(
				"Efeitos",
				not AudioJogo.esta_mutado("Efeitos")
			)

			AudioJogo.tocar(
				&"menu_confirmar",
				som_menu_confirmar
			)

			atualizar_estado_audio()

		3:
			iniciar_modo_chefes(false)

		4:
			iniciar_modo_chefes(true)

		5:
			continuar_modo(false)

		6:
			continuar_modo(true)

		7:
			fechar_opcoes()


func iniciar_modo_chefes(cooperativo: bool) -> void:
	if cooperativo:
		if not Cooperativo.definir_modo(true):
			return

	preparar_troca_de_cena()
	SessaoJogo.iniciar_chefes(cooperativo)


func continuar_modo(chefes: bool) -> void:
	if SessaoJogo.continuar_partida(
		chefes,
		som_continuar
	):
		preparar_troca_de_cena()


func preparar_troca_de_cena() -> void:
	# Impede que fechar_opcoes reexiba o menu.
	menu_aberto = false
	fechar_opcoes(false)
	interface_menu.hide()


func iniciar_jogo() -> void:
	if not menu_aberto:
		return

	if not is_instance_valid(player):
		push_error("Menu: o Player não está configurado.")
		return

	ProgressoJogo.iniciar_nova_partida()
	SessaoJogo.iniciar_campanha(som_iniciar)
	ProgressoJogo.acompanhar_player(player)
	player.set("inicializado", true)

	menu_aberto = false
	fechar_opcoes(false)

	tempo_acao = 0.0
	acao_atual = Acao.PARADO

	interface_menu.hide()

	player.velocity = Vector2.ZERO
	player.set("estado_movimento", &"parado")
	player.call("atualizar_colisor", false)
	player.call("animacao_parado")
	player.set_physics_process(true)

	if is_instance_valid(interface_jogo):
		interface_jogo.show()

	jogo_iniciado.emit()


func atualizar_apresentacao(delta: float) -> void:
	tempo_acao -= delta

	if tempo_acao <= 0.0:
		escolher_acao()

	player.velocity = Vector2.ZERO

	match acao_atual:
		Acao.PARADO:
			player.set("estado_movimento", &"parado")
			player.call("animacao_parado")

		Acao.GIRANDO:
			player.set("estado_movimento", &"parado")
			tempo_giro -= delta

			if tempo_giro <= 0.0:
				tempo_giro = 0.35

				direcao_atual = direcao_atual.rotated(
					PI / 2.0
				)

				player.set("ultima_direcao", direcao_atual)
				player.call("animacao_parado")

		Acao.PULANDO:
			player.set("estado_movimento", &"parado")
			player.call("animacao_parado")

		_:
			mover_personagem(delta)


func escolher_acao() -> void:
	var minima: float = maxf(duracao_minima_acao, 0.2)
	var maxima: float = maxf(duracao_maxima_acao, minima)

	tempo_acao = randf_range(minima, maxima)
	tempo_giro = 0.0

	direcao_atual = direcoes[
		randi_range(0, direcoes.size() - 1)
	]

	player.call("atualizar_colisor", false)

	var sorteio: int = randi_range(0, 9)

	match sorteio:
		0, 1:
			acao_atual = Acao.PARADO

		2, 3, 4, 5:
			acao_atual = Acao.ANDANDO

		6:
			acao_atual = Acao.CORRENDO

		7:
			acao_atual = Acao.RASTEJANDO

		8:
			acao_atual = Acao.GIRANDO

		9:
			acao_atual = Acao.PULANDO
			player.call("pular")

			tempo_acao = maxf(
				tempo_acao,
				float(player.get("duracao_pulo")) + 0.1
			)

	if player.global_position.distance_to(
		origem_movimento
	) > maxf(raio_movimento, 1.0):
		acao_atual = Acao.ANDANDO

		direcao_atual = player.global_position.direction_to(
			origem_movimento
		)


func mover_personagem(delta: float) -> void:
	var velocidade_acao: float = float(
		player.get("velocidade")
	)

	var rastejando: bool = acao_atual == Acao.RASTEJANDO

	if bool(player.get("pulando")):
		rastejando = false

	player.set("ultima_direcao", direcao_atual)

	if rastejando:
		velocidade_acao = float(
			player.get("velocidade_rastejando")
		)

		player.set("estado_movimento", &"rastejando")
		player.call("animacao_rastejando", direcao_atual)

	elif acao_atual == Acao.CORRENDO:
		velocidade_acao = float(
			player.get("velocidade_correndo")
		)

		player.set("estado_movimento", &"correndo")
		player.call("animacao_andando", direcao_atual, true)

	else:
		player.set("estado_movimento", &"andando")
		player.call("animacao_andando", direcao_atual, false)

	var rastejando_lateral: bool = (
		rastejando
		and absf(direcao_atual.x) > absf(direcao_atual.y)
	)

	player.call("atualizar_colisor", rastejando_lateral)
	player.velocity = direcao_atual * velocidade_acao

	var posicao_anterior: Vector2 = player.global_position
	player.move_and_slide()

	var distancia_andada: float = (
		player.global_position.distance_to(posicao_anterior)
	)

	if distancia_andada < velocidade_acao * delta * 0.1:
		acao_atual = Acao.PARADO
		tempo_acao = 0.5

		player.velocity = Vector2.ZERO
		player.set("estado_movimento", &"parado")
		player.call("animacao_parado")
