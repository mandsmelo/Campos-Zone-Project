extends SceneTree
var falhas: int = 0
var sessao: Node
var progresso: Node
var inventario: Node
var coop: Node
var audio: Node
func _initialize() -> void:
	call_deferred("executar")
func conferir(condicao: bool, mensagem: String) -> void:
	if condicao: print("PASSOU: ", mensagem)
	else:
		falhas += 1
		push_error("FALHOU: " + mensagem)
func esperar(frames: int = 16) -> void:
	for i in range(frames): await process_frame
func executar() -> void:
	sessao = root.get_node("SessaoJogo")
	progresso = root.get_node("ProgressoJogo")
	inventario = root.get_node("InventarioJogo")
	coop = root.get_node("Cooperativo")
	audio = root.get_node("AudioJogo")
	sessao.diretorio_save = "user://teste_integracao_audio/"
	audio.testes_silenciosos = true
	var argumentos: PackedStringArray = OS.get_cmdline_user_args()
	if argumentos.has("--ler"):
		conferir(sessao.continuar_partida(false), "Continue abre o save de outro processo")
		await esperar(35)
		conferir(current_scene.scene_file_path == "res://Fases/final.tscn", "Sala persistida")
		var player: Node = current_scene.get_node("Player")
		conferir(player.global_position.distance_to(Vector2(320, 410)) < 1, "Posição restaurada após fechar")
		conferir(player.vida_atual == 2, "Vida restaurada após fechar")
		conferir(is_equal_approx(player.get_node("Lanterna").bateria_atual, 63.0), "Bateria restaurada")
		conferir(inventario.possui_ferramenta(&"jogador_2", "notebook"), "Inventário pessoal P2 persistido")
		conferir(progresso.get_meta(&"chave_teste", false), "Chave persistida")
		var controle: Node = current_scene.get_node("BatalhaLula/ControleTentaculos")
		conferir(controle.restantes == int(sessao.ler_save(false).get("mundo", {}).get("BatalhaLula/ControleTentaculos", {}).get("sobreviventes", []).size()), "Tentáculos eliminados continuam removidos")
		await testar_chefes()
		finalizar()
		return
	sessao.apagar_save(false)
	sessao.apagar_save(true)
	change_scene_to_file("res://Fases/cena1.tscn")
	await esperar()
	conferir(current_scene.menu_aberto, "Menu inicia fechado para gameplay")
	current_scene.iniciar_jogo()
	await esperar(8)
	conferir(sessao.em_jogo, "Novo jogo inicia sessão")
	conferir(InputMap.has_action("voltar_menu"), "Start/Esc configurados")
	progresso.set_meta(&"explosao_cena2_concluida", true)
	change_scene_to_file("res://Fases/final.tscn")
	await esperar(30)
	var player: Node = current_scene.get_node("Player")
	player.global_position = Vector2(320, 410)
	player.vida_atual = 2
	player.stamina_atual = 37.0
	player.get_node("Lanterna").bateria_atual = 63.0
	progresso.possui_lanterna = true
	progresso.set_meta(&"chave_teste", true)
	inventario.tentar_recolher(&"jogador_1", "alicate", &"alicate_teste")
	inventario.tentar_recolher(&"jogador_2", "notebook", &"notebook_teste")
	var controle: Node = current_scene.get_node("BatalhaLula/ControleTentaculos")
	var quantidade: int = controle.restantes
	var removido: Node = controle.tentaculos[0]
	controle.call("_ao_destruir_tentaculo", removido)
	removido.queue_free()
	await esperar(2)
	conferir(controle.restantes == quantidade - 1, "Preparação do progresso de combate")
	conferir(sessao.salvar_partida(), "Save gravado em disco")
	var dados: Dictionary = sessao.ler_save(false)
	conferir(dados.progresso.estados.jogador_1.vida == 2, "Vida codificada")
	conferir(dados.jogadores.jogador_1.posicao == Vector2(320,410), "Vector2 serializado")
	var textura: Texture2D = load("res://icon.svg")
	var reconstruido: Variant = sessao.decodificar(sessao.codificar({"textura": textura, "posicao": Vector2(5,7)}))
	conferir(reconstruido.textura is Texture2D and reconstruido.posicao == Vector2(5,7), "Recursos de itens descartados preservados")
	var quantidade_streams: int = 0
	for propriedade in audio.biblioteca.get_property_list():
		if propriedade.type == TYPE_OBJECT and audio.biblioteca.get(propriedade.name) is AudioStream:
			quantidade_streams += 1
	conferir(quantidade_streams >= 40, "Catálogo de áudio carregado")
	var antes_musica: bool = audio.esta_mutado("Musica")
	audio.mutar("Musica", true)
	conferir(audio.esta_mutado("Musica") and not audio.esta_mutado("Efeitos"), "Mute independente")
	audio.mutar("Musica", antes_musica)
	# Retorno pelo próprio evento de Start.
	var botao := InputEventJoypadButton.new()
	botao.button_index = JOY_BUTTON_START
	botao.pressed = true
	sessao._input(botao)
	await esperar(20)
	conferir(current_scene.scene_file_path == sessao.cena_menu and current_scene.menu_aberto, "Start salva e abre menu")
	conferir(sessao.possui_save(false), "Menu mantém save")
	conferir(sessao.continuar_partida(false), "Continue aceito")
	await esperar(30)
	player = current_scene.get_node("Player")
	conferir(player.vida_atual == 2, "Player do menu não sobrescreve vida salva")
	conferir(player.global_position.distance_to(Vector2(320,410)) < 1.0, "Continue retorna à posição")
	conferir(inventario.possui_ferramenta(&"jogador_1", "alicate") and not inventario.possui_ferramenta(&"jogador_2", "alicate"), "Ferramentas continuam pessoais")
	# Leave the original clean campaign fixture for the second process.
	sessao.salvar_partida()
	finalizar()

func testar_chefes() -> void:
	var campanha: String = FileAccess.get_file_as_string(sessao.caminho_save(false))
	sessao.iniciar_chefes(false)
	await esperar(35)
	conferir(sessao.modo_chefes and current_scene.scene_file_path == "res://Fases/final.tscn", "Arena começa na Lula")
	conferir(inventario.possui_arma(&"jogador_1") and progresso.possui_lanterna, "Arena fornece equipamento")
	conferir(sessao.salvar_partida(), "Arena tem save próprio")
	conferir(FileAccess.get_file_as_string(sessao.caminho_save(false)) == campanha, "Arena preserva campanha")
	sessao.avancar_chefe()
	await create_timer(1.6).timeout
	await esperar(20)
	conferir(current_scene.scene_file_path == "res://Cenas/final_ti.tscn", "Arena avança para TI")
	conferir(sessao.indice_chefe == 1, "Índice da sequência atualizado")
	var player: Node = current_scene.get_node("Player")
	player.global_position = Vector2(150,180)
	sessao.salvar_partida()
	var mundo: Dictionary = sessao.capturar_mundo(current_scene)
	var zelador: Node = current_scene.get_node("Zelador")
	zelador.vida = 1
	mundo = sessao.capturar_mundo(current_scene)
	zelador.vida = 3
	sessao.restaurar_mundo(current_scene, mundo)
	conferir(zelador.vida == 1, "Vida do Zelador restaurável")
	# Campaign Lula victory must leave a key rather than change scene.
	sessao.modo_chefes = false
	change_scene_to_file("res://Fases/final.tscn")
	await esperar(25)
	var pos: Node = null
	for no in current_scene.find_children("*", "", true, false):
		if no.get_script() != null and no.get_script().resource_path.ends_with("apos_lula.gd"): pos = no
	conferir(pos != null, "Recompensa da Lula configurada")
	if pos != null:
		pos.continuar()
		await esperar(10)
		conferir(current_scene.scene_file_path == "res://Fases/final.tscn", "Campanha permanece na sala após vitória")
		conferir(is_instance_valid(pos.chave_instanciada), "Lula deixa chave para a porta")
	# Do not let test cleanup alter the campaign fixture.
	sessao.em_jogo = false

func finalizar() -> void:
	print("RESULTADO: ", falhas, " falhas")
	sessao.em_jogo = false
	audio.parar_tudo()
	await create_timer(0.15).timeout
	quit(falhas)
