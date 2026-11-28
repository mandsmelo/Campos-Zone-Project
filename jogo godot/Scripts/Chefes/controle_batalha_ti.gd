extends Node2D
signal batalha_concluida
const U = preload("res://Scripts/Chefes/util_batalha.gd")
@export_group("Recarga de emergência")
@export var posicao_estacao: Vector2 = Vector2(180, 170)
@export var alcance_estacao: float = 32.0
@export var carga_por_uso: float = 35.0
@export var recarga_estacao: float = 5.0
@export_group("Recompensa")
@export var identificador_chave: StringName = &"chave_batalha_ti"
@export_group("Teste direto com F6 — desative na versão publicada")
@export var fornecer_equipamento_teste: bool = false
@export var testar_cooperativo_ao_iniciar: bool = false
var espera_estacao: float = 0.0
var concluida: bool = false
var chave_coletada: bool = false
var posicao_chave := Vector2.ZERO
var equipamento_fornecido: Dictionary = {}
@onready var zelador: CharacterBody2D = get_parent().get_node("Zelador")
@onready var professor: StaticBody2D = get_parent().get_node("ProfessorExe")
@onready var quadro: Area2D = get_parent().get_node("quadroeletrico/Interacao")

func _ready() -> void:
	if testar_cooperativo_ao_iniciar:
		Cooperativo.definir_modo(true)
	quadro.connect("energia_alterada", sincronizar_energia)
	zelador.connect("derrotado", conferir_vitoria)
	criar_luz_emergencia(posicao_estacao)
	criar_luz_emergencia(quadro.global_position)
	inicializar.call_deferred()

func inicializar() -> void:
	sincronizar_energia(bool(quadro.get("luz_restaurada")))
	if ProgressoJogo.get_meta(&"batalha_ti_concluida", false) == true:
		concluida = true
		zelador.set("morto", true)
		zelador.hide()
		zelador.collision_layer = 0
		professor.call("definir_energia", false)
		posicao_chave = professor.global_position + Vector2(0, 85)
		chave_coletada = ProgressoJogo.get_meta(identificador_chave, false) == true

func criar_luz_emergencia(ponto: Vector2) -> void:
	var gradiente := Gradient.new()
	gradiente.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var textura := GradientTexture2D.new()
	textura.gradient = gradiente
	textura.width = 128
	textura.height = 128
	textura.fill = GradientTexture2D.FILL_RADIAL
	textura.fill_from = Vector2(0.5, 0.5)
	textura.fill_to = Vector2(1, 0.5)
	var luz := PointLight2D.new()
	luz.texture = textura
	luz.color = Color(0.45, 0.75, 1.0)
	luz.energy = 0.8
	add_child(luz)
	luz.global_position = ponto

func sincronizar_energia(ligada: bool) -> void:
	if concluida:
		professor.call("definir_energia", false)
	conferir_vitoria()

func conferir_vitoria() -> void:
	if concluida or zelador.get("morto") != true or professor.get("energizado") == true:
		return
	concluida = true
	ProgressoJogo.set_meta(&"batalha_ti_concluida", true)
	ProgressoJogo.set_meta(identificador_chave, true)
	chave_coletada = true
	for ataque in get_tree().get_nodes_in_group("ataques_ti"):
		ataque.call("encerrar")
	batalha_concluida.emit()

func _process(delta: float) -> void:
	if U.bloqueado(self):
		return
	espera_estacao = maxf(espera_estacao - delta, 0.0)
	for jogador in U.jogadores(self):
		jogador.collision_mask |= 8
	if fornecer_equipamento_teste:
		for jogador in U.jogadores(self):
			var id: StringName = Cooperativo.id_jogador(jogador)
			if not equipamento_fornecido.has(id):
				equipamento_fornecido[id] = true
				InventarioJogo.tentar_recolher_arma(id, "taser", StringName("teste_ti_" + String(id)))
				var luz: Node = jogador.get_node_or_null("Lanterna")
				if is_instance_valid(luz):
					luz.call("pegar_lanterna")
					luz.set("bateria_atual", float(luz.get("bateria_maxima")))
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo() or U.bloqueado(self):
		return
	for jogador in U.jogadores(self):
		if not Cooperativo.pode_interagir(jogador) or not Cooperativo.comando_pressionado(jogador, &"interagir", event):
			continue
		if jogador.global_position.distance_to(to_global(posicao_estacao)) <= alcance_estacao:
			var luz: Node = jogador.get_node_or_null("Lanterna")
			if espera_estacao <= 0 and is_instance_valid(luz) and luz.call("tem_lanterna") == true:
				if luz.call("recarregar_bateria", carga_por_uso) == true:
					espera_estacao = recarga_estacao
			get_viewport().set_input_as_handled()
			return

func _draw() -> void:
	draw_rect(Rect2(posicao_estacao - Vector2(12, 10), Vector2(24, 20)), Color(0.15, 0.22, 0.3))
	draw_rect(Rect2(posicao_estacao - Vector2(8, 5), Vector2(16, 10)), Color(0.25, 0.9, 1.0) if espera_estacao <= 0 else Color(0.4, 0.4, 0.4))
	draw_line(posicao_estacao + Vector2(-3, -3), posicao_estacao + Vector2(3, 3), Color.WHITE, 2.0)
