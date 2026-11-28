extends RefCounted
## Lê a cena e o progresso; nunca altera a partida.
const NOMES: Dictionary = {
	"cena1": "Entrada do campus", "cena_2": "Recepção / cenário 2",
	"salaenfermagem": "Enfermagem", "sala_2enfermagem": "Enfermagem escura",
	"corredor1": "Corredor de TI", "salati": "Sala de TI / armas",
	"salati_2": "Sala de TI / fusível", "final": "Arena da Lula",
	"final_ti": "Arena do Zelador e Professor.exe"
}

static func capturar(arvore: SceneTree, numero: int = 1) -> Dictionary:
	var cena: Node = arvore.current_scene
	if not is_instance_valid(cena): return {}
	var jogador: CharacterBody2D
	for item in arvore.get_nodes_in_group("player"):
		if item is CharacterBody2D and cena.is_ancestor_of(item) and int(item.get("numero_jogador")) == numero:
			jogador = item
			break
	if not is_instance_valid(jogador): return {}
	var progresso: Node = arvore.root.get_node("ProgressoJogo")
	var inventario: Node = arvore.root.get_node("InventarioJogo")
	var sessao: Node = arvore.root.get_node_or_null("SessaoJogo")
	var id := StringName("jogador_%d" % numero)
	var arquivo: String = cena.scene_file_path.get_file().get_basename()
	var meta: Dictionary = {}
	for chave in progresso.get_meta_list():
		var valor: Variant = progresso.get_meta(chave)
		if valor is bool or valor is String or valor is StringName or valor is int:
			meta[String(chave)] = String(valor) if valor is StringName else valor
	var luz: Node = jogador.get_node_or_null("Lanterna")
	var lanterna: Dictionary = {"possui": false, "tipo": "normal", "bateria": 0.0}
	if is_instance_valid(luz):
		lanterna = {"possui": luz.call("tem_lanterna"), "tipo": luz.call("tipo_equipado"), "bateria": float(luz.get("bateria_atual")), "ligada": luz.get("ligada")}
	var estado: Dictionary = {
		"cena": cena.scene_file_path, "sala": String(NOMES.get(arquivo, arquivo)),
		"arquivo": arquivo, "jogador": numero, "vida": int(jogador.get("vida_atual")),
		"posicao": {"x": snappedf(jogador.global_position.x, 1), "y": snappedf(jogador.global_position.y, 1)},
		"ferramentas": inventario.call("obter_ferramentas", id),
		"arma": inventario.call("obter_arma", id).get("tipo", "nenhuma"),
		"lanterna": lanterna, "progresso": meta,
		"stella_apresentada": progresso.get("stella_apresentada"),
		"chave_enfermaria": progresso.get("possui_chave_enfermaria"),
		"enfermaria_verificada": progresso.get("enfermaria_verificada"),
		"modo_chefes": sessao.get("modo_chefes") if is_instance_valid(sessao) else false,
		"em_partida": cena.get("menu_aberto") != true and jogador.get("morto") != true,
		"jogador_livre": jogador.is_physics_processing(),
		"controles": controles(jogador), "proximos": [], "chefes": {}
	}
	var proximos: Array[Dictionary] = []
	for no in cena.find_children("*", "", true, false):
		if no.get_script() == null: continue
		var script: String = no.get_script().resource_path.get_file()
		if script == "controle_tentaculos.gd": estado.chefes["tentaculos"] = int(no.get("restantes"))
		if script == "zelador.gd":
			estado.chefes["zelador_vida"] = int(no.get("vida"))
			estado.chefes["zelador_morto"] = bool(no.get("morto"))
			estado.chefes["zelador_fase"] = no.call("fase_atual")
		if script == "professor_exe.gd": estado.chefes["professor_ligado"] = bool(no.get("energizado"))
		if not no is Node2D: continue
		var tipo: String = ""
		var dados: Dictionary = {}
		if no.get("nome_objeto") != null and no.get("descricao") != null:
			tipo = "objeto"
			dados = {"nome": String(no.get("nome_objeto")), "descricao": String(no.get("descricao")).left(800)}
		elif script.begins_with("porta_") or script == "caminhosalas.gd":
			tipo = "porta"
			dados = {"nome": String(no.get("nome_sala")) if no.get("nome_sala") != null else String(no.name)}
			for propriedade in ["aberta", "modo_abertura", "exigir_energia", "identificador_quadro", "chave_necessaria", "caminho_cena_destino"]:
				var valor: Variant = no.get(propriedade)
				if valor != null: dados[propriedade] = String(valor) if valor is StringName else valor
		elif script == "interacao.gd":
			tipo = "quadro"
			dados = {"nome": "Quadro elétrico", "ligado": no.get("luz_restaurada"), "fusivel": String(no.get("identificador_fusivel")), "energia": String(no.get("identificador_energia"))}
		elif script == "arma_coletavel.gd": tipo = "arma"
		elif script == "fusivel.gd": tipo = "fusivel"
		elif script == "lanterna_coletavel.gd": tipo = "lanterna"
		if tipo.is_empty(): continue
		var distancia: float = jogador.global_position.distance_to(no.global_position)
		if distancia > 130: continue
		dados["tipo"] = tipo
		dados["distancia"] = roundf(distancia)
		proximos.append(dados)
	proximos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.distancia < b.distancia)
	var equipe: Array = []
	var coop: Node = arvore.root.get_node("Cooperativo")
	for n in ([1, 2] if coop.get("ativo") else [1]):
		for ferramenta in inventario.call("obter_ferramentas", StringName("jogador_%d" % n)):
			if not equipe.has(ferramenta): equipe.append(ferramenta)
	estado["ferramentas_equipe"] = equipe
	estado.proximos = proximos.slice(0, 6)
	estado["objetivo"] = objetivo(estado)
	return estado

static func controles(jogador: CharacterBody2D) -> Dictionary:
	var resultado: Dictionary = {}
	for acao in ["interagir", "lanterna", "atirar", "radio", "correr", "rastejar", "pular", "inventario", "move_left", "move_right", "move_up", "move_down", "voltar_menu", "ui_accept", "ui_up", "ui_down"]:
		var local: StringName = jogador.call("acao_local", StringName(acao)) if acao not in ["voltar_menu", "ui_accept", "ui_up", "ui_down"] else StringName(acao)
		var teclado: Array[String] = []
		var controle: Array[String] = []
		if InputMap.has_action(local):
			for evento in InputMap.action_get_events(local):
				if evento is InputEventJoypadButton:
					var nomes: Dictionary = {0:"A / Cruz",1:"B / Círculo",2:"X / Quadrado",3:"Y / Triângulo",4:"Select / Back",6:"Start",9:"LB / L1",10:"RB / R1",11:"direcional cima",12:"direcional baixo",13:"direcional esquerda",14:"direcional direita"}
					var texto: String = nomes.get(evento.button_index, "botão %d" % evento.button_index)
					if not controle.has(texto): controle.append(texto)
				elif evento is InputEventJoypadMotion:
					var texto: String = "analógico esquerdo" if evento.axis in [0,1] else ("LT / L2" if evento.axis == 4 else ("RT / R2" if evento.axis == 5 else "eixo %d" % evento.axis))
					if not controle.has(texto): controle.append(texto)
				elif evento is InputEventKey:
					teclado.append(OS.get_keycode_string(evento.physical_keycode if evento.physical_keycode != 0 else evento.keycode))
				elif evento is InputEventMouseButton: teclado.append("mouse %d" % evento.button_index)
		resultado[acao] = {"controle": ", ".join(controle), "teclado": ", ".join(teclado)}
	return resultado

static func objetivo(c: Dictionary) -> String:
	var p: Dictionary = c.progresso
	var f: Array = c.get("ferramentas_equipe", c.ferramentas)
	match String(c.arquivo):
		"cena1": return "Entre no campus pela passagem da recepção e acompanhe a apresentação."
		"cena_2":
			if not p.get("explosao_cena2_concluida", false): return "Acompanhe o coordenador e a apresentação. Avance as falas pelo comando de interação."
			if not c.stella_apresentada or not c.chave_enfermaria: return "Fale com a Stella, perto dos estandes, para receber a chave da enfermaria e a lanterna. Quem inicia a conversa recebe o equipamento."
			if p.get("chave_lula", false) and p.get("energia_corredor_cena_2", false): return "Você já tem a chave da Lula e a energia do corredor está ligada. Interaja com a porta dos chefes de TI; depois de liberar a passagem, interaja novamente para entrar."
			if p.get("lula_derrotada", false) and not p.get("chave_lula", false): return "Volte à arena da Lula e recolha a chave que ficou no chão."
			if not c.enfermaria_verificada: return "Explore a enfermagem e procure o notebook e o alicate. Depois volte à Stella. Cada ferramenta pertence ao jogador que a recolheu."
			if p.get("fusivel_corredor_cena_2", false): return "Leve o fusível ao quadro deste corredor. Quem recolheu o fusível deve interagir com o quadro para instalar."
			if not p.get("energia_corredor_cena_2", false): return "Explore o setor de TI, procure o fusível e leve-o ao quadro do corredor da Stella. Use o alicate nas grades e o notebook nas fechaduras eletrônicas."
			return "A energia do corredor está ligada. Procure a passagem para a arena da Lula."
		"salaenfermagem", "sala_2enfermagem":
			if not p.get("energia_enfermagem_2", false):
				if p.get("fusivel_enfermagem_2", false): return "O fusível foi recolhido. O jogador que o carrega deve se aproximar do quadro e interagir para ligar a energia."
				return "Explore a enfermagem com cuidado. Na sala escura, procure o fusível perto do quadro elétrico e interaja para recolher."
			if not f.has("notebook") or not f.has("alicate"): return "Procure o notebook e o alicate na enfermagem. No cooperativo, os itens podem estar com jogadores diferentes. Depois conversem com a Stella."
			return "Você já recolheu as ferramentas. Volte à Stella e depois use o rádio para receber orientações sobre a saída pelo setor de TI."
		"corredor1": return "Explore as portas de TI. O notebook abre o minigame das fechaduras eletrônicas; o alicate abre grades. A lanterna UV pode ser recolhida aqui e afasta zumbis enquanto estiver ligada e com bateria."
		"salati":
			return "Escolha um taser ou uma arma de choque e recolha usando a interação. Cada jogador equipa uma arma, que consome a bateria da lanterna."
		"salati_2": return "Esta sala contém infectados e o fusível do corredor. Mantenha uma rota de fuga, procure o fusível e leve-o ao quadro perto da Stella."
		"final":
			if p.get("lula_derrotada", false): return "A Lula foi derrotada. Recolha a chave no chão e saia pela porta para continuar a campanha."
			if int(c.chefes.get("tentaculos", 1)) == 0: return "Todos os tentáculos foram destruídos. Posicione a garra sobre o alvo da Lula e acione o botão para aplicar o golpe final."
			return "Use o painel para posicionar a garra sobre um tentáculo exposto e parado. Depois acione o botão de descida. Só o buraco vazio não pode ser destruído; choque apenas recolhe o tentáculo temporariamente."
		"final_ti":
			if c.chefes.get("zelador_morto", false): return "O Zelador já foi derrotado. Se o Professor.exe ainda estiver ligado, desligue o quadro elétrico para concluir a batalha."
			return "Atraia o Zelador para uma poça de água e dê choque enquanto ele estiver sobre ela: a sobrecarga reduz sua vida. Desligar o quadro para o Professor.exe, mas também apaga as luzes. Use a estação de recarga para recuperar bateria."
	return "Explore os objetos próximos e use a interação. Se uma porta estiver bloqueada, confira os requisitos de chave, energia, alicate ou notebook."
