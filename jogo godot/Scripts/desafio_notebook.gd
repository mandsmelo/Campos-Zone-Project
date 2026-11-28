extends CanvasLayer

signal desafio_finalizado(sucesso: bool)

@export_group("Áudio — vazio usa o som padrão")
@export var som_hacker: AudioStream
@export var som_tecla: AudioStream
@export var som_acerto: AudioStream
@export var som_falha: AudioStream

@export_group("Arte do notebook")
@export var imagem_notebook: Texture2D

# Espaço de referência usado para posicionar a arte e o conteúdo.
@export var tamanho_base: Vector2 = Vector2(1000, 700)

# Posição e tamanho da abertura da tela dentro do notebook.
@export var area_tela: Rect2 = Rect2(90, 55, 820, 460)

@export var margem_janela: float = 20.0
@export var escurecimento_fundo: Color = Color(0, 0, 0, 0.78)

@export_group("Texto")
@export_range(16, 40, 1) var tamanho_codigo: int = 25
@export var cor_codigo: Color = Color(0.65, 1.0, 0.75)
@export var cor_fundo_tela: Color = Color(0.025, 0.04, 0.055)

@export_group("Tentativas")
@export var intervalo_para_reabrir: float = 0.35

var ativo: bool = false
var pausa_anterior: bool = false

var raiz: Control
var notebook: Control
var tela: PanelContainer

var texto_codigo: RichTextLabel
var texto_instrucao: Label
var botoes: Array[Button] = []

var resposta_correta: int = 0
var ultimo_desafio: int = -1
var tempo_abertura: float = 0.0
var reabrir_liberado_em: int = 0

var fila_desafios: Array[int] = []

const DESAFIOS: Array[Dictionary] = [
	{
		"codigo": "energia = 4 + 3 * 2\nprint(energia)",
		"opcoes": ["14", "10", "11"],
		"correta": 1
	},
	{
		"codigo": "resto = 17 % 5\nprint(resto)",
		"opcoes": ["2", "3", "5"],
		"correta": 0
	},
	{
		"codigo": "resultado = 17 // 5\nprint(resultado)",
		"opcoes": ["2", "3.4", "3"],
		"correta": 2
	},
	{
		"codigo": "senha = \"TI\" + \"07\"\nprint(senha)",
		"opcoes": ["TI 07", "TI07", "07TI"],
		"correta": 1
	},
	{
		"codigo": "portas = [2, 4, 6]\nprint(portas[1])",
		"opcoes": ["2", "4", "6"],
		"correta": 1
	},
	{
		"codigo": "itens = [\"chave\", \"pilha\", \"fio\"]\nprint(len(itens))",
		"opcoes": ["2", "4", "3"],
		"correta": 2
	},
	{
		"codigo": "total = 0\nfor numero in range(4):\n    total += numero\nprint(total)",
		"opcoes": ["6", "10", "4"],
		"correta": 0
	},
	{
		"codigo": "energia = 8\nif energia >= 5:\n    print(\"ABERTA\")\nelse:\n    print(\"FECHADA\")",
		"opcoes": ["FECHADA", "ABERTA", "8"],
		"correta": 1
	},
	{
		"codigo": "def acesso(numero):\n    return numero * 2 + 1\n\nprint(acesso(3))",
		"opcoes": ["6", "9", "7"],
		"correta": 2
	},
	{
		"codigo": "numero = 1\nwhile numero < 5:\n    numero += 2\nprint(numero)",
		"opcoes": ["5", "3", "7"],
		"correta": 0
	},
	{
		"codigo": "tem_chave = True\nsem_energia = False\nprint(tem_chave and not sem_energia)",
		"opcoes": ["False", "True", "None"],
		"correta": 1
	},
	{
		"codigo": "codigo = \"CAMPUS\"\nprint(codigo[:3])",
		"opcoes": ["AMP", "CAMP", "CAM"],
		"correta": 2
	},
	{
		"codigo": "numeros = [3, 1, 2]\nnumeros.sort()\nprint(numeros[0])",
		"opcoes": ["1", "2", "3"],
		"correta": 0
	},
	{
		"codigo": "porta = {\"senha\": 42, \"andar\": 2}\nprint(porta[\"senha\"])",
		"opcoes": ["2", "42", "senha"],
		"correta": 1
	},
	{
		"codigo": "senha = \"2468\"\nif len(senha) == ____:\n    print(\"ACESSO LIBERADO\")",
		"opcoes": ["3", "5", "4"],
		"correta": 2,
		"instrucao": "Complete o espaço para exibir ACESSO LIBERADO."
	}
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100

	criar_interface()
	raiz.hide()

	get_viewport().size_changed.connect(ajustar_interface)
	ajustar_interface()


func criar_interface() -> void:
	raiz = Control.new()
	raiz.name = "InterfaceNotebook"
	add_child(raiz)

	raiz.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var fundo := ColorRect.new()
	fundo.color = escurecimento_fundo
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(fundo)

	fundo.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	notebook = Control.new()
	notebook.name = "Notebook"
	notebook.size = tamanho_base
	notebook.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(notebook)

	if imagem_notebook != null:
		var arte := TextureRect.new()
		arte.name = "ArteNotebook"
		arte.texture = imagem_notebook
		arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arte.stretch_mode = TextureRect.STRETCH_SCALE
		arte.mouse_filter = Control.MOUSE_FILTER_IGNORE

		notebook.add_child(arte)

		arte.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)
	else:
		criar_notebook_provisorio()

	criar_conteudo_tela()


func criar_notebook_provisorio() -> void:
	# Desenho simples enquanto você não adicionar sua arte.
	var largura: float = maxf(tamanho_base.x, 1.0)
	var altura: float = maxf(tamanho_base.y, 1.0)

	criar_painel(
		notebook,
		Rect2(
			largura * 0.06,
			altura * 0.025,
			largura * 0.88,
			altura * 0.75
		),
		Color(0.12, 0.14, 0.17),
		Color(0.45, 0.48, 0.52),
		5
	)

	criar_painel(
		notebook,
		Rect2(
			0,
			altura * 0.78,
			largura,
			altura * 0.20
		),
		Color(0.25, 0.28, 0.32),
		Color(0.5, 0.53, 0.57),
		4
	)

	# Teclas decorativas.
	for linha in range(4):
		for coluna in range(12):
			var tecla := ColorRect.new()
			tecla.color = Color(0.07, 0.08, 0.10)
			tecla.mouse_filter = Control.MOUSE_FILTER_IGNORE

			tecla.position = Vector2(
				largura * 0.15 + coluna * largura * 0.058,
				altura * 0.805 + linha * altura * 0.025
			)

			tecla.size = Vector2(
				largura * 0.048,
				altura * 0.017
			)

			notebook.add_child(tecla)

	criar_painel(
		notebook,
		Rect2(
			largura * 0.41,
			altura * 0.915,
			largura * 0.18,
			altura * 0.04
		),
		Color(0.18, 0.20, 0.23),
		Color(0.38, 0.41, 0.45),
		2
	)


func criar_painel(
	pai: Node,
	retangulo: Rect2,
	cor: Color,
	cor_borda: Color,
	largura_borda: int
) -> Panel:
	var painel := Panel.new()
	painel.position = retangulo.position
	painel.size = retangulo.size
	painel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = cor_borda
	estilo.set_border_width_all(largura_borda)

	painel.add_theme_stylebox_override("panel", estilo)
	pai.add_child(painel)

	return painel


func criar_conteudo_tela() -> void:
	tela = PanelContainer.new()
	tela.name = "TelaDoNotebook"
	tela.position = area_tela.position
	tela.size = area_tela.size
	tela.clip_contents = true
	notebook.add_child(tela)

	var estilo_tela := StyleBoxFlat.new()
	estilo_tela.bg_color = cor_fundo_tela
	estilo_tela.content_margin_left = 14
	estilo_tela.content_margin_right = 14
	estilo_tela.content_margin_top = 10
	estilo_tela.content_margin_bottom = 10

	tela.add_theme_stylebox_override(
		"panel",
		estilo_tela
	)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 6)
	tela.add_child(coluna)

	var titulo := Label.new()
	titulo.text = "TERMINAL DE ACESSO"
	titulo.add_theme_color_override(
		"font_color",
		Color(0.45, 0.95, 1.0)
	)
	titulo.add_theme_font_size_override("font_size", 22)
	coluna.add_child(titulo)

	texto_instrucao = Label.new()
	texto_instrucao.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)
	texto_instrucao.add_theme_color_override(
		"font_color",
		Color(0.85, 0.9, 0.95)
	)
	texto_instrucao.add_theme_font_size_override(
		"font_size",
		16
	)
	coluna.add_child(texto_instrucao)

	texto_codigo = RichTextLabel.new()
	texto_codigo.bbcode_enabled = false
	texto_codigo.scroll_active = true
	texto_codigo.fit_content = false
	texto_codigo.focus_mode = Control.FOCUS_NONE
	texto_codigo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	texto_codigo.custom_minimum_size.y = 90

	texto_codigo.add_theme_color_override(
		"default_color",
		cor_codigo
	)
	texto_codigo.add_theme_font_size_override(
		"normal_font_size",
		tamanho_codigo
	)

	var fonte := SystemFont.new()
	fonte.font_names = PackedStringArray(["monospace"])

	texto_codigo.add_theme_font_override(
		"normal_font",
		fonte
	)

	coluna.add_child(texto_codigo)

	var respostas := VBoxContainer.new()
	respostas.add_theme_constant_override("separation", 4)
	coluna.add_child(respostas)

	for indice in range(3):
		var botao := Button.new()
		botao.custom_minimum_size.y = 34
		botao.focus_mode = Control.FOCUS_ALL
		botao.add_theme_font_size_override("font_size", 18)

		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(0.10, 0.15, 0.20)
		normal.border_color = Color(0.23, 0.33, 0.40)
		normal.set_border_width_all(1)

		var selecionado := StyleBoxFlat.new()
		selecionado.bg_color = Color(0.12, 0.30, 0.38)
		selecionado.border_color = Color(0.45, 0.95, 1.0)
		selecionado.set_border_width_all(3)

		botao.add_theme_stylebox_override(
			"normal",
			normal
		)
		botao.add_theme_stylebox_override(
			"hover",
			selecionado
		)
		botao.add_theme_stylebox_override(
			"focus",
			selecionado
		)
		botao.add_theme_stylebox_override(
			"pressed",
			selecionado
		)

		for propriedade in [
			"font_color",
			"font_focus_color",
			"font_hover_color",
			"font_pressed_color"
		]:
			botao.add_theme_color_override(
				propriedade,
				Color.WHITE
			)

		botao.pressed.connect(responder.bind(indice))

		respostas.add_child(botao)
		botoes.append(botao)

	for indice in range(botoes.size()):
		var anterior: Button = botoes[
			(indice + botoes.size() - 1) % botoes.size()
		]

		var proximo: Button = botoes[
			(indice + 1) % botoes.size()
		]

		botoes[indice].focus_neighbor_top = (
			botoes[indice].get_path_to(anterior)
		)

		botoes[indice].focus_neighbor_bottom = (
			botoes[indice].get_path_to(proximo)
		)

	var ajuda := Label.new()
	ajuda.text = (
		"Direcional: escolher | Confirmar: responder | Esc: sair\n"
		+ "Errou? A tentativa termina. Reabra para outro desafio."
	)
	ajuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ajuda.add_theme_color_override(
		"font_color",
		Color(0.65, 0.72, 0.78)
	)
	ajuda.add_theme_font_size_override("font_size", 13)
	coluna.add_child(ajuda)


func ajustar_interface() -> void:
	if not is_instance_valid(notebook):
		return

	var tamanho_viewport: Vector2 = (
		get_viewport().get_visible_rect().size
	)

	var base := Vector2(
		maxf(tamanho_base.x, 1.0),
		maxf(tamanho_base.y, 1.0)
	)

	var disponivel: Vector2 = (
		tamanho_viewport
		- Vector2.ONE * maxf(margem_janela, 0.0) * 2.0
	)

	var escala: float = minf(
		disponivel.x / base.x,
		disponivel.y / base.y
	)

	escala = clampf(escala, 0.1, 1.0)

	notebook.size = base
	notebook.scale = Vector2.ONE * escala
	notebook.position = (
		tamanho_viewport - base * escala
	) * 0.5


func sortear_desafio() -> int:
	if fila_desafios.is_empty():
		for indice in range(DESAFIOS.size()):
			fila_desafios.append(indice)

		fila_desafios.shuffle()

		# Impede repetir o último ao começar uma nova rodada.
		var ultimo_indice: int = fila_desafios.size() - 1

		if (
			fila_desafios.size() > 1
			and fila_desafios[ultimo_indice] == ultimo_desafio
		):
			var auxiliar: int = fila_desafios[0]
			fila_desafios[0] = fila_desafios[ultimo_indice]
			fila_desafios[ultimo_indice] = auxiliar

	var sorteado: int = int(fila_desafios.pop_back())
	ultimo_desafio = sorteado

	return sorteado


func iniciar_desafio(player: CharacterBody2D) -> bool:
	if ativo or not is_instance_valid(player):
		return false

	if Time.get_ticks_msec() < reabrir_liberado_em:
		return false

	if not is_instance_valid(raiz):
		return false

	var indice: int = sortear_desafio()
	var desafio: Dictionary = DESAFIOS[indice]
	var opcoes: Array = desafio["opcoes"]

	var ordem_respostas: Array[int] = [0, 1, 2]
	ordem_respostas.shuffle()

	for posicao in range(botoes.size()):
		var indice_original: int = ordem_respostas[posicao]

		botoes[posicao].text = (
			"%s — %s"
			% [posicao + 1, opcoes[indice_original]]
		)

		if indice_original == int(desafio["correta"]):
			resposta_correta = posicao

	texto_codigo.text = String(desafio["codigo"])
	texto_codigo.scroll_to_line(0)

	texto_instrucao.text = String(
		desafio.get(
			"instrucao",
			"Qual resultado este código Python exibe?"
		)
	)

	player.velocity = Vector2.ZERO

	pausa_anterior = get_tree().paused
	ativo = true
	tempo_abertura = 0.2

	get_tree().paused = true

	ajustar_interface()
	raiz.show()
	botoes[0].grab_focus()

	AudioJogo.tocar(&"hacker", som_hacker)

	return true


func _process(delta: float) -> void:
	tempo_abertura = maxf(
		tempo_abertura - delta,
		0.0
	)


func _input(event: InputEvent) -> void:
	if not ativo or event.is_echo():
		return

	# Se o mesmo botão estiver configurado para confirmar e
	# cancelar, a confirmação tem prioridade.
	if (
		event.is_action_pressed("ui_cancel")
		and not event.is_action_pressed("ui_accept")
	):
		get_viewport().set_input_as_handled()
		finalizar(false)
		return

	if event is InputEventKey:
		if not event.pressed:
			return

		if event.keycode == KEY_PAGEUP:
			texto_codigo.get_v_scroll_bar().value -= 100.0
			get_viewport().set_input_as_handled()

		elif event.keycode == KEY_PAGEDOWN:
			texto_codigo.get_v_scroll_bar().value += 100.0
			get_viewport().set_input_as_handled()


func responder(indice: int) -> void:
	if not ativo or tempo_abertura > 0.0:
		return

	if indice < 0 or indice >= botoes.size():
		return

	AudioJogo.tocar(&"tecla", som_tecla)

	# Uma resposta errada encerra a tentativa imediatamente.
	finalizar(indice == resposta_correta)


func finalizar(sucesso: bool) -> void:
	if not ativo:
		return

	ativo = false
	tempo_abertura = 0.0

	get_viewport().set_input_as_handled()

	for botao in botoes:
		botao.release_focus()

	raiz.hide()

	reabrir_liberado_em = Time.get_ticks_msec() + int(
		maxf(intervalo_para_reabrir, 0.0) * 1000.0
	)

	AudioJogo.tocar(
		&"acerto" if sucesso else &"falha",
		som_acerto if sucesso else som_falha
	)

	get_tree().paused = pausa_anterior

	# A porta recebe true somente quando a resposta está correta.
	desafio_finalizado.emit(sucesso)


func _exit_tree() -> void:
	if ativo and get_tree() != null:
		get_tree().paused = pausa_anterior
