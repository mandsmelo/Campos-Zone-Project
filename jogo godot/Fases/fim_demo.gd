extends CanvasLayer

@export_group("Referências")
@export var lula: Node
@export var fonte_final: Node
@export var sinal_final: StringName = &"batalha_concluida"

@export_group("Retorno")
@export_file("*.tscn") var cena_inicial: String
@export var acao_interagir: StringName = &"interagir"

@export_group("Mensagem")
@export var titulo: String = "PARABÉNS!"
@export_multiline var mensagem: String = (
	"Você concluiu a versão demo."
)
@export_multiline var rodape: String = (
	"Obrigado por jogar Campus Zone!\n"
	+ "Essa história ainda está em desenvolvimento."
)

var exibida: bool = false
var pausou_jogo: bool = false
var retornando: bool = false
var tempo_na_tela: float = 0.0
var mouse_anterior: int = Input.MOUSE_MODE_VISIBLE


class Fogos:
	extends Node2D

	var particulas: Array[Dictionary] = []
	var espera: float = 0.0

	var cores: Array[Color] = [
		Color("#ffd166"),
		Color("#ef476f"),
		Color("#06d6a0"),
		Color("#56bfff"),
		Color("#c792ff")
	]


	func _process(delta: float) -> void:
		espera -= delta

		if espera <= 0.0:
			explodir()
			espera = randf_range(0.3, 0.7)

		for indice in range(particulas.size() - 1, -1, -1):
			var particula: Dictionary = particulas[indice]
			var vida: float = float(particula["vida"]) - delta

			if vida <= 0.0:
				particulas.remove_at(indice)
				continue

			var velocidade: Vector2 = particula["velocidade"]
			velocidade.y += 65.0 * delta

			var posicao: Vector2 = particula["posicao"]
			posicao += velocidade * delta

			particula["vida"] = vida
			particula["velocidade"] = velocidade
			particula["posicao"] = posicao

			particulas[indice] = particula

		queue_redraw()


	func explodir() -> void:
		var tamanho: Vector2 = get_viewport_rect().size

		var origem := Vector2(
			randf_range(tamanho.x * 0.1, tamanho.x * 0.9),
			randf_range(tamanho.y * 0.08, tamanho.y * 0.65)
		)

		var cor: Color = cores.pick_random()

		for indice in range(45):
			var angulo: float = TAU * float(indice) / 45.0
			var velocidade := Vector2.from_angle(angulo)
			velocidade *= randf_range(65.0, 200.0)

			var vida: float = randf_range(0.8, 1.5)

			particulas.append({
				"posicao": origem,
				"velocidade": velocidade,
				"vida": vida,
				"vida_inicial": vida,
				"cor": cor,
				"tamanho": randf_range(2.0, 4.0)
			})


	func _draw() -> void:
		for particula in particulas:
			var cor: Color = particula["cor"]

			cor.a = clampf(
				float(particula["vida"])
				/ float(particula["vida_inicial"]),
				0.0,
				1.0
			)

			var posicao: Vector2 = particula["posicao"]
			var velocidade: Vector2 = particula["velocidade"]

			draw_line(
				posicao,
				posicao - velocidade * 0.035,
				cor,
				1.5,
				true
			)

			draw_circle(
				posicao,
				float(particula["tamanho"]),
				cor
			)


func _ready() -> void:
	add_to_group("telas_fim_demo")
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100

	var fonte: Node = fonte_final if is_instance_valid(fonte_final) else lula
	var sinal: StringName = sinal_final if is_instance_valid(fonte_final) else &"derrotada"
	if not is_instance_valid(fonte) or not fonte.has_signal(sinal):
		push_error("FimDemo: confira a fonte e o sinal de conclusão.")
		return
	fonte.connect(sinal, _ao_derrotar_lula)


func _process(delta: float) -> void:
	if exibida:
		tempo_na_tela += delta
		if tempo_na_tela >= 0.5 and not retornando:
			for acao in [acao_interagir, StringName("coop_p1_" + String(acao_interagir)), StringName("coop_p2_" + String(acao_interagir))]:
				if InputMap.has_action(acao) and Input.is_action_just_pressed(acao):
					_voltar_para_cena_inicial()
					break


func _input(event: InputEvent) -> void:
	if not exibida or retornando:
		return

	if event.is_echo():
		return

	# Evita que a interação que terminou a luta feche a tela.
	if tempo_na_tela < 0.5:
		return

	var pressionou: bool = false

	var acoes: Array[StringName] = [
		acao_interagir,
		StringName("coop_p1_" + String(acao_interagir)),
		StringName("coop_p2_" + String(acao_interagir))
	]

	for acao in acoes:
		if InputMap.has_action(acao):
			if event.is_action_pressed(acao):
				pressionou = true
				break

	if pressionou:
		get_viewport().set_input_as_handled()
		_voltar_para_cena_inicial()


func _ao_derrotar_lula() -> void:
	_mostrar_conclusao.call_deferred()


func _mostrar_conclusao() -> void:
	if SessaoJogo.tem_proximo_chefe():
		SessaoJogo.avancar_chefe()
		return
	AudioJogo.tocar(&"vitoria")
	if exibida:
		return

	SessaoJogo.concluir_partida()
	exibida = true
	tempo_na_tela = 0.0

	mouse_anterior = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if not get_tree().paused:
		get_tree().paused = true
		pausou_jogo = true

	var tela := Control.new()
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tela.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(tela)

	var fundo := ColorRect.new()
	fundo.color = Color("#101322")
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.add_child(fundo)

	var fogos := Fogos.new()
	tela.add_child(fogos)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.add_child(centro)

	var margem := MarginContainer.new()
	margem.add_theme_constant_override("margin_left", 24)
	margem.add_theme_constant_override("margin_right", 24)
	centro.add_child(margem)

	var textos := VBoxContainer.new()
	textos.add_theme_constant_override("separation", 20)
	margem.add_child(textos)

	textos.add_child(
		criar_texto("CAMPUS ZONE", 22, Color("#8fa3bc"))
	)

	var texto_titulo := criar_texto(
		titulo, 52, Color("#ffd166")
	)
	textos.add_child(texto_titulo)

	textos.add_child(
		criar_texto(mensagem, 28, Color.WHITE)
	)

	textos.add_child(
		criar_texto(rodape, 18, Color("#b8c4d8"))
	)

	var aviso := criar_texto(
		"Pressione INTERAGIR para voltar ao início",
		18,
		Color("#ffd166")
	)
	textos.add_child(aviso)

	tela.modulate.a = 0.0

	var entrada := create_tween()
	entrada.tween_property(tela, "modulate:a", 1.0, 0.65)

	var brilho := create_tween()
	brilho.set_loops()

	brilho.tween_property(
		texto_titulo,
		"modulate",
		Color(1.0, 0.85, 0.6),
		0.9
	)

	brilho.tween_property(
		texto_titulo,
		"modulate",
		Color.WHITE,
		0.9
	)


func criar_texto(
	conteudo: String,
	tamanho: int,
	cor: Color
) -> Label:
	var texto := Label.new()

	texto.text = conteudo
	texto.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texto.mouse_filter = Control.MOUSE_FILTER_IGNORE

	texto.add_theme_font_size_override("font_size", tamanho)
	texto.add_theme_color_override("font_color", cor)
	texto.add_theme_color_override(
		"font_shadow_color",
		Color(0.0, 0.0, 0.0, 0.7)
	)
	texto.add_theme_constant_override("shadow_offset_x", 2)
	texto.add_theme_constant_override("shadow_offset_y", 3)

	return texto


func _voltar_para_cena_inicial() -> void:
	if cena_inicial.is_empty():
		cena_inicial = "res://Fases/cena1.tscn"

	if not ResourceLoader.exists(cena_inicial):
		push_error("FimDemo: cena não encontrada: " + cena_inicial)
		return

	retornando = true
	_efetuar_retorno.call_deferred()


func _efetuar_retorno() -> void:
	SessaoJogo.concluir_partida()
	# Valida antes de limpar o progresso.
	var destino := load(cena_inicial) as PackedScene
	if destino == null:
		retornando = false
		push_error("FimDemo: não foi possível carregar a cena do menu.")
		return
	ProgressoJogo.reiniciar()
	Cooperativo.encerrar_partida()
	get_tree().paused = false
	var erro: Error = get_tree().change_scene_to_packed(destino)
	if erro != OK:
		retornando = false
		get_tree().paused = true
		push_error("FimDemo: falha ao voltar ao menu: " + str(erro))


func _exit_tree() -> void:
	if exibida:
		Input.mouse_mode = mouse_anterior

	if pausou_jogo:
		get_tree().paused = false
