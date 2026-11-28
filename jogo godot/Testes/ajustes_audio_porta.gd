extends SceneTree
var erros: int = 0
var sessao: Node
var audio: Node
var progresso: Node
func _initialize() -> void: call_deferred("executar")
func esperar(frames: int = 12) -> void:
	for i in range(frames): await process_frame
func conferir(valor: bool, texto: String) -> void:
	if valor: print("PASSOU: ", texto)
	else:
		erros += 1
		push_error("FALHOU: " + texto)
func criar_parede(posicao: Vector2, ignorar: bool) -> StaticBody2D:
	var corpo := StaticBody2D.new()
	var colisor := CollisionShape2D.new()
	var forma := RectangleShape2D.new()
	forma.size = Vector2(10,80)
	colisor.shape = forma
	corpo.add_child(colisor)
	corpo.position = posicao
	if ignorar: corpo.add_to_group("ignorar_tinta_lula")
	root.add_child(corpo)
	return corpo
func executar() -> void:
	sessao = root.get_node("SessaoJogo")
	audio = root.get_node("AudioJogo")
	progresso = root.get_node("ProgressoJogo")
	sessao.diretorio_save = "user://teste_ajustes_audio/"
	audio.testes_silenciosos = true
	conferir(audio.tema_da_cena("res://Fases/cena_2.tscn") == &"musica_menu", "Menu e cena 2 usam a mesma trilha")
	conferir(audio.tema_da_cena("res://Fases/salaenfermagem.tscn") == &"musica_enfermagem", "Enfermagem usa trilha própria")
	conferir(audio.tema_da_cena("res://Fases/final.tscn") == &"musica_lula" and audio.tema_da_cena("res://Cenas/final_ti.tscn") == &"musica_ti", "Cada arena usa uma trilha diferente")
	conferir(audio.biblioteca.musica_lula != audio.biblioteca.musica_ti and audio.biblioteca.musica_enfermagem != audio.biblioteca.musica_menu, "Arquivos musicais distintos")
	conferir(audio.volume_passos_db == -30.0, "Passos 10 dB abaixo da versão anterior")
	var tempo: float = audio.tocar_game_over()
	conferir(tempo > 2.0 and audio.vinheta_game_over and audio.player_musica.stream == audio.biblioteca.game_over, "Vinheta de game over substitui fundo")
	audio.musica_para_cena("res://Fases/final.tscn")
	conferir(not audio.vinheta_game_over and audio.musica_atual == &"musica_lula", "Trilha retorna após a morte")
	# Consultas reais ao servidor de física: corpo especial, parede normal.
	var especial: StaticBody2D = criar_parede(Vector2(5000,5000), true)
	var parede: StaticBody2D = criar_parede(Vector2(5050,5000), false)
	var tiro: Node2D = load("res://Scripts/Chefes/ataque_procedural.gd").new()
	tiro.set_physics_process(false)
	root.add_child(tiro)
	tiro.set_physics_process(false)
	await physics_frame
	await physics_frame
	tiro.tipo = "tinta"
	var resultado: Dictionary = tiro.parede(Vector2(4970,5000), Vector2(5080,5000))
	conferir(resultado.get("collider") == parede, "Tinta atravessa corpo marcado e acerta parede normal")
	tiro.tipo = "bola"
	resultado = tiro.parede(Vector2(4970,5000), Vector2(5080,5000))
	conferir(resultado.get("collider") == especial, "Outros projéteis preservam colisão original")
	var corpo_player := CharacterBody2D.new()
	var forma := CollisionShape2D.new()
	var circulo := CircleShape2D.new()
	circulo.radius = 4
	forma.shape = circulo
	corpo_player.add_child(forma)
	root.add_child(corpo_player)
	corpo_player.position = Vector2(4970,5000)
	await physics_frame
	await physics_frame
	conferir(corpo_player.test_move(corpo_player.global_transform, Vector2(60,0)), "Colisor continua impedindo o player de atravessar")
	tiro.queue_free()
	especial.queue_free()
	parede.queue_free()
	corpo_player.queue_free()
	# Sala real e porta real, com progressão da campanha.
	progresso.iniciar_nova_partida()
	progresso.set_meta(&"explosao_cena2_concluida", true)
	sessao.em_jogo = true
	change_scene_to_file("res://Fases/cena_2.tscn")
	await esperar(18)
	var zumbi: Node = null
	for no in current_scene.find_children("*", "", true, false):
		if no.has_method("_vocalizar_ao_andar"):
			zumbi = no
			break
	if zumbi == null:
		zumbi = load("res://Cenas/zombi.tscn").instantiate()
		zumbi.player = current_scene.get_node("Player")
		current_scene.add_child(zumbi)
		zumbi.global_position = zumbi.player.global_position + Vector2(50,0)
		zumbi.set_physics_process(false)
	conferir(zumbi.has_method("_vocalizar_ao_andar"), "Cena real do zumbi UV herda áudio de caminhada")
	if zumbi != null:
		audio.testes_silenciosos = false
		zumbi.tempo_resmungo = 0.0
		zumbi.posicao_anterior_audio = zumbi.global_position - Vector2(2,0)
		zumbi._vocalizar_ao_andar(0.1)
		conferir(audio.ultimos.has(&"zumbi_ambiente"), "Zumbi vocaliza enquanto anda")
		audio.testes_silenciosos = true
	var porta: Node = current_scene.get_node("acessoassalas")
	conferir(porta.configurado and porta.caminho_cena_destino == "res://Cenas/final_ti.tscn", "Porta da cena 2 tem destino válido")
	conferir(not porta.requisitos_atendidos(), "Sem chave/energia, porta não libera")
	progresso.set_meta(&"chave_lula", true)
	conferir(not porta.requisitos_atendidos(), "Só chave ainda exige energia")
	progresso.set_meta(&"energia_corredor_cena_2", true)
	conferir(porta.requisitos_atendidos(), "Chave da Lula e quadro ligado liberam porta")
	progresso.set_meta(&"chave_lula", false)
	conferir(not porta.requisitos_atendidos(), "Energia sozinha não libera porta")
	progresso.set_meta(&"chave_lula", true)
	sessao.modo_chefes = true
	porta.entrar()
	await esperar(3)
	conferir(current_scene.scene_file_path == "res://Fases/cena_2.tscn", "Troca por porta bloqueada no modo chefes")
	sessao.modo_chefes = false
	porta.entrar()
	await esperar(20)
	conferir(current_scene.scene_file_path == "res://Cenas/final_ti.tscn", "Porta entra de verdade na sala de TI na campanha")
	conferir(not progresso.has_meta(&"chegada_pendente"), "Marcador de entrada resolvido")
	# A arena de TI não possui porta; a saída real está na sala da Lula.
	change_scene_to_file("res://Fases/final.tscn")
	await esperar(18)
	conferir(current_scene.get_node("BatalhaLula/botao/StaticBody2D").is_in_group("ignorar_tinta_lula"), "Barreira da Lula marcada na cena real")
	var recompensa: Node = current_scene.get_node("BatalhaLula/PontosTentaculos/ContinuarAposLula")
	audio.testes_silenciosos = false
	progresso.set_meta(&"chave_lula", false)
	recompensa.criar_chave(true)
	conferir(audio.ultimos.has(&"chave_drop"), "Drop da chave dispara som")
	sessao.modo_chefes = true
	var total_portas: int = 0
	for no in current_scene.find_children("*", "", true, false):
		if no.get_script() == null: continue
		var caminho: String = no.get_script().resource_path
		if caminho.ends_with("porta_passagem.gd"):
			total_portas += 1
			no.trocar_de_sala()
		elif caminho.ends_with("porta_generica.gd"):
			total_portas += 1
			no.entrar()
	await esperar(3)
	conferir(total_portas > 0 and current_scene.scene_file_path == "res://Fases/final.tscn", "Saídas reais da arena bloqueadas")
	sessao.indice_chefe = 0
	recompensa.continuar()
	await create_timer(1.5).timeout
	await esperar(20)
	conferir(current_scene.scene_file_path == "res://Cenas/final_ti.tscn", "Vitória na Lula avança automaticamente mesmo com portas bloqueadas")
	var jogador: Node = current_scene.get_node("Player")
	jogador.vida_atual = 0
	jogador.morrer()
	await create_timer(0.1).timeout
	conferir(audio.vinheta_game_over and jogador.morto, "Morte real toca game over antes de retornar")
	await create_timer(2.3).timeout
	await esperar(12)
	conferir(current_scene.get_node("Player").vida_atual > 0 and audio.musica_atual == &"musica_ti", "Checkpoint devolve personagem e trilha da sala")
	sessao.em_jogo = false
	audio.parar_tudo()
	await create_timer(0.15).timeout
	print("RESULTADO: ", erros, " falhas")
	quit(erros)
