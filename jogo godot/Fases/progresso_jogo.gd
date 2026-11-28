extends Node

var possui_lanterna: bool = false
var possui_chave_enfermaria: bool = false
var stella_apresentada: bool = false
var enfermaria_verificada: bool = false

# Compatibilidade com scripts antigos que consultam o P1.
var estado_player: Dictionary = {}
var estados_jogadores: Dictionary = {}
var checkpoint: Dictionary = {}
var restaurando_checkpoint: bool = false
var reinicio_em_andamento: bool = false
var player_acompanhado: CharacterBody2D
var jogadores_acompanhados: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_delta: float) -> void:
	if restaurando_checkpoint or reinicio_em_andamento or SessaoJogo.carregando:
		return
	for jogador in jogadores_acompanhados.values():
		if is_instance_valid(jogador) and jogador.is_inside_tree():
			salvar_estado_player(jogador)

func reiniciar() -> void:
	# Permanece bloqueado até uma nova partida começar no menu.
	# Os _exit_tree dos players antigos não podem recriar o save.
	reinicio_em_andamento = true
	for jogador in jogadores_acompanhados.values():
		if is_instance_valid(jogador):
			jogador.set("inicializado", false)
	player_acompanhado = null
	jogadores_acompanhados.clear()
	possui_lanterna = false
	possui_chave_enfermaria = false
	stella_apresentada = false
	enfermaria_verificada = false
	estado_player.clear()
	estados_jogadores.clear()
	checkpoint.clear()
	restaurando_checkpoint = false
	for chave in get_meta_list():
		remove_meta(chave)
	InventarioJogo.reiniciar()

func iniciar_nova_partida() -> void:
	reiniciar()
	reinicio_em_andamento = false

func id_player(jogador: CharacterBody2D) -> StringName:
	return StringName("jogador_%d" % int(jogador.get("numero_jogador")))

func acompanhar_player(jogador: CharacterBody2D) -> void:
	if not is_instance_valid(jogador) or reinicio_em_andamento:
		return
	jogadores_acompanhados[id_player(jogador)] = jogador
	if int(jogador.get("numero_jogador")) == 1:
		player_acompanhado = jogador
	var chamada: Callable = ao_player_sair_da_arvore.bind(jogador)
	if not jogador.tree_exiting.is_connected(chamada):
		jogador.tree_exiting.connect(chamada)

func ao_player_sair_da_arvore(jogador: CharacterBody2D) -> void:
	if not is_instance_valid(jogador):
		return
	salvar_estado_player(jogador)
	var id: StringName = id_player(jogador)
	if jogadores_acompanhados.get(id) == jogador:
		jogadores_acompanhados.erase(id)
	if player_acompanhado == jogador:
		player_acompanhado = null

func capturar_estado_player(jogador: CharacterBody2D) -> Dictionary:
	var dados: Dictionary = estados_jogadores.get(id_player(jogador), {}).duplicate(true)
	for par in [["vida", "vida_atual"], ["stamina", "stamina_atual"],
		["stamina_esgotada", "stamina_esgotada"], ["espera_stamina", "tempo_espera_recuperacao"]]:
		dados[par[0]] = jogador.get(par[1])
	var lanterna: Node = jogador.get_node_or_null("Lanterna")
	if is_instance_valid(lanterna) and lanterna.get("bateria_atual") != null:
		dados["bateria"] = float(lanterna.get("bateria_atual"))
	return dados

func salvar_estado_player(jogador: CharacterBody2D) -> void:
	if restaurando_checkpoint or reinicio_em_andamento or SessaoJogo.carregando:
		return
	if not is_instance_valid(jogador) or jogador.get("morto") == true:
		return
	var dados: Dictionary = capturar_estado_player(jogador)
	estados_jogadores[id_player(jogador)] = dados
	if int(jogador.get("numero_jogador")) == 1:
		estado_player = dados.duplicate(true)

func salvar_todos() -> void:
	for jogador in jogadores_acompanhados.values():
		if is_instance_valid(jogador):
			salvar_estado_player(jogador)

func aplicar_estado_player(jogador: CharacterBody2D) -> void:
	if not is_instance_valid(jogador) or reinicio_em_andamento:
		return
	var dados: Dictionary = estados_jogadores.get(id_player(jogador), {})
	if dados.is_empty() and int(jogador.get("numero_jogador")) == 1:
		dados = estado_player
	if not dados.is_empty():
		jogador.set("vida_atual", clampi(int(dados.get("vida", 3)), 1, int(jogador.get("vida_maxima"))))
		jogador.set("stamina_atual", clampf(float(dados.get("stamina", 100)), 0.0, float(jogador.get("stamina_maxima"))))
		jogador.set("stamina_esgotada", bool(dados.get("stamina_esgotada", false)))
		jogador.set("tempo_espera_recuperacao", float(dados.get("espera_stamina", 0.0)))
		aplicar_bateria(jogador)
		jogador.emit_signal("vida_alterada", int(jogador.get("vida_atual")))
	acompanhar_player(jogador)

func aplicar_bateria(jogador: CharacterBody2D) -> void:
	var dados: Dictionary = estados_jogadores.get(id_player(jogador), {})
	if dados.is_empty() and int(jogador.get("numero_jogador")) == 1:
		dados = estado_player
	var lanterna: Node = jogador.get_node_or_null("Lanterna")
	if is_instance_valid(lanterna) and dados.has("bateria"):
		lanterna.set("bateria_atual", clampf(float(dados["bateria"]), 0.0, float(lanterna.get("bateria_maxima"))))
		lanterna.call("atualizar_indicador_bateria")

func registrar_checkpoint(jogador: CharacterBody2D) -> void:
	if SessaoJogo.carregando: return
	if reinicio_em_andamento:
		return
	var cena: Node = get_tree().current_scene
	if not is_instance_valid(cena) or not is_instance_valid(jogador):
		return
	aplicar_estado_player(jogador)
	if restaurando_checkpoint:
		restaurando_checkpoint = false
		return
	salvar_todos()
	var metadados: Dictionary = {}
	for chave in get_meta_list():
		if chave != &"chegada_pendente":
			metadados[chave] = get_meta(chave)
	checkpoint = {
		"cena": cena.scene_file_path,
		"posicao": jogador.global_position,
		"direcao": jogador.get("ultima_direcao"),
		"player": estado_player.duplicate(true),
		"players": estados_jogadores.duplicate(true),
		"progresso": {"possui_lanterna": possui_lanterna,
			"possui_chave_enfermaria": possui_chave_enfermaria,
			"stella_apresentada": stella_apresentada,
			"enfermaria_verificada": enfermaria_verificada},
		"metadados": metadados.duplicate(true),
		"ferramentas": InventarioJogo.ferramentas_por_jogador.duplicate(true),
		"armas": InventarioJogo.armas_por_jogador.duplicate(true),
		"objetos_recolhidos": InventarioJogo.objetos_recolhidos.duplicate(true),
		"mundo": SessaoJogo.mundo_para_checkpoint(cena),
		"salas": SessaoJogo.salas_persistentes.duplicate(true)
	}

func restaurar_apos_morte() -> void:
	if reinicio_em_andamento or restaurando_checkpoint:
		return
	if checkpoint.is_empty():
		push_error("Checkpoint: adicione ChegadaSala nesta cena.")
		return
	SessaoJogo.preparar_retorno_checkpoint(checkpoint)
	restaurando_checkpoint = true
	player_acompanhado = null
	jogadores_acompanhados.clear()
	var progresso: Dictionary = checkpoint.get("progresso", {})
	possui_lanterna = bool(progresso.get("possui_lanterna", false))
	possui_chave_enfermaria = bool(progresso.get("possui_chave_enfermaria", false))
	stella_apresentada = bool(progresso.get("stella_apresentada", false))
	enfermaria_verificada = bool(progresso.get("enfermaria_verificada", false))
	for chave in get_meta_list():
		remove_meta(chave)
	var metadados: Dictionary = checkpoint.get("metadados", {}).duplicate(true)
	for chave in metadados:
		set_meta(chave, metadados[chave])
	estado_player = checkpoint.get("player", {}).duplicate(true)
	estados_jogadores = checkpoint.get("players", {}).duplicate(true)
	InventarioJogo.ferramentas_por_jogador = checkpoint.get("ferramentas", {}).duplicate(true)
	InventarioJogo.armas_por_jogador = checkpoint.get("armas", {}).duplicate(true)
	InventarioJogo.objetos_recolhidos = checkpoint.get("objetos_recolhidos", {}).duplicate(true)
	call_deferred("recarregar_checkpoint")

func recarregar_checkpoint() -> void:
	if reinicio_em_andamento:
		return
	var caminho: String = String(checkpoint.get("cena", ""))
	if caminho.is_empty():
		restaurando_checkpoint = false
		return
	var erro: Error = get_tree().change_scene_to_file(caminho)
	if erro != OK:
		restaurando_checkpoint = false
		push_error("Checkpoint: erro ao carregar a sala: " + str(erro))
