extends Node
## Save em disco, opções e sequência independente de chefes.
@export_file("*.tscn") var cena_menu: String = "res://Fases/cena1.tscn"
@export var sequencia_chefes: Array[String] = ["res://Fases/final.tscn", "res://Cenas/final_ti.tscn"]
var diretorio_save: String = "user://"
var modo_chefes: bool = false
var indice_chefe: int = 0
var em_jogo: bool = false
var carregando: bool = false
var retornando_menu: bool = false
var opcoes_abertas: bool = false
var painel_opcoes: CanvasLayer
var cena_observada: Node
var espera_autosave: float = -1.0
var intervalo_autosave: float = 0.0
var dados_pendentes: Dictionary = {}
var ultimo_modo: bool = false
var ignorar_abertura: bool = false
var transicionando_chefe: bool = false
var ultimo_erro: String = ""
var salas_persistentes: Dictionary = {}
var restauro_sala_pendente: bool = false
var retorno_checkpoint_pendente: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load("user://opcoes.cfg") == OK:
		ultimo_modo = bool(config.get_value("partida", "ultimo_modo_chefes", false))
	if not InputMap.has_action("voltar_menu"):
		InputMap.add_action("voltar_menu")
		var tecla := InputEventKey.new()
		tecla.physical_keycode = KEY_ESCAPE
		InputMap.action_add_event("voltar_menu", tecla)
		var botao := InputEventJoypadButton.new()
		botao.device = -1
		botao.button_index = JOY_BUTTON_START
		InputMap.action_add_event("voltar_menu", botao)
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(fechar_jogo)

func caminho_save(chefes: bool) -> String:
	return diretorio_save.path_join("chefes.json" if chefes else "campanha.json")

func codificar(valor: Variant) -> Variant:
	if valor is Vector2:
		return {"__tipo": "Vector2", "x": valor.x, "y": valor.y}
	if valor is Vector2i:
		return {"__tipo": "Vector2i", "x": valor.x, "y": valor.y}
	if valor is Color:
		return {"__tipo": "Color", "valor": valor.to_html()}
	if valor is Resource:
		return {"__tipo": "Resource", "caminho": valor.resource_path}
	if valor is Dictionary:
		var resultado: Dictionary = {}
		for chave in valor:
			resultado[String(chave)] = codificar(valor[chave])
		return resultado
	if valor is Array or valor is PackedStringArray:
		var resultado: Array = []
		for item in valor:
			resultado.append(codificar(item))
		return resultado
	if valor is StringName:
		return String(valor)
	return valor

func decodificar(valor: Variant) -> Variant:
	if valor is Dictionary:
		match valor.get("__tipo", ""):
			"Vector2": return Vector2(float(valor.x), float(valor.y))
			"Vector2i": return Vector2i(int(valor.x), int(valor.y))
			"Color": return Color.html(String(valor.valor))
			"Resource":
				var caminho: String = String(valor.get("caminho", ""))
				return load(caminho) if caminho.begins_with("res://") and ResourceLoader.exists(caminho) else null
		var resultado: Dictionary = {}
		for chave in valor:
			resultado[chave] = decodificar(valor[chave])
		return resultado
	if valor is Array:
		var resultado: Array = []
		for item in valor:
			resultado.append(decodificar(item))
		return resultado
	return valor

func ler_save(chefes: bool) -> Dictionary:
	for caminho in [caminho_save(chefes), caminho_save(chefes) + ".bak"]:
		if not FileAccess.file_exists(caminho): continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(caminho)) != OK: continue
		var dados: Variant = json.data
		if not dados is Dictionary or int(dados.get("versao", 0)) != 1: continue
		var cena: String = String(dados.get("cena", ""))
		if not cena.begins_with("res://") or not ResourceLoader.exists(cena): continue
		var pronto: Variant = decodificar(dados)
		if not pronto.get("jogadores", {}) is Dictionary or pronto.get("jogadores", {}).is_empty(): continue
		if not pronto.get("progresso", {}) is Dictionary: continue
		return pronto
	return {}

func possui_save(chefes: bool) -> bool:
	return not ler_save(chefes).is_empty()

func jogadores_atuais() -> Array[CharacterBody2D]:
	var resultado: Array[CharacterBody2D] = []
	var cena: Node = get_tree().current_scene
	for item in get_tree().get_nodes_in_group("player"):
		if item is CharacterBody2D and is_instance_valid(cena) and cena.is_ancestor_of(item):
			resultado.append(item)
	return resultado

func capturar_progresso() -> Dictionary:
	var meta: Dictionary = {}
	for chave in ProgressoJogo.get_meta_list():
		if chave != &"chegada_pendente": meta[String(chave)] = ProgressoJogo.get_meta(chave)
	return {
		"possui_lanterna": ProgressoJogo.possui_lanterna,
		"possui_chave_enfermaria": ProgressoJogo.possui_chave_enfermaria,
		"stella_apresentada": ProgressoJogo.stella_apresentada,
		"enfermaria_verificada": ProgressoJogo.enfermaria_verificada,
		"estados": ProgressoJogo.estados_jogadores.duplicate(true),
		"metadados": meta,
		"checkpoint": ProgressoJogo.checkpoint.duplicate(true),
		"ferramentas": InventarioJogo.ferramentas_por_jogador.duplicate(true),
		"armas": InventarioJogo.armas_por_jogador.duplicate(true),
		"objetos": InventarioJogo.objetos_recolhidos.duplicate(true)
	}

func aplicar_progresso(dados: Dictionary) -> void:
	retorno_checkpoint_pendente = false
	ProgressoJogo.reinicio_em_andamento = false
	ProgressoJogo.restaurando_checkpoint = false
	ProgressoJogo.jogadores_acompanhados.clear()
	ProgressoJogo.player_acompanhado = null
	for chave in ["possui_lanterna", "possui_chave_enfermaria", "stella_apresentada", "enfermaria_verificada"]:
		ProgressoJogo.set(chave, bool(dados.get(chave, false)))
	for chave in ProgressoJogo.get_meta_list(): ProgressoJogo.remove_meta(chave)
	var meta: Dictionary = dados.get("metadados", {})
	for chave in meta: ProgressoJogo.set_meta(StringName(chave), meta[chave])
	ProgressoJogo.estados_jogadores = dados.get("estados", {}).duplicate(true)
	ProgressoJogo.estado_player = ProgressoJogo.estados_jogadores.get("jogador_1", {}).duplicate(true)
	ProgressoJogo.checkpoint = dados.get("checkpoint", {}).duplicate(true)
	InventarioJogo.ferramentas_por_jogador = dados.get("ferramentas", {}).duplicate(true)
	InventarioJogo.armas_por_jogador = dados.get("armas", {}).duplicate(true)
	InventarioJogo.objetos_recolhidos = dados.get("objetos", {}).duplicate(true)

func salvar_partida() -> bool:
	ultimo_erro = ""
	if not em_jogo or carregando or retornando_menu or ProgressoJogo.restaurando_checkpoint:
		return false
	var cena: Node = get_tree().current_scene
	if not is_instance_valid(cena): return false
	var lista := jogadores_atuais()
	if lista.is_empty(): return false
	for jogador in lista:
		if jogador.get("morto") == true: return false
	ProgressoJogo.salvar_todos()
	var jogadores: Dictionary = {}
	for jogador in lista:
		jogadores[String(Cooperativo.id_jogador(jogador))] = {
			"posicao": jogador.global_position, "direcao": jogador.get("ultima_direcao")}
	# Durante uma conversa/cutscene, retomamos no checkpoint seguro da sala.
	registrar_saida()
	var seguro: bool = false
	for jogador in lista:
		if not jogador.is_physics_processing() and not jogador.get_meta(&"operando_guindaste", false): seguro = true
	var dados: Dictionary = {"versao": 1, "cena": cena.scene_file_path,
		"cooperativo": Cooperativo.ativo, "modo_chefes": modo_chefes,
		"indice_chefe": indice_chefe, "jogadores": jogadores,
		"progresso": capturar_progresso(), "mundo": capturar_mundo(cena),
		"salas": salas_persistentes.duplicate(true),
		"retomada_segura": seguro, "data": Time.get_datetime_string_from_system()}
	if seguro and not ProgressoJogo.checkpoint.is_empty():
		# Mantém itens e progresso atuais, mas evita nascer preso numa animação.
		var cp: Dictionary = ProgressoJogo.checkpoint
		if cp.get("cena", "") == cena.scene_file_path:
			jogadores["jogador_1"]["posicao"] = cp.get("posicao", lista[0].global_position)
			if jogadores.has("jogador_2"):
				jogadores["jogador_2"]["posicao"] = jogadores["jogador_1"]["posicao"] + Vector2(24, 0)
	DirAccess.make_dir_recursive_absolute(diretorio_save)
	var caminho: String = caminho_save(modo_chefes)
	var arquivo := FileAccess.open(caminho + ".tmp", FileAccess.WRITE)
	if arquivo == null:
		ultimo_erro = "Não foi possível gravar a partida. Erro: %s" % FileAccess.get_open_error()
		return false
	arquivo.store_string(JSON.stringify(codificar(dados), "\t"))
	arquivo.flush()
	arquivo.close()
	if FileAccess.file_exists(caminho):
		DirAccess.copy_absolute(caminho, caminho + ".bak")
	var erro: Error = DirAccess.rename_absolute(caminho + ".tmp", caminho)
	if erro != OK:
		ultimo_erro = "Não foi possível concluir o save. Erro: %s" % erro
		return false
	ultimo_modo = modo_chefes
	var config := ConfigFile.new()
	config.load("user://opcoes.cfg")
	config.set_value("partida", "ultimo_modo_chefes", ultimo_modo)
	config.save("user://opcoes.cfg")
	return true

func continuar_partida(escolha: Variant = null, som: AudioStream = null) -> bool:
	var chefes: bool = ultimo_modo if escolha == null else bool(escolha)
	if escolha == null and not possui_save(chefes) and possui_save(not chefes): chefes = not chefes
	var dados: Dictionary = ler_save(chefes)
	if dados.is_empty():
		avisar("Ainda não existe uma partida salva nesse modo.")
		return false
	if not Cooperativo.definir_modo(bool(dados.get("cooperativo", false))): return false
	carregando = true
	retornando_menu = false
	em_jogo = true
	modo_chefes = bool(dados.get("modo_chefes", false))
	indice_chefe = int(dados.get("indice_chefe", 0))
	dados_pendentes = dados
	salas_persistentes = dados.get("salas", {}).duplicate(true)
	ignorar_abertura = not bool(dados.get("retomada_segura", false))
	aplicar_progresso(dados.get("progresso", {}))
	AudioJogo.tocar(&"continuar", som)
	call_deferred("trocar_para_save")
	return true

func trocar_para_save() -> void:
	var erro: Error = get_tree().change_scene_to_file(String(dados_pendentes["cena"]))
	if erro != OK:
		carregando = false
		em_jogo = false
		avisar("Não foi possível abrir a sala salva: %s" % erro)
		return
	await get_tree().scene_changed
	# O cooperativo cria o P2 alguns frames depois da cena.
	for i in range(12): await get_tree().process_frame
	var cena: Node = get_tree().current_scene
	for jogador in jogadores_atuais():
		var id: String = String(Cooperativo.id_jogador(jogador))
		var estado: Dictionary = dados_pendentes.get("jogadores", {}).get(id, {})
		if not estado.is_empty():
			jogador.global_position = estado["posicao"]
			jogador.set("ultima_direcao", estado.get("direcao", Vector2.DOWN))
			jogador.velocity = Vector2.ZERO
			jogador.set("proximo_dano_permitido", Time.get_ticks_msec() + 2000)
			ProgressoJogo.aplicar_estado_player(jogador)
			jogador.call("animacao_parado")
	restaurar_mundo(cena, dados_pendentes.get("mundo", {}))
	carregando = false
	ignorar_abertura = false
	dados_pendentes.clear()
	var camera: Camera2D = get_viewport().get_camera_2d()
	if is_instance_valid(camera): camera.reset_smoothing()
	AudioJogo.musica_para_cena(cena.scene_file_path)
	espera_autosave = 1.0

func iniciar_campanha(som: AudioStream = null) -> void:
	retorno_checkpoint_pendente = false
	salas_persistentes.clear()
	modo_chefes = false
	indice_chefe = 0
	apagar_save(false)
	em_jogo = true
	retornando_menu = false
	espera_autosave = 0.7
	AudioJogo.tocar(&"iniciar", som)
	AudioJogo.musica_para_cena(get_tree().current_scene.scene_file_path)

func iniciar_chefes(coop: bool) -> void:
	retorno_checkpoint_pendente = false
	if not Cooperativo.definir_modo(coop): return
	fechar_opcoes()
	modo_chefes = true
	salas_persistentes.clear()
	indice_chefe = 0
	apagar_save(true)
	ProgressoJogo.iniciar_nova_partida()
	em_jogo = true
	retornando_menu = false
	carregando = true
	preparar_equipamentos()
	AudioJogo.tocar(&"iniciar")
	get_tree().change_scene_to_file(sequencia_chefes[0])
	await get_tree().scene_changed
	for i in range(12): await get_tree().process_frame
	carregando = false
	garantir_checkpoint()
	AudioJogo.musica_para_cena(sequencia_chefes[0])
	espera_autosave = 0.8

func preparar_equipamentos() -> void:
	ProgressoJogo.stella_apresentada = true
	for numero in [1, 2]:
		if numero == 2 and not Cooperativo.ativo: continue
		var id := StringName("jogador_%d" % numero)
		InventarioJogo.armas_por_jogador[id] = {"tipo": "taser", "id_objeto": "arena_" + String(id), "visual": {}}
		ProgressoJogo.set_meta(&"lanterna_posse_jogador_2" if numero == 2 else &"lanterna_posse", true)
		ProgressoJogo.estados_jogadores[id] = {"vida": 3, "stamina": 100.0, "bateria": 100.0}
	ProgressoJogo.possui_lanterna = true
	ProgressoJogo.estado_player = ProgressoJogo.estados_jogadores.get(&"jogador_1", {}).duplicate(true)

func avancar_chefe() -> void:
	if not modo_chefes or transicionando_chefe: return
	transicionando_chefe = true
	AudioJogo.tocar(&"vitoria")
	await get_tree().create_timer(1.2).timeout
	indice_chefe += 1
	if indice_chefe < sequencia_chefes.size():
		carregando = true
		preparar_equipamentos()
		get_tree().change_scene_to_file(sequencia_chefes[indice_chefe])
		await get_tree().scene_changed
		for i in range(12): await get_tree().process_frame
		carregando = false
		garantir_checkpoint()
		AudioJogo.musica_para_cena(sequencia_chefes[indice_chefe])
		espera_autosave = 0.8
	transicionando_chefe = false

func apagar_save(chefes: bool) -> void:
	for sufixo in ["", ".bak", ".tmp"]:
		var caminho: String = caminho_save(chefes) + sufixo
		if FileAccess.file_exists(caminho): DirAccess.remove_absolute(caminho)

func tem_proximo_chefe() -> bool:
	return modo_chefes and indice_chefe + 1 < sequencia_chefes.size()

func concluir_partida() -> void:
	apagar_save(modo_chefes)
	em_jogo = false

func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_action_pressed("voltar_menu"): return
	if opcoes_abertas:
		fechar_opcoes()
	elif em_jogo and not retornando_menu and not carregando:
		voltar_ao_menu.call_deferred()
	get_viewport().set_input_as_handled()

func voltar_ao_menu() -> void:
	if retornando_menu or not em_jogo: return
	if not salvar_partida():
		if not ultimo_erro.is_empty():
			avisar(ultimo_erro)
			return
		# Em morte/transição, mantém o último autosave válido.
		if not possui_save(modo_chefes):
			avisar("Aguarde o personagem retornar ao checkpoint antes de sair.")
			return
	retornando_menu = true
	em_jogo = false
	ProgressoJogo.reiniciar()
	Cooperativo.encerrar_partida()
	get_tree().paused = false
	AudioJogo.tocar(&"menu_confirmar")
	get_tree().change_scene_to_file(cena_menu)

func fechar_jogo() -> void:
	if em_jogo: salvar_partida()
	AudioJogo.parar_tudo()
	await get_tree().create_timer(0.12, true).timeout
	get_tree().quit()

func _process(delta: float) -> void:
	var cena: Node = get_tree().current_scene
	if cena != cena_observada and is_instance_valid(cena):
		cena_observada = cena
		if cena.get("menu_aberto") == true and not carregando:
			em_jogo = false
			retornando_menu = false
			AudioJogo.musica(&"musica_menu")
		elif not carregando:
			if cena.scene_file_path != cena_menu: em_jogo = true
			restauro_sala_pendente = true
			if retorno_checkpoint_pendente:
				retorno_checkpoint_pendente = false
				restauro_sala_pendente = false
				restaurar_mundo(cena, salas_persistentes.get(cena.scene_file_path, {}))
			espera_autosave = 0.8
			if em_jogo: AudioJogo.musica_para_cena(cena.scene_file_path)
	if not em_jogo or carregando or retornando_menu or get_tree().paused: return
	intervalo_autosave += delta
	if espera_autosave >= 0.0:
		espera_autosave -= delta
		if espera_autosave <= 0.0:
			espera_autosave = -1.0
			if restauro_sala_pendente:
				restauro_sala_pendente = false
				restaurar_mundo(cena, salas_persistentes.get(cena.scene_file_path, {}))
			garantir_checkpoint()
			salvar_partida()
	if intervalo_autosave >= 10.0:
		intervalo_autosave = 0.0
		salvar_partida()

func garantir_checkpoint() -> void:
	var lista := jogadores_atuais()
	if lista.is_empty(): return
	var cena: Node = get_tree().current_scene
	if ProgressoJogo.checkpoint.get("cena", "") != cena.scene_file_path:
		ProgressoJogo.registrar_checkpoint(lista[0])

func capturar_mundo(cena: Node) -> Dictionary:
	var mundo: Dictionary = {}
	for no in cena.find_children("*", "", true, false):
		if no.get_script() == null: continue
		var script: String = no.get_script().resource_path
		var dados: Dictionary = {}
		if script.ends_with("zelador.gd"):
			for chave in ["vida", "morto", "tempo_luta"]:
				if no.get(chave) != null: dados[chave] = no.get(chave)
		elif script.ends_with("lula_boss.gd"):
			dados["tempo_batalha"] = no.get("tempo_batalha")
			dados["tempo_tinta"] = no.get("tempo_tinta")
		elif script.ends_with("interacaobb.gd"):
			var estado: int = int(no.get("estado"))
			# Animações de beber são retomadas no estado estável anterior.
			dados["estado"] = 0 if estado == 1 else (2 if estado == 3 else estado)
		elif script.ends_with("controle_tentaculos.gd"):
			var posicoes: Array = []
			for item in no.get("tentaculos"):
				if is_instance_valid(item): posicoes.append(item.global_position)
			dados["sobreviventes"] = posicoes
		if not dados.is_empty(): mundo[String(cena.get_path_to(no))] = dados
	return mundo

func restaurar_mundo(cena: Node, mundo: Dictionary) -> void:
	for caminho in mundo:
		var no: Node = cena.get_node_or_null(NodePath(caminho))
		if not is_instance_valid(no): continue
		var dados: Dictionary = mundo[caminho]
		if dados.has("sobreviventes"):
			var manter: Array[Node2D] = []
			for item in no.get("tentaculos"):
				var existe: bool = false
				for ponto in dados["sobreviventes"]:
					if item.global_position.distance_to(ponto) < 1.0: existe = true
				if existe: manter.append(item)
				else: item.queue_free()
			no.set("tentaculos", manter)
			no.set("restantes", manter.size())
			no.emit_signal("quantidade_alterada", manter.size())
		else:
			for chave in dados: no.set(chave, dados[chave])
			if no.has_method("mostrar_quadro") and dados.has("estado"):
				no.call("mostrar_quadro", 0 if dados["estado"] == 0 else (9 if dados["estado"] == 2 else 16))
			if no.has_signal("vida_chefe_alterada") and dados.has("vida"):
				no.emit_signal("vida_chefe_alterada", int(dados["vida"]), int(no.get("sobrecargas_para_derrotar")))
			if dados.get("morto", false):
				no.hide()
				no.set_physics_process(false)
				no.set("collision_layer", 0)

func avisar(texto: String) -> void:
	var dialogo := AcceptDialog.new()
	dialogo.title = "Campus Zone"
	dialogo.dialog_text = texto
	add_child(dialogo)
	dialogo.confirmed.connect(dialogo.queue_free)
	dialogo.canceled.connect(dialogo.queue_free)
	dialogo.popup_centered()

func abrir_opcoes() -> void:
	if opcoes_abertas: return
	opcoes_abertas = true
	painel_opcoes = CanvasLayer.new()
	painel_opcoes.layer = 250
	add_child(painel_opcoes)
	var fundo := ColorRect.new()
	fundo.color = Color(0.025, 0.035, 0.055, 0.97)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painel_opcoes.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	painel_opcoes.add_child(centro)
	var lista := VBoxContainer.new()
	lista.custom_minimum_size = Vector2(410, 0)
	lista.add_theme_constant_override("separation", 14)
	centro.add_child(lista)
	var titulo := Label.new()
	titulo.text = "OPÇÕES"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 28)
	lista.add_child(titulo)
	for info in [["Silenciar música", "Musica"], ["Silenciar efeitos", "Efeitos"]]:
		var caixa := CheckBox.new()
		caixa.text = info[0]
		caixa.button_pressed = AudioJogo.esta_mutado(info[1])
		caixa.toggled.connect(func(valor: bool) -> void: AudioJogo.mutar(info[1], valor))
		lista.add_child(caixa)
	botao_opcao(lista, "Só chefes — solo", iniciar_chefes.bind(false))
	botao_opcao(lista, "Só chefes — cooperativo", iniciar_chefes.bind(true))
	botao_opcao(lista, "Continuar campanha", func() -> void:
		if continuar_partida(false): fechar_opcoes())
	botao_opcao(lista, "Continuar só chefes", func() -> void:
		if continuar_partida(true): fechar_opcoes())
	botao_opcao(lista, "Voltar", fechar_opcoes)
	var dica := Label.new()
	dica.text = "Durante o jogo: Start / Esc salva e volta ao menu."
	dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lista.add_child(dica)
	lista.get_child(1).grab_focus()

func botao_opcao(lista: VBoxContainer, texto: String, acao: Callable) -> void:
	var botao := Button.new()
	botao.text = texto
	botao.custom_minimum_size.y = 42
	botao.pressed.connect(func() -> void:
		AudioJogo.tocar(&"menu_confirmar")
		acao.call())
	botao.focus_entered.connect(func() -> void: AudioJogo.tocar(&"menu_mover"))
	lista.add_child(botao)

func fechar_opcoes() -> void:
	opcoes_abertas = false
	if is_instance_valid(painel_opcoes): painel_opcoes.queue_free()

func registrar_saida() -> void:
	if carregando or retornando_menu or not em_jogo: return
	var cena: Node = get_tree().current_scene
	if is_instance_valid(cena): salas_persistentes[cena.scene_file_path] = capturar_mundo(cena)

func pode_usar_porta() -> bool:
	if modo_chefes: return false
	var cena: Node = get_tree().current_scene
	if is_instance_valid(cena) and cena.scene_file_path == "res://Fases/final.tscn":
		return ProgressoJogo.get_meta(&"lula_derrotada", false) == true
	return true

func mundo_para_checkpoint(cena: Node) -> Dictionary:
	# Na chegada, o cache da sala ainda pode estar aguardando aplicação.
	if (restauro_sala_pendente or cena != cena_observada) and salas_persistentes.has(cena.scene_file_path):
		return salas_persistentes[cena.scene_file_path].duplicate(true)
	return capturar_mundo(cena)

func preparar_retorno_checkpoint(dados: Dictionary) -> void:
	# Autosave/Start representa a situação atual; nunca é a origem da morte.
	salas_persistentes = dados.get("salas", {}).duplicate(true)
	var caminho: String = String(dados.get("cena", ""))
	if dados.has("mundo"):
		salas_persistentes[caminho] = dados["mundo"].duplicate(true)
	else:
		# Saves anteriores não tinham um retrato físico do checkpoint.
		# A sala deve nascer no padrão, sem recuperar o combate do autosave.
		salas_persistentes.erase(caminho)
	retorno_checkpoint_pendente = true
	restauro_sala_pendente = true
	intervalo_autosave = 0.0

