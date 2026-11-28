extends Node

@export_group("Áudio — vazio usa o som padrão")
@export var som_radio: AudioStream

const NarrativaDemo = preload("res://Scripts/narrativa_demo.gd")

enum ContextoSala {
	CORREDOR,
	ENFERMAGEM_2,
	OUTRA_SALA
}

@export_group("Referências")
@export var player: CharacterBody2D
@export var caixa_dialogo: Node

@export_group("Jogador")
@export var nome_personagem: String = "Cromos"
@export var identificador_jogador: StringName = &"jogador_1"

@export_group("Rádio")
@export var acao_radio: StringName = &"radio"
@export var radio_disponivel: bool = true
@export var assunto_batalha_ti: bool = false

@export_group("Sala atual")
@export var contexto_sala: ContextoSala = ContextoSala.CORREDOR
@export var identificador_quadro: StringName = &"enfermagem_2"

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

var configurado: bool = false
var conversando: bool = false
var tempo_bloqueio: float = 0.0


func _ready() -> void:
	if not is_instance_valid(player):
		player = get_parent().get_node_or_null(
			"Player"
		) as CharacterBody2D

	if not is_instance_valid(player):
		push_error(
			"Rádio: preencha Player no Inspector desta sala."
		)
		return

	if not is_instance_valid(caixa_dialogo):
		push_error(
			"Rádio: preencha Caixa Dialogo no Inspector desta sala."
		)
		return

	if (
		not caixa_dialogo.has_method("iniciar_dialogo")
		or not caixa_dialogo.has_signal("dialogo_finalizado")
	):
		push_error("Rádio: confira o script da caixa de diálogo.")
		return

	if not InputMap.has_action(acao_radio):
		push_error(
			"Rádio: confira a ação " + String(acao_radio)
		)
		return

	configurado = true
	_sincronizar_descobertas.call_deferred()


func _physics_process(delta: float) -> void:
	if not configurado or not radio_disponivel or conversando:
		return

	if (
		not is_instance_valid(player)
		or not is_instance_valid(caixa_dialogo)
	):
		return

	if not ProgressoJogo.stella_apresentada and not assunto_batalha_ti:
		return

	if (
		caixa_dialogo.get("ativo") == true
		or not player.is_physics_processing()
		or player.get("morto") == true
	):
		tempo_bloqueio = 0.2
		return

	tempo_bloqueio = maxf(tempo_bloqueio - delta, 0.0)

	if tempo_bloqueio > 0.0:
		return

	if not Input.is_action_just_pressed(acao_radio):
		return

	conversando = true
	await atender_radio()
	conversando = false

	tempo_bloqueio = 0.2


func _sincronizar_descobertas() -> void:
	# Confere também a arma realmente equipada.
	var arma: Dictionary = InventarioJogo.obter_arma(
		identificador_jogador
	)

	if not arma.is_empty():
		NarrativaDemo.registrar("arma_coletada")

	# Recupera fusível, UV e energia registrados no progresso.
	NarrativaDemo.sincronizar()

	# Registra a descoberta da sala atual.
	var cena: Node = get_tree().current_scene

	if is_instance_valid(cena):
		NarrativaDemo.registrar_sala(cena.scene_file_path)


func atender_radio() -> void:
	AudioJogo.tocar(&"radio", som_radio)
	if assunto_batalha_ti:
		await atender_batalha_ti()
		return
	_sincronizar_descobertas()

	# As novas descobertas têm prioridade sobre notebook e alicate.
	var conversa: Dictionary = NarrativaDemo.obter_conversa(
		"radio",
		nome_personagem
	)

	if not conversa.is_empty():
		var novas_falas: Array[Dictionary] = conversa["falas"]

		if mostrar_diagnostico:
			print("RÁDIO: assunto = ", conversa["evento"])

		var terminou: bool = await mostrar_falas(novas_falas)

		if terminou:
			NarrativaDemo.concluir(
				"radio",
				String(conversa["evento"])
			)

		return

	# Preserva as conversas anteriores à exploração da TI.
	await atender_etapas_iniciais()


func atender_etapas_iniciais() -> void:
	var falas: Array[Dictionary] = []
	var chave: StringName = &""

	if ProgressoJogo.get_meta(
		&"stella_orientou_saida",
		false
	) == true:
		chave = &"radio_explicou_ferramentas"

		if ProgressoJogo.get_meta(chave, false) == true:
			falas = criar_lembrete_saida()
		else:
			falas = criar_explicacao_ferramentas()

	elif possui_alguma_ferramenta():
		falas = [
			fala(
				"COORDENADOR",
				"Conseguiu encontrar alguma coisa?"
			),
			fala(
				nome_personagem,
				"Encontrei ferramentas, mas a passagem está bloqueada."
			),
			fala(
				"COORDENADOR",
				"Volte e converse com a Stella. Ela pode conhecer outro caminho."
			)
		]

	elif contexto_sala == ContextoSala.ENFERMAGEM_2:
		var energia := StringName(
			"energia_" + String(identificador_quadro)
		)

		var fusivel := StringName(
			"fusivel_" + String(identificador_quadro)
		)

		if ProgressoJogo.get_meta(energia, false) == true:
			falas = [
				fala(
					nome_personagem,
					"Consegui ligar a energia."
				),
				fala(
					"COORDENADOR",
					"Ótimo. Procure ferramentas úteis nesta sala. Depois volte para conversar com a Stella."
				)
			]

		elif ProgressoJogo.get_meta(fusivel, false) == true:
			falas = [
				fala(
					nome_personagem,
					"Encontrei um fusível."
				),
				fala(
					"COORDENADOR",
					"Leve ao quadro elétrico e tente restabelecer a energia."
				)
			]

		else:
			chave = StringName(
				"radio_orientou_quadro_"
				+ String(identificador_quadro)
			)

			if ProgressoJogo.get_meta(chave, false) == true:
				falas = [
					fala(
						"COORDENADOR",
						"Encontrou o fusível?"
					),
					fala(
						nome_personagem,
						"Ainda estou procurando."
					),
					fala(
						"COORDENADOR",
						"Confira o chão perto do quadro elétrico."
					)
				]
			else:
				falas = [
					fala(
						nome_personagem,
						"Esta sala está escura. Estou ouvindo barulhos por perto."
					),
					fala(
						"COORDENADOR",
						"Use a lanterna e procure o quadro elétrico."
					),
					fala(
						"COORDENADOR",
						"Se estiver faltando um fusível, procure nas proximidades."
					)
				]

	else:
		falas = [
			fala(
				"COORDENADOR",
				"Como estão as coisas por aí?"
			),
			fala(
				nome_personagem,
				"Vou verificar a enfermaria."
			),
			fala(
				"COORDENADOR",
				"Certo. Use a chave que a Stella entregou e tome cuidado."
			)
		]

	var terminou: bool = await mostrar_falas(falas)

	if terminou and chave != &"":
		ProgressoJogo.set_meta(chave, true)


func criar_explicacao_ferramentas() -> Array[Dictionary]:
	var notebook: bool = possui_ferramenta("notebook")
	var alicate: bool = possui_ferramenta("alicate")

	var descricao: String = "Não estou carregando ferramentas."

	if notebook and alicate:
		descricao = "Encontrei um notebook e um alicate."
	elif notebook:
		descricao = "Encontrei um notebook."
	elif alicate:
		descricao = "Encontrei um alicate."

	var falas: Array[Dictionary] = [
		fala(
			"COORDENADOR",
			"O que você encontrou na enfermagem?"
		),
		fala(nome_personagem, descricao)
	]

	if notebook:
		falas.append(
			fala(
				"COORDENADOR",
				"O notebook pode acessar fechaduras eletrônicas. Procure terminais nas portas do setor de TI."
			)
		)

	if alicate:
		falas.append(
			fala(
				"COORDENADOR",
				"O alicate pode cortar grades leves e seus pontos de fixação. Confira as passagens de manutenção."
			)
		)

	if not notebook and not alicate:
		falas.append(
			fala(
				"COORDENADOR",
				"Veja se deixou alguma ferramenta para trás. Precisamos encontrar uma forma de abrir outra passagem."
			)
		)

	falas.append(
		fala(
			"COORDENADOR",
			"Procure um caminho até a saída de emergência do setor de TI."
		)
	)

	return falas


func criar_lembrete_saida() -> Array[Dictionary]:
	var falas: Array[Dictionary] = [
		fala(
			"COORDENADOR",
			"Conseguiu encontrar uma passagem?"
		),
		fala(
			nome_personagem,
			"Ainda estou verificando."
		)
	]

	if possui_ferramenta("notebook"):
		falas.append(
			fala(
				"COORDENADOR",
				"Use o notebook nos terminais das portas eletrônicas."
			)
		)

	if possui_ferramenta("alicate"):
		falas.append(
			fala(
				"COORDENADOR",
				"Procure uma grade que possa cortar com o alicate."
			)
		)

	falas.append(
		fala(
			"COORDENADOR",
			"Precisamos chegar à saída de emergência. Vá com cuidado."
		)
	)

	return falas


func possui_ferramenta(tipo: String) -> bool:
	return InventarioJogo.possui_ferramenta(
		identificador_jogador,
		tipo
	)


func possui_alguma_ferramenta() -> bool:
	return (
		possui_ferramenta("notebook")
		or possui_ferramenta("alicate")
	)


func fala(nome: String, texto: String) -> Dictionary:
	return {
		"nome": nome,
		"texto": texto,
		"tipo": 1
	}


func mostrar_falas(falas: Array[Dictionary]) -> bool:
	if not is_instance_valid(caixa_dialogo):
		return false

	if caixa_dialogo.get("configurado") == false:
		push_warning(
			"Rádio: a caixa de diálogo não está configurada."
		)
		return false

	if caixa_dialogo.get("ativo") == true or falas.is_empty():
		return false

	caixa_dialogo.call("iniciar_dialogo", falas)

	# Evita esperar indefinidamente se a caixa recusou abrir.
	if caixa_dialogo.get("ativo") != true:
		return false

	await Signal(caixa_dialogo, "dialogo_finalizado")
	return true

func criar_falas_ti() -> Array[Dictionary]:
	var falas: Array[Dictionary] = []
	if ProgressoJogo.get_meta(&"radio_batalha_ti_explicado", false) != true:
		falas = [
			fala(nome_personagem, "Coordenador, tem um robô de limpeza me atacando! E aquele computador está disparando folhas!"),
			fala("COORDENADOR", "Meu Deus... é o Zelador Zero, um projeto do time de robótica. O Professor.exe é o servidor experimental da TI. Até eles foram afetados?"),
			fala(nome_personagem, "Eu achei que esse vírus só atingisse pessoas."),
			fala("COORDENADOR", "Também achei. Mas essas máquinas não são organismos vivos... algo está interferindo nos sistemas delas. Não parece um acidente comum."),
			fala("COORDENADOR", "O quadro corta a alimentação do servidor, mas também apaga a luz. O Zelador usa bateria própria e continuará ativo."),
			fala("COORDENADOR", "Atraia o robô para a água que ele espalha e aplique o choque. Fora da poça, o choque só paralisa. Use isso para interromper as investidas."),
			fala(nome_personagem, "Entendido. Primeiro sobreviver; depois a gente descobre quem fez isso.")
		]
	else:
		var quadro: Node = get_parent().get_node_or_null("quadroeletrico/Interacao")
		var zelador: Node = get_parent().get_node_or_null("Zelador")
		if is_instance_valid(zelador) and zelador.get("morto") == true:
			falas = [fala("COORDENADOR", "O Zelador caiu. Desligue a alimentação do Professor.exe no quadro para encerrar o perigo.")]
		elif is_instance_valid(quadro) and quadro.get("luz_restaurada") == false:
			falas = [fala("COORDENADOR", "O servidor está sem energia, mas o robô ainda tem bateria. Use a lanterna e espere uma poça para provocar a sobrecarga.")]
		else:
			falas = [fala("COORDENADOR", "O Zelador está acelerando os ataques. Interrompa a investida com choque e use as poças contra ele. O quadro controla o servidor.")]
	return falas

func atender_batalha_ti() -> void:
	var terminou: bool = await mostrar_falas(criar_falas_ti())
	if terminou:
		ProgressoJogo.set_meta(&"radio_batalha_ti_explicado", true)
