extends Area2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_porta: AudioStream

enum ModoAbertura {
	NORMAL,
	ALICATE,
	NOTEBOOK
}

enum ChaveNecessaria {
	NENHUMA,
	ENFERMARIA,
	DISPENSA,
	BANHEIROS,
	ACESSO_SALAS,
	ACESSO_SAIDA,
	SEGUNDO_ANDAR,
	TI,
	QUADRO_ELETRICO,
	CHEFE_LULA,
	PERSONALIZADA
}

enum MensagemBloqueio {
	PORTA_TRANCADA,
	PRECISA_CHAVE,
	PRECISA_ENERGIA,
	PRECISA_CHAVE_E_ENERGIA,
	PRECISA_ALICATE,
	PRECISA_NOTEBOOK,
	ACESSO_INDISPONIVEL,
	PERSONALIZADA
}

@export_group("Referências")
@export var player: CharacterBody2D
@export var caixa_dialogo: Node
@export var sprite_porta: AnimatedSprite2D
@export var minigame_notebook: Node

@export_group("Identificação")
@export var id_porta: StringName = &"porta_dispensa"
@export var nome_sala: String = "Dispensa"

@export_group("Abertura")
@export var modo_abertura: ModoAbertura = ModoAbertura.NORMAL
@export var liberar_manualmente: bool = false
@export var bloquear_manualmente: bool = false
@export var acao_interagir: StringName = &"interagir"
@export var identificador_jogador: StringName = &"jogador_1"

@export_group("Requisito - chave")
@export var chave_necessaria: ChaveNecessaria = ChaveNecessaria.NENHUMA
@export var identificador_chave_personalizada: StringName = &"chave_lula"
@export var revalidar_requisitos_ao_entrar: bool = false

@export_group("Requisito - energia")
@export var exigir_energia: bool = false
@export var quadro_necessario: Node
@export var identificador_quadro: StringName = &""

@export_group("Mensagens")
@export var tipo_mensagem_bloqueada: MensagemBloqueio = (
	MensagemBloqueio.PRECISA_CHAVE
)

@export_multiline var mensagem_personalizada: String = (
	"Esta passagem está bloqueada."
)

@export_multiline var mensagem_aberta: String = (
	"A passagem foi liberada. Interaja novamente para entrar."
)

@export_group("Animação")
@export var nome_animacao: StringName = &"default"

@export_range(0, 100, 1)
var frame_fechado: int = 0

@export_range(0, 100, 1)
var frame_aberto: int = 1

@export var animar_frames_intermediarios: bool = false

@export_range(0.02, 1.0, 0.01)
var segundos_por_frame: float = 0.12

@export_group("Próxima sala")
@export_file("*.tscn") var caminho_cena_destino: String
@export var nome_entrada_destino: StringName = &"EntradaPadrao"

@export_group("Depuração")
@export var mostrar_diagnostico: bool = true

var configurado: bool = false
var aberta: bool = false
var ocupado: bool = false
var trocando_cena: bool = false
var tempo_bloqueio: float = 0.0
var jogador_interagindo: CharacterBody2D


func _ready() -> void:
	# Facilita usar a cena pronta sem refazer referências em cada sala.
	var sala: Node = get_parent()
	while sala != null and not sala.has_node("Player"):
		sala = sala.get_parent()
	if sala != null:
		if not is_instance_valid(player):
			player = sala.get_node_or_null("Player") as CharacterBody2D
		if not is_instance_valid(caixa_dialogo):
			caixa_dialogo = sala.get_node_or_null("InterfaceDialogo/CaixaDialogo")
	if not validar_configuracao():
		return

	aberta = (
		liberar_manualmente
		or ProgressoJogo.get_meta(chave_abertura(), false) == true
	)

	# A área continua detectando o player depois da abertura.
	monitoring = true

	aplicar_visual()
	configurado = true

	diagnosticar(
		"Configurada. Aberta: %s | Destino: %s"
		% [aberta, caminho_cena_destino]
	)


func validar_configuracao() -> bool:
	if not is_instance_valid(player):
		push_error(
			"Porta: preencha Player em " + String(get_path())
		)
		return false

	if not is_instance_valid(caixa_dialogo):
		push_error("Porta: preencha Caixa Dialogo.")
		return false

	if (
		not caixa_dialogo.has_method("iniciar_dialogo")
		or not caixa_dialogo.has_signal("dialogo_finalizado")
	):
		push_error("Porta: confira o script da caixa de diálogo.")
		return false

	if id_porta == &"":
		push_error("Porta: preencha um Id Porta único.")
		return false

	if not InputMap.has_action(acao_interagir):
		push_error(
			"Porta: a ação '%s' não existe."
			% String(acao_interagir)
		)
		return false

	if is_instance_valid(sprite_porta):
		var quadros: SpriteFrames = sprite_porta.sprite_frames

		if quadros == null:
			push_error("Porta: o sprite está sem SpriteFrames.")
			return false

		if not quadros.has_animation(nome_animacao):
			push_error("Porta: confira Nome Animacao.")
			return false

		var total: int = quadros.get_frame_count(nome_animacao)

		if (
			frame_fechado < 0
			or frame_aberto < frame_fechado
			or frame_fechado >= total
			or frame_aberto >= total
		):
			push_error(
				"Porta: confira os frames. A animação possui %s frames."
				% total
			)
			return false

	return true


func chave_abertura() -> StringName:
	return StringName("porta_aberta_" + String(id_porta))


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("PORTA [", name, "]: ", texto)


func _physics_process(delta: float) -> void:
	tempo_bloqueio = maxf(tempo_bloqueio - delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not configurado or ocupado or trocando_cena or tempo_bloqueio > 0.0:
		return
	if not is_instance_valid(caixa_dialogo) or caixa_dialogo.get("ativo") == true:
		return
	var jogador: CharacterBody2D = Cooperativo.jogador_na_interacao(self, player, event, acao_interagir)
	if not is_instance_valid(jogador):
		return
	get_viewport().set_input_as_handled()
	jogador_interagindo = jogador
	ocupado = true
	await interagir()
	if not trocando_cena:
		ocupado = false
	tempo_bloqueio = 0.2


func interagir() -> void:
	if not SessaoJogo.pode_usar_porta():
		return
	if bloquear_manualmente:
		await mostrar_mensagem(obter_mensagem_bloqueada())
		return

	if aberta:
		if deve_revalidar() and not liberar_manualmente and not requisitos_atendidos():
			await mostrar_mensagem(obter_mensagem_bloqueada())
			return
		trocando_cena = true
		call_deferred("entrar")
		return

	if not liberar_manualmente:
		if not requisitos_atendidos():
			await mostrar_mensagem(obter_mensagem_bloqueada())
			return

		match modo_abertura:
			ModoAbertura.ALICATE:
				if not possui_ferramenta("alicate"):
					await mostrar_mensagem(
						"Preciso de um alicate para cortar esta grade."
					)
					return

			ModoAbertura.NOTEBOOK:
				if not possui_ferramenta("notebook"):
					await mostrar_mensagem(
						"Preciso de um notebook para acessar esta porta."
					)
					return

				if (
					not is_instance_valid(minigame_notebook)
					or not minigame_notebook.has_method(
						"iniciar_desafio"
					)
					or not minigame_notebook.has_signal(
						"desafio_finalizado"
					)
				):
					push_error(
						"Porta: preencha Minigame Notebook."
					)
					return

				await mostrar_mensagem(
					"Complete o código para liberar o acesso."
				)

				await get_tree().process_frame

				var iniciou: bool = bool(
					minigame_notebook.call(
						"iniciar_desafio",
						jogador_interagindo
					)
				)

				if not iniciou:
					return

				var sucesso: bool = await Signal(
					minigame_notebook,
					"desafio_finalizado"
				)

				if not sucesso:
					return

	await abrir_passagem()

	if not mensagem_aberta.is_empty():
		await mostrar_mensagem(mensagem_aberta)


func requisitos_atendidos() -> bool:
	if not possui_chave_exigida():
		diagnosticar("Falta a chave necessária.")
		return false

	if exigir_energia and not energia_ligada():
		diagnosticar("O quadro necessário está desligado.")
		return false

	return true


func possui_chave_exigida() -> bool:
	if chave_necessaria == ChaveNecessaria.NENHUMA:
		return true

	if chave_necessaria == ChaveNecessaria.ENFERMARIA:
		return ProgressoJogo.possui_chave_enfermaria

	return ProgressoJogo.get_meta(
		obter_identificador_chave(),
		false
	) == true


func obter_identificador_chave() -> StringName:
	match chave_necessaria:
		ChaveNecessaria.CHEFE_LULA:
			return &"chave_lula"
		ChaveNecessaria.PERSONALIZADA:
			return identificador_chave_personalizada
		ChaveNecessaria.ENFERMARIA:
			return &"possui_chave_enfermaria"

		ChaveNecessaria.DISPENSA:
			return &"possui_chave_dispensa"

		ChaveNecessaria.BANHEIROS:
			return &"possui_chave_banheiros"

		ChaveNecessaria.ACESSO_SALAS:
			return &"possui_chave_acesso_salas"

		ChaveNecessaria.ACESSO_SAIDA:
			return &"possui_chave_acesso_saida"

		ChaveNecessaria.SEGUNDO_ANDAR:
			return &"possui_chave_segundo_andar"

		ChaveNecessaria.TI:
			return &"possui_chave_ti"

		ChaveNecessaria.QUADRO_ELETRICO:
			return &"possui_chave_quadro_eletrico"

	return &""


func energia_ligada() -> bool:
	var identificador: String = String(identificador_quadro)
	if is_instance_valid(quadro_necessario):
		var quadro: Node = quadro_necessario
		if quadro.get("identificador_energia") == null and quadro.has_node("Interacao"):
			quadro = quadro.get_node("Interacao")
		# O quadro atual usa identificador_energia; os antigos podem usar identificador_quadro.
		var chave_exata: Variant = quadro.get("identificador_energia")
		if chave_exata != null and not String(chave_exata).is_empty():
			return ProgressoJogo.get_meta(StringName(chave_exata), false) == true
		var valor: Variant = quadro.get("identificador_quadro")
		if valor != null and not String(valor).is_empty():
			identificador = String(valor)
	if identificador.is_empty():
		push_warning("Porta: arraste o quadro necessário ou preencha Identificador Quadro.")
		return false
	var chave: StringName = StringName(identificador if identificador.begins_with("energia_") else "energia_" + identificador)
	return ProgressoJogo.get_meta(chave, false) == true

func deve_revalidar() -> bool:
	return revalidar_requisitos_ao_entrar or chave_necessaria in [ChaveNecessaria.CHEFE_LULA, ChaveNecessaria.PERSONALIZADA]


func possui_ferramenta(tipo: String) -> bool:
	return InventarioJogo.possui_ferramenta(
		Cooperativo.id_jogador(jogador_interagindo) if is_instance_valid(jogador_interagindo) else identificador_jogador,
		tipo
	)


func obter_mensagem_bloqueada() -> String:
	match tipo_mensagem_bloqueada:
		MensagemBloqueio.PORTA_TRANCADA:
			return "Esta porta está trancada."

		MensagemBloqueio.PRECISA_CHAVE:
			return "Esta porta está trancada. Preciso da chave correspondente."

		MensagemBloqueio.PRECISA_ENERGIA:
			return "É necessário ligar o quadro de força para liberar esta passagem."

		MensagemBloqueio.PRECISA_CHAVE_E_ENERGIA:
			return "Para liberar esta passagem, preciso da chave e do quadro de força ligado."

		MensagemBloqueio.PRECISA_ALICATE:
			return "Esta grade bloqueia a passagem. Preciso de um alicate."

		MensagemBloqueio.PRECISA_NOTEBOOK:
			return "A fechadura é eletrônica. Preciso de um notebook."

		MensagemBloqueio.ACESSO_INDISPONIVEL:
			return "Esta área está inacessível no momento."

		MensagemBloqueio.PERSONALIZADA:
			return mensagem_personalizada

	return "Esta passagem está bloqueada."


func abrir_passagem() -> void:
	AudioJogo.tocar(&"porta", som_porta)
	var dono: CharacterBody2D = jogador_interagindo if is_instance_valid(jogador_interagindo) else player
	var processava: bool = dono.is_physics_processing()

	dono.velocity = Vector2.ZERO
	dono.set_physics_process(false)

	if dono.has_method("animacao_parado"):
		dono.call("animacao_parado")

	if is_instance_valid(sprite_porta):
		sprite_porta.stop()
		sprite_porta.animation = nome_animacao

		if animar_frames_intermediarios:
			for indice in range(frame_fechado, frame_aberto + 1):
				sprite_porta.frame = indice

				await get_tree().create_timer(
					maxf(segundos_por_frame, 0.02)
				).timeout

	aberta = true

	ProgressoJogo.set_meta(chave_abertura(), true)
	aplicar_visual()

	if is_instance_valid(dono):
		dono.set_physics_process(processava)

	diagnosticar(
		"Passagem aberta. Interaja novamente para entrar."
	)


func aplicar_visual() -> void:
	if not is_instance_valid(sprite_porta):
		return

	sprite_porta.stop()
	sprite_porta.animation = nome_animacao

	sprite_porta.frame = (
		frame_aberto if aberta else frame_fechado
	)

	# Não desativa nenhum colisor da Area2D.
	# A parede do mapa continua responsável pela colisão física.


func mostrar_mensagem(texto: String) -> void:
	var falas: Array[Dictionary] = [
		{
			"nome": nome_sala,
			"texto": texto,
			"tipo": 2
		}
	]

	caixa_dialogo.call("iniciar_dialogo", falas)
	await Signal(caixa_dialogo, "dialogo_finalizado")


func entrar() -> void:
	if not SessaoJogo.pode_usar_porta():
		return
	AudioJogo.tocar(&"porta", som_porta)
	if bloquear_manualmente or (deve_revalidar() and not liberar_manualmente and not requisitos_atendidos()):
		cancelar_troca()
		return
	diagnosticar(
		"Tentando trocar de sala. Destino: %s | Entrada: %s"
		% [caminho_cena_destino, String(nome_entrada_destino)]
	)

	if caminho_cena_destino.is_empty():
		push_warning(
			"Porta: preencha Caminho Cena Destino em "
			+ String(get_path())
		)
		cancelar_troca()
		return

	if not ResourceLoader.exists(caminho_cena_destino):
		push_error(
			"Porta: cena não encontrada: "
			+ caminho_cena_destino
		)
		cancelar_troca()
		return

	if nome_entrada_destino == &"":
		push_error("Porta: preencha Nome Entrada Destino.")
		cancelar_troca()
		return

	if not is_instance_valid(player):
		cancelar_troca()
		return

	ProgressoJogo.salvar_todos()

	ProgressoJogo.set_meta(
		&"chegada_pendente",
		{
			"cena": caminho_cena_destino,
			"entrada": String(nome_entrada_destino)
		}
	)

	SessaoJogo.registrar_saida()
	var erro: Error = get_tree().change_scene_to_file(
		caminho_cena_destino
	)

	if erro != OK:
		ProgressoJogo.remove_meta(&"chegada_pendente")
		cancelar_troca()

		push_error(
			"Porta: falha na troca de sala. Código: %s."
			% erro
		)
	else:
		diagnosticar("Troca de sala solicitada com sucesso.")


func cancelar_troca() -> void:
	trocando_cena = false
	ocupado = false
	tempo_bloqueio = 0.2
