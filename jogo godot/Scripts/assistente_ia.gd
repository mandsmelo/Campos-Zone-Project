extends CanvasLayer
## Perguntas consultam a API. Dicas automáticas leem o estado local da partida.
const Contexto = preload("res://Scripts/contexto_ia.gd")
@export var endereco_api: String = "http://127.0.0.1:8000"
@export_range(1, 2) var numero_jogador_dicas: int = 1
@export var intervalo_contexto: float = 1.0
var tela: Control
var janela: PanelContainer
var dica: PanelContainer
var texto_dica: Label
var local_atual: Label
var resposta: RichTextLabel
var pergunta: LineEdit
var alternar_dicas: CheckButton
var abrir_botao: Button
var http: HTTPRequest
var ocupado: bool = false
var tipo_pedido: String = ""
var pausa_anterior: bool = false
var dicas_ativas: bool = false
var contexto: Dictionary = {}
var contador: float = 0.0
var cena_em_pergunta: Node
var botoes: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 180
	var config := ConfigFile.new()
	if config.load("user://assistente_ia.cfg") == OK:
		dicas_ativas = bool(config.get_value("interface", "mostrar_dicas", false))
	http = HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	http.request_completed.connect(receber_resposta)
	criar_interface()
	tela.hide()
	dica.hide()
	abrir_botao.hide()
	get_viewport().size_changed.connect(ajustar_interface)
	ajustar_interface()

func botao(pai: Node, texto: String, acao: Callable) -> Button:
	var novo := Button.new()
	novo.text = texto
	novo.pressed.connect(acao)
	pai.add_child(novo)
	botoes.append(novo)
	return novo

func estilo() -> StyleBoxFlat:
	var caixa := StyleBoxFlat.new()
	caixa.bg_color = Color(0.025, 0.045, 0.065, 0.96)
	caixa.border_color = Color(0.25, 0.65, 0.72)
	caixa.set_border_width_all(2)
	caixa.content_margin_left = 14
	caixa.content_margin_right = 14
	caixa.content_margin_top = 10
	caixa.content_margin_bottom = 10
	return caixa

func criar_interface() -> void:
	abrir_botao = Button.new()
	abrir_botao.text = "IA"
	abrir_botao.tooltip_text = "Assistente — F1. O controle pode usar a ação assistente_ia."
	abrir_botao.pressed.connect(abrir)
	add_child(abrir_botao)
	dica = PanelContainer.new()
	dica.add_theme_stylebox_override("panel", estilo())
	dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dica)
	texto_dica = Label.new()
	texto_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texto_dica.add_theme_font_size_override("font_size", 15)
	texto_dica.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dica.add_child(texto_dica)
	tela = Control.new()
	add_child(tela)
	tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 0.28)
	tela.add_child(fundo)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	janela = PanelContainer.new()
	janela.add_theme_stylebox_override("panel", estilo())
	tela.add_child(janela)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	janela.add_child(coluna)
	var cabecalho := HBoxContainer.new()
	coluna.add_child(cabecalho)
	var titulo := Label.new()
	titulo.text = "ASSISTENTE DO CAMPUS"
	titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecalho.add_child(titulo)
	var fechar_botao := Button.new()
	fechar_botao.text = "Fechar / F1"
	fechar_botao.pressed.connect(fechar)
	cabecalho.add_child(fechar_botao)
	alternar_dicas = CheckButton.new()
	alternar_dicas.text = "Mostrar dicas na tela durante o jogo"
	alternar_dicas.button_pressed = dicas_ativas
	alternar_dicas.toggled.connect(definir_dicas)
	coluna.add_child(alternar_dicas)
	var seletor := OptionButton.new()
	seletor.add_item("Orientar jogador 1", 1)
	seletor.add_item("Orientar jogador 2", 2)
	seletor.select(numero_jogador_dicas - 1)
	seletor.item_selected.connect(func(indice: int) -> void:
		numero_jogador_dicas = indice + 1
		atualizar_contexto())
	coluna.add_child(seletor)
	local_atual = Label.new()
	local_atual.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	coluna.add_child(local_atual)
	var linha := HBoxContainer.new()
	coluna.add_child(linha)
	pergunta = LineEdit.new()
	pergunta.placeholder_text = "Ex.: o que faço agora? Como uso a lanterna?"
	pergunta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pergunta.text_submitted.connect(perguntar)
	linha.add_child(pergunta)
	botao(linha, "Enviar", func() -> void: perguntar(pergunta.text))
	var atalhos := HBoxContainer.new()
	coluna.add_child(atalhos)
	botao(atalhos, "Próximo objetivo", func() -> void: perguntar("O que faço agora?"))
	botao(atalhos, "Comandos", func() -> void: perguntar("Quais são os comandos?"))
	botao(atalhos, "Verificar API", func() -> void: enviar("saude", "/health"))
	resposta = RichTextLabel.new()
	resposta.bbcode_enabled = false
	resposta.scroll_active = true
	resposta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	resposta.custom_minimum_size.y = 140
	resposta.text = "Pergunte sobre a sala, os objetivos, itens ou comandos."
	coluna.add_child(resposta)

func ajustar_interface() -> void:
	var tamanho: Vector2 = get_viewport().get_visible_rect().size
	janela.size = Vector2(minf(620, tamanho.x - 24), minf(440, tamanho.y - 24))
	janela.position = (tamanho - janela.size) * 0.5
	dica.size = Vector2(minf(500, tamanho.x - 40), 0)
	dica.position = Vector2((tamanho.x - dica.size.x) * 0.5, 65)
	abrir_botao.position = Vector2(tamanho.x - 60, tamanho.y - 50)
	abrir_botao.size = Vector2(44, 34)

func _process(delta: float) -> void:
	if tela.visible and (not is_instance_valid(cena_em_pergunta) or get_tree().current_scene != cena_em_pergunta):
		fechar()
	contador -= delta
	if contador <= 0:
		contador = maxf(intervalo_contexto, 0.25)
		atualizar_contexto()

func atualizar_contexto() -> void:
	contexto = Contexto.capturar(get_tree(), numero_jogador_dicas)
	var permitido: bool = contexto.get("em_partida", false) and contexto.get("jogador_livre", false)
	abrir_botao.visible = permitido and not tela.visible
	dica.visible = permitido and dicas_ativas and not tela.visible and not get_tree().paused
	if contexto.is_empty():
		local_atual.text = "Esse jogador não foi encontrado nesta sala."
		return
	local_atual.text = "%s | Jogador %s | Vida: %s | Bateria: %.0f" % [contexto.sala, contexto.jogador, contexto.vida, contexto.lanterna.bateria]
	var resumo: String = String(contexto.objetivo)
	if resumo.length() > 230:
		resumo = resumo.left(230).rsplit(" ", true, 1)[0] + "…"
	texto_dica.text = resumo + "  [F1: ajuda]"
	dica.size.y = 0

func definir_dicas(valor: bool) -> void:
	dicas_ativas = valor
	var config := ConfigFile.new()
	config.set_value("interface", "mostrar_dicas", valor)
	config.save("user://assistente_ia.cfg")
	atualizar_contexto()

func _input(event: InputEvent) -> void:
	if event.is_echo(): return
	var acionou: bool = event is InputEventKey and event.pressed and event.keycode == KEY_F1
	if InputMap.has_action("assistente_ia"):
		acionou = acionou or event.is_action_pressed("assistente_ia")
	if acionou:
		get_viewport().set_input_as_handled()
		if tela.visible: fechar()
		else: abrir()
	elif tela.visible and event.is_action_pressed("ui_cancel") and not event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		fechar()

func abrir() -> void:
	if tela.visible or get_tree().paused: return
	atualizar_contexto()
	if not contexto.get("em_partida", false) or not contexto.get("jogador_livre", false): return
	cena_em_pergunta = get_tree().current_scene
	pausa_anterior = get_tree().paused
	get_tree().paused = true
	tela.show()
	dica.hide()
	abrir_botao.hide()
	pergunta.grab_focus()
	resposta.text = String(contexto.objetivo) + "\n\nDigite uma pergunta ou use os atalhos."

func fechar() -> void:
	if not tela.visible: return
	if ocupado:
		http.cancel_request()
		definir_ocupado(false)
	tela.hide()
	cena_em_pergunta = null
	get_tree().paused = pausa_anterior
	atualizar_contexto()

func definir_ocupado(valor: bool) -> void:
	ocupado = valor
	for item in botoes: item.disabled = valor

func perguntar(texto: String) -> void:
	if texto.strip_edges().is_empty():
		resposta.text = "Digite uma pergunta."
		return
	atualizar_contexto()
	if contexto.is_empty():
		resposta.text = "Não encontrei esse jogador na sala atual."
		return
	enviar("chat", "/faq/search", {"pergunta": texto.strip_edges(), "contexto": contexto})

func enviar(tipo: String, rota: String, dados: Dictionary = {}) -> void:
	if ocupado: return
	tipo_pedido = tipo
	definir_ocupado(true)
	resposta.text = "Consultando..."
	var metodo: int = HTTPClient.METHOD_GET if tipo == "saude" else HTTPClient.METHOD_POST
	var erro: Error = http.request(endereco_api.trim_suffix("/") + rota, ["Content-Type: application/json"], metodo, "" if tipo == "saude" else JSON.stringify(dados))
	if erro != OK:
		definir_ocupado(false)
		mostrar_falha("Não foi possível iniciar a conexão: %s" % erro)

func mostrar_falha(motivo: String) -> void:
	resposta.text = motivo + "\nAPI: " + endereco_api + "\n\nOrientação LOCAL, sem consulta à IA:\n" + String(contexto.get("objetivo", "Abra uma partida para receber orientações."))

func receber_resposta(resultado: int, codigo: int, _cabecalhos: PackedStringArray, corpo: PackedByteArray) -> void:
	definir_ocupado(false)
	if resultado != HTTPRequest.RESULT_SUCCESS:
		mostrar_falha("Servidor sem resposta. Inicie a API e mantenha o terminal aberto.")
		return
	var dados: Variant = JSON.parse_string(corpo.get_string_from_utf8())
	if not dados is Dictionary:
		mostrar_falha("A API não retornou JSON válido.")
		return
	if codigo < 200 or codigo >= 300:
		mostrar_falha("HTTP %s: %s" % [codigo, str(dados.get("detail", dados))])
		return
	if tipo_pedido == "saude":
		resposta.text = "Guia contextual: %s\nBusca semântica: %s\nRegressão: %s\n\nNo modo rápido, as dicas contextuais funcionam sem carregar os modelos de ML." % [dados.get("guia_contextual", {}).get("status", "não encontrado; atualize a API"), dados.get("chatbot", {}).get("status", "?"), dados.get("regressao", {}).get("status", "?")]
	else:
		resposta.text = String(dados.get("resposta", "Sem resposta.")) + "\n\nSala: " + String(contexto.get("sala", "?")) + " | Modo: " + String(dados.get("modo_resposta", "API"))

func _exit_tree() -> void:
	if ocupado and is_instance_valid(http): http.cancel_request()
	if is_instance_valid(tela) and tela.visible and get_tree() != null:
		get_tree().paused = pausa_anterior
