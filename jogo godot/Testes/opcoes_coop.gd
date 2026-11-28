extends SceneTree
var erros: int = 0
func _initialize() -> void: call_deferred("executar")
func conferir(valor: bool, texto: String) -> void:
	if valor: print("PASSOU: ", texto)
	else:
		erros += 1
		push_error("FALHOU: " + texto)
func esperar(frames: int) -> void:
	for i in range(frames): await process_frame
func executar() -> void:
	var sessao: Node = root.get_node("SessaoJogo")
	var audio: Node = root.get_node("AudioJogo")
	var progresso: Node = root.get_node("ProgressoJogo")
	var coop: Node = root.get_node("Cooperativo")
	sessao.diretorio_save = "user://teste_opcoes_coop/"
	change_scene_to_file("res://Fases/cena1.tscn")
	await esperar(10)
	sessao.abrir_opcoes()
	await esperar(4)
	var lista: VBoxContainer = sessao.painel_opcoes.get_child(1).get_child(0)
	conferir(lista.get_global_rect().end.y <= root.get_visible_rect().size.y, "Opções cabem na tela")
	var music: CheckBox = lista.get_child(1)
	var efeitos: CheckBox = lista.get_child(2)
	var music_antes: bool = audio.esta_mutado("Musica")
	var efeitos_antes: bool = audio.esta_mutado("Efeitos")
	music.button_pressed = not music_antes
	conferir(audio.esta_mutado("Musica") != music_antes and audio.esta_mutado("Efeitos") == efeitos_antes, "Caixa música afeta somente música")
	efeitos.button_pressed = not efeitos_antes
	conferir(audio.esta_mutado("Efeitos") != efeitos_antes, "Caixa efeitos funciona")
	music.button_pressed = music_antes
	efeitos.button_pressed = efeitos_antes
	sessao.fechar_opcoes()
	await esperar(4)
	conferir(not sessao.opcoes_abertas, "Painel fecha")
	# Simula dois personagens sem depender de controles físicos no executor.
	progresso.iniciar_nova_partida()
	coop.ativo = true
	coop.configurar_comandos()
	sessao.em_jogo = true
	change_scene_to_file("res://Cenas/final_ti.tscn")
	await esperar(30)
	conferir(is_instance_valid(coop.segundo), "P2 criado em cooperativo")
	var p1: Node = current_scene.get_node("Player")
	var p2: Node = coop.segundo
	p1.global_position = Vector2(120,220)
	p2.global_position = Vector2(180,260)
	p1.vida_atual = 2
	p2.vida_atual = 1
	p1.get_node("Lanterna").bateria_atual = 71
	p2.get_node("Lanterna").bateria_atual = 42
	conferir(sessao.salvar_partida(), "Save de dois jogadores")
	var dados: Dictionary = sessao.ler_save(false)
	conferir(dados.jogadores.jogador_1.posicao == Vector2(120,220) and dados.jogadores.jogador_2.posicao == Vector2(180,260), "Posições independentes P1/P2")
	conferir(dados.progresso.estados.jogador_1.vida == 2 and dados.progresso.estados.jogador_2.vida == 1, "HP individual persistido")
	conferir(dados.progresso.estados.jogador_1.bateria == 71 and dados.progresso.estados.jogador_2.bateria == 42, "Baterias independentes persistidas")
	# Verifica a decodificação dos dois perfis antes de instanciar outra sala.
	sessao.aplicar_progresso(dados.progresso)
	p1.vida_atual = 3
	p2.vida_atual = 3
	progresso.aplicar_estado_player(p1)
	progresso.aplicar_estado_player(p2)
	conferir(p1.vida_atual == 2 and p2.vida_atual == 1, "Restauração aplica o perfil correto a cada player")
	# Confere reprodução real com saída Dummy e limite de vozes.
	audio.testes_silenciosos = false
	audio.tocar(&"choque")
	conferir(audio.vozes.size() > 0, "Efeito é reproduzido")
	for propriedade in audio.biblioteca.get_property_list():
		if propriedade.type == TYPE_OBJECT and audio.biblioteca.get(propriedade.name) is AudioStream and not String(propriedade.name).begins_with("musica"):
			audio.tocar(StringName(propriedade.name))
	conferir(audio.vozes.size() <= audio.maximo_efeitos, "Limite de efeitos simultâneos")
	# Cópia de recuperação mantém um save legível se o principal for interrompido.
	sessao.salvar_partida()
	var arquivo := FileAccess.open(sessao.caminho_save(false), FileAccess.WRITE)
	arquivo.store_string("save interrompido")
	arquivo.close()
	conferir(not sessao.ler_save(false).is_empty(), "Cópia .bak recupera save interrompido")
	sessao.em_jogo = false
	print("RESULTADO: ", erros, " falhas")
	audio.parar_tudo()
	await create_timer(0.15).timeout
	quit(erros)
