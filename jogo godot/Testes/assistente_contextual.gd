extends SceneTree
var erros: int = 0
var assistente: Node
var progresso: Node
const Contexto = preload("res://Scripts/contexto_ia.gd")
func _initialize() -> void: call_deferred("executar")
func conferir(valor: bool, texto: String) -> void:
	if valor: print("PASSOU: ", texto)
	else:
		erros += 1
		push_error("FALHOU: " + texto)
func esperar(frames: int = 20) -> void:
	for i in range(frames): await process_frame
func executar() -> void:
	assistente = root.get_node("AssistenteIA")
	assistente.endereco_api = "http://127.0.0.1:8047"
	progresso = root.get_node("ProgressoJogo")
	root.get_node("SessaoJogo").diretorio_save = "user://teste_assistente_contextual/"
	progresso.iniciar_nova_partida()
	progresso.set_meta(&"explosao_cena2_concluida", true)
	change_scene_to_file("res://Fases/cena_2.tscn")
	await esperar()
	var c: Dictionary = Contexto.capturar(self)
	conferir(c.sala == "Recepção / cenário 2", "Reconhece cenário 2")
	conferir("Stella" in c.objetivo, "Orienta conversa inicial")
	conferir(c.controles.interagir.controle != "", "Lê controle real de interação")
	progresso.stella_apresentada = true
	progresso.possui_chave_enfermaria = true
	c = Contexto.capturar(self)
	conferir("enfermagem" in c.objetivo, "Objetivo muda com a chave")
	progresso.enfermaria_verificada = true
	progresso.set_meta(&"fusivel_corredor_cena_2", true)
	c = Contexto.capturar(self)
	conferir("quadro" in c.objetivo, "Reconhece fusível recolhido")
	progresso.set_meta(&"energia_corredor_cena_2", true)
	progresso.set_meta(&"chave_lula", true)
	c = Contexto.capturar(self)
	conferir("chefes de TI" in c.objetivo, "Reconhece chave e energia para TI")
	var preferencia: bool = assistente.dicas_ativas
	assistente.definir_dicas(false)
	assistente.atualizar_contexto()
	conferir(not assistente.dica.visible and not assistente.tela.visible, "Dicas desativadas não exibem painel de perguntas")
	assistente.definir_dicas(true)
	conferir(assistente.dica.visible, "Checkbox habilita dica compacta")
	assistente.abrir()
	conferir(assistente.tela.visible and paused, "Perguntas abrem janela e pausam a partida")
	conferir(not assistente.dica.visible, "Dica não fica por cima da janela")
	assistente.perguntar("O que faço agora?")
	await assistente.http.request_completed
	await esperar(2)
	conferir("chefes de TI" in assistente.resposta.text, "Godot consulta API HTTP com estado real")
	assistente.fechar()
	conferir(not paused and not assistente.tela.visible, "Fechar devolve controle")
	change_scene_to_file("res://Fases/final.tscn")
	await esperar()
	c = Contexto.capturar(self)
	conferir(c.chefes.tentaculos > 0, "Reconhece quantidade de tentáculos")
	current_scene.get_node("BatalhaLula/ControleTentaculos").restantes = 0
	c = Contexto.capturar(self)
	conferir("golpe final" in c.objetivo, "Orienta golpe final após tentáculos")
	change_scene_to_file("res://Cenas/final_ti.tscn")
	await esperar()
	c = Contexto.capturar(self)
	conferir("poça" in c.objetivo, "Explica sobrecarga do Zelador")
	current_scene.get_node("Zelador").morto = true
	c = Contexto.capturar(self)
	conferir("Professor.exe" in c.objetivo, "Atualiza após derrotar Zelador")
	assistente.atualizar_contexto()
	assistente.abrir()
	assistente.endereco_api = "http://127.0.0.1:1"
	assistente.perguntar("Como uso a lanterna?")
	await assistente.http.request_completed
	await esperar(2)
	conferir("LOCAL" in assistente.resposta.text, "Falha de rede é identificada sem inventar resposta")
	assistente.fechar()
	assistente.abrir()
	change_scene_to_file("res://Fases/cena1.tscn")
	await esperar()
	conferir(not assistente.tela.visible and not paused, "Troca de cena fecha assistente sem travar o menu")
	assistente.definir_dicas(preferencia)
	root.get_node("SessaoJogo").em_jogo = false
	root.get_node("AudioJogo").parar_tudo()
	await create_timer(0.15).timeout
	print("RESULTADO: ", erros, " falhas")
	quit(erros)
