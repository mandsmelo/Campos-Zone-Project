extends StaticBody2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_papel: AudioStream
@export var som_choque: AudioStream
@export var som_quadro: AudioStream
var pausou_visual: bool = false
signal energia_alterada(ligada: bool)
const U = preload("res://Scripts/Chefes/util_batalha.gd")
const Ataque = preload("res://Scripts/Chefes/ataque_procedural.gd")
@export var cena_folha: PackedScene
@export var intervalo_disparo: float = 2.2
@export var tempo_choque: float = 3.0
@export var velocidade_folha: float = 100.0
@export var tempo_vida_folha: float = 5.0
@export var animacao_parado: StringName = &"parado"
@export var animacao_ataque: StringName = &"ataque"
@export var animacao_desligado: StringName = &"desligado"
@export var frame_disparo: int = 1
@export_flags_2d_physics var mascara_paredes: int = 1
var energizado: bool = true
var paralisado: float = 0.0
var espera: float = 3.0
var preparando: bool = false
var disparou: bool = false
var tempo_animacao: float = 0.0
var indice_alvo: int = 0
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	add_to_group("chefes_ti")
	add_to_group("alvos_eletricos")
	collision_layer = 8
	collision_mask = 1
	sprite.sprite_frames = sprite.sprite_frames.duplicate(true)
	for nome in [animacao_ataque, animacao_desligado]:
		if sprite.sprite_frames.has_animation(nome):
			sprite.sprite_frames.set_animation_loop(nome, false)
	sprite.frame_changed.connect(verificar_frame)
	tocar(animacao_parado)

func tocar(nome: StringName) -> void:
	if sprite.sprite_frames.has_animation(nome):
		sprite.stop()
		sprite.play(nome)

func _physics_process(delta: float) -> void:
	if not energizado:
		manter_desligado()
		return
	if U.bloqueado(self):
		if sprite.is_playing():
			sprite.pause()
			pausou_visual = true
		return
	if pausou_visual:
		sprite.play()
		pausou_visual = false
	if paralisado > 0.0:
		paralisado = maxf(paralisado - delta, 0.0)
		if paralisado <= 0.0:
			tocar(animacao_parado)
			espera = intervalo_disparo
		else:
			manter_desligado()
		return
	if preparando:
		tempo_animacao += delta
		verificar_frame()
		if tempo_animacao >= U.duracao(sprite, animacao_ataque) + 0.05:
			if not disparou:
				disparar()
			preparando = false
			tocar(animacao_parado)
		return
	if sprite.animation != animacao_parado:
		tocar(animacao_parado)
	espera -= delta
	if espera <= 0.0:
		preparando = true
		disparou = false
		tempo_animacao = 0.0
		tocar(animacao_ataque)
		verificar_frame()
		espera = intervalo_disparo

func verificar_frame() -> void:
	if not preparando or disparou or not pode_receber_disparo():
		return
	var total: int = sprite.sprite_frames.get_frame_count(animacao_ataque)
	if sprite.animation == animacao_ataque and sprite.frame >= clampi(frame_disparo, 0, maxi(total - 1, 0)):
		disparar()

func disparar() -> void:
	AudioJogo.tocar(&"papel", som_papel)
	disparou = true
	var lista := U.jogadores(self)
	if lista.is_empty():
		return
	var alvo: CharacterBody2D = lista[indice_alvo % lista.size()]
	indice_alvo += 1
	for nome in ["SaidaPapelEsquerda", "SaidaPapelDireita"]:
		var marcador := get_node(nome) as Marker2D
		var folha := Ataque.new()
		folha.tipo = "folha"
		folha.cena_visual = cena_folha
		folha.velocidade = velocidade_folha
		folha.tempo_vida = tempo_vida_folha
		folha.origem = self
		folha.direcao = marcador.global_position.direction_to(alvo.global_position)
		folha.mascara_paredes = mascara_paredes
		get_parent().add_child(folha)
		folha.global_position = marcador.global_position

func pode_receber_disparo() -> bool:
	return energizado and paralisado <= 0.0

func receber_choque() -> void:
	AudioJogo.tocar(&"choque", som_choque)
	if not pode_receber_disparo():
		return
	paralisado = maxf(tempo_choque, U.duracao(sprite, animacao_desligado))
	preparando = false
	tocar(animacao_desligado)

func definir_energia(ligada: bool) -> void:
	if energizado != ligada and SessaoJogo.em_jogo: AudioJogo.tocar(&"quadro", som_quadro)
	energizado = ligada
	paralisado = 0.0
	preparando = false
	espera = intervalo_disparo
	tocar(animacao_parado if ligada else animacao_desligado)
	energia_alterada.emit(ligada)

func manter_desligado() -> void:
	# Quadro desligado/choque são os únicos motivos para mostrar tela apagada.
	if sprite.sprite_frames.has_animation(animacao_desligado):
		sprite.animation = animacao_desligado
		sprite.stop()
		sprite.frame = maxi(sprite.sprite_frames.get_frame_count(animacao_desligado) - 1, 0)
