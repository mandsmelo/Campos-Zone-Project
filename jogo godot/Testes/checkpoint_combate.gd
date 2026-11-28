extends SceneTree
var erros: int = 0
var sessao: Node
var progresso: Node
var audio: Node
func _initialize() -> void: call_deferred("executar")
func conferir(valor: bool, texto: String) -> void:
	if valor: print("PASSOU: ", texto)
	else:
		erros += 1
		push_error("FALHOU: " + texto)
func esperar(frames: int = 20) -> void:
	for i in range(frames): await process_frame
func controle() -> Node: return current_scene.get_node("BatalhaLula/ControleTentaculos")
func remover(numero: int) -> void:
	var no: Node = controle()
	for i in range(numero):
		var item: Node = no.tentaculos[0]
		no.call("_ao_destruir_tentaculo", item)
		item.queue_free()
func morrer_e_aguardar() -> void:
	progresso.restaurar_apos_morte()
	await esperar()
	await create_timer(1.0).timeout
func executar() -> void:
	sessao = root.get_node("SessaoJogo")
	progresso = root.get_node("ProgressoJogo")
	audio = root.get_node("AudioJogo")
	sessao.diretorio_save = "user://teste_checkpoint_combate/"
	audio.testes_silenciosos = true
	progresso.iniciar_nova_partida()
	sessao.em_jogo = true
	change_scene_to_file("res://Fases/final.tscn")
	await esperar()
	await create_timer(1.0).timeout
	var total: int = controle().restantes
	conferir(progresso.checkpoint.has("mundo"), "Checkpoint contém retrato independente do mundo")
	conferir(not sessao.pode_usar_porta(), "Lula viva bloqueia saída também na campanha")
	remover(2)
	await esperar(2)
	sessao.salvar_partida()
	conferir(controle().restantes == total - 2, "Autosave captura dois tentáculos destruídos")
	await morrer_e_aguardar()
	conferir(controle().restantes == total, "Morte restaura todos os tentáculos do checkpoint de entrada")
	conferir(sessao.salas_persistentes[current_scene.scene_file_path]["BatalhaLula/ControleTentaculos"].sobreviventes.size() == total, "Cache atual não ressuscita progresso posterior ao checkpoint")
	# Checkpoint intermediário explícito deve preservar somente seus dois destruídos.
	remover(2)
	await esperar(2)
	progresso.registrar_checkpoint(current_scene.get_node("Player"))
	var cp: Dictionary = progresso.checkpoint.duplicate(true)
	remover(1)
	await esperar(2)
	sessao.salvar_partida()
	await morrer_e_aguardar()
	conferir(controle().restantes == total - 2, "Checkpoint intermediário preserva seu estado, sem zerar arbitrariamente a luta")
	# Start/Continuar preserva progresso atual, mas morte continua ligada ao CP original.
	remover(1)
	await esperar(2)
	sessao.voltar_ao_menu()
	await esperar()
	conferir(current_scene.scene_file_path == sessao.cena_menu, "Start volta ao menu")
	conferir(sessao.continuar_partida(false), "Continue abre o save de combate")
	await esperar(35)
	conferir(controle().restantes == total - 3, "Continue conserva os três tentáculos destruídos")
	await morrer_e_aguardar()
	conferir(controle().restantes == total - 2, "Morte após Continue retorna ao checkpoint, não ao save do Start")
	# Compatibilidade: checkpoint de ZIP anterior não possuía campo mundo.
	progresso.checkpoint.erase("mundo")
	progresso.checkpoint.erase("salas")
	remover(1)
	await esperar(2)
	sessao.salvar_partida()
	await morrer_e_aguardar()
	conferir(controle().restantes == total, "Checkpoint antigo reinicia cena sem reaplicar o autosave da batalha")
	progresso.set_meta(&"lula_derrotada", true)
	conferir(sessao.pode_usar_porta(), "Vitória libera saída na campanha")
	# TI: dificuldade é derivada da vida e do relógio da luta.
	change_scene_to_file("res://Cenas/final_ti.tscn")
	await esperar()
	await create_timer(1.0).timeout
	var zelador: Node = current_scene.get_node("Zelador")
	conferir(zelador.fase_atual() == 1, "Zelador inicia na primeira fase")
	zelador.tempo_luta = 100.0
	zelador.vida = 1
	sessao.salvar_partida()
	conferir(zelador.fase_atual() == 3, "Preparação de combate avançado salva")
	current_scene.get_node("quadroeletrico/Interacao").mudar_energia(false)
	sessao.salvar_partida()
	await morrer_e_aguardar()
	zelador = current_scene.get_node("Zelador")
	conferir(zelador.fase_atual() == 1 and zelador.vida == zelador.sobrecargas_para_derrotar, "Morte restaura vida e dificuldade inicial do Zelador")
	conferir(current_scene.get_node("ProfessorExe").energizado, "Professor.exe recupera a energia registrada no checkpoint")
	conferir(zelador.tempo_luta < 5.0, "Relógio da batalha não recupera o tempo acumulado do autosave")
	# Count first batch directly, before any natural volley starts.
	for tiro in get_nodes_in_group("ataques_ti"): tiro.queue_free()
	await esperar(2)
	zelador.estado = 1 # DISPARANDO
	zelador.sprite.animation = zelador.animacao_jato
	zelador.disparou = false
	zelador.disparar_rajada()
	var guiadas: int = 0
	var explosivas: int = 0
	for tiro in get_nodes_in_group("ataques_ti"):
		if tiro.tipo == "guiada": guiadas += 1
		if tiro.tipo == "bola": explosivas += 1
	conferir(guiadas == 1 and explosivas == 1, "Primeira rajada após morte tem uma guiada e uma explosiva")
	# Start ainda mantém a dificuldade real atual.
	zelador.tempo_luta = 100.0
	zelador.vida = 1
	sessao.voltar_ao_menu()
	await esperar()
	sessao.continuar_partida(false)
	await esperar(35)
	zelador = current_scene.get_node("Zelador")
	conferir(zelador.fase_atual() == 3 and zelador.vida == 1, "Continue preserva vida e fase avançada do Zelador")
	await morrer_e_aguardar()
	conferir(current_scene.get_node("Zelador").fase_atual() == 1, "Morte após Continue também reinicia a fase do Zelador")
	conferir(not current_scene.get_node("ControleBatalha").concluida, "Batalha de TI retorna ativa")
	sessao.em_jogo = false
	audio.parar_tudo()
	await create_timer(0.15).timeout
	print("RESULTADO: ", erros, " falhas")
	quit(erros)
