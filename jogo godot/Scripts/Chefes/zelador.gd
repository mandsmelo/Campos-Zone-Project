extends CharacterBody2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_alarme: AudioStream
@export var som_choque: AudioStream
@export var som_impacto: AudioStream
@export var som_agua: AudioStream
var pausou_visual: bool = false
signal vida_chefe_alterada(atual: int, maxima: int)
signal derrotado
signal sobrecarga(vida_restante: int)
const U = preload("res://Scripts/Chefes/util_batalha.gd")
const Ataque = preload("res://Scripts/Chefes/ataque_procedural.gd")
enum Estado { PARADO, DISPARANDO, AVISO, INVESTIDA, ABRACO, CHOQUE, MORTO }
@export_group("Sprites futuros — arraste suas cenas visuais")
@export var cena_bola_guiada: PackedScene
@export var cena_bola_explosiva: PackedScene
@export var cena_gota: PackedScene
@export var cena_poca_agua: PackedScene
@export_group("Barra de vida")
@export var cor_barra: Color = Color(1.0, 0.73, 0.16)
@export var texto_titulo_barra: String = ""
@export var cena_titulo_barra: PackedScene
@export_group("Vida e paralisação")
@export var sobrecargas_para_derrotar: int = 3
@export var tempo_choque: float = 2.5
@export var alcance_ativacao: float = 700.0
@export_group("Rajadas — parado durante a animação")
@export var intervalo_ataques: float = 3.5
@export var velocidade_bola: float = 82.0
@export var tempo_bola: float = 2.5
@export var numero_gotas: int = 8
@export var velocidade_guiada: float = 67.0
@export var duracao_guiada: float = 5.0
@export var curva_guiada_graus: float = 110.0
@export_group("Aumento de dificuldade")
@export var segundos_por_fase: float = 30.0
@export var bolas_aleatorias_fase_3: int = 2
@export_group("Investida / abraço")
@export var intervalo_investida: float = 9.0
@export var aviso_investida: float = 0.65
@export var velocidade_investida: float = 185.0
@export var duracao_maxima_investida: float = 1.8
@export var alcance_abraco: float = 58.0
@export var intervalo_abraco_proximo: float = 1.5
var recarga_abraco: float = 0.0
@export var frame_dano_abraco: int = 3
@export_group("Animações / frames começando em zero")
@export var animacao_parado: StringName = &"parado"
@export var animacao_jato: StringName = &"ataquejato"
@export var animacao_abraco: StringName = &"ataqueja"
@export var animacao_choque: StringName = &"dano"
@export var frame_disparo_jato: int = 3
@export_flags_2d_physics var mascara_paredes: int = 1
var estado: Estado = Estado.PARADO
var vida: int
var morto: bool = false
var paralisado: float = 0.0
var espera: float = 2.0
var espera_investida: float = 7.0
var tempo_luta: float = 0.0
var tempo_estado: float = 0.0
var disparou: bool = false
var acertou_abraco: bool = false
var alvo_investida: CharacterBody2D
var direcao_investida := Vector2.RIGHT
var ponto_investida := Vector2.ZERO
@onready var sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D

func _ready() -> void:
	add_to_group("chefes_ti")
	add_to_group("alvos_eletricos")
	collision_layer = 8
	collision_mask = 1
	vida = maxi(sobrecargas_para_derrotar, 1)
	sprite.sprite_frames = sprite.sprite_frames.duplicate(true)
	for nome in [animacao_jato, animacao_abraco, animacao_choque]:
		if sprite.sprite_frames.has_animation(nome):
			sprite.sprite_frames.set_animation_loop(nome, false)
	sprite.sprite_frames.set_animation_loop(animacao_choque, true)
	var barra := preload("res://Scripts/Chefes/barra_chefe.gd").new()
	barra.alvo = self
	barra.cor = cor_barra
	barra.texto_titulo = texto_titulo_barra
	barra.cena_titulo = cena_titulo_barra
	add_child(barra)
	sprite.frame_changed.connect(verificar_frame)
	tocar(animacao_parado)

func tocar(nome: StringName) -> void:
	if sprite.sprite_frames.has_animation(nome):
		sprite.stop()
		sprite.play(nome)

func fase_atual() -> int:
	var por_tempo: int = int(tempo_luta / maxf(segundos_por_fase, 1.0))
	var por_dano: int = maxi(sobrecargas_para_derrotar - vida, 0)
	return clampi(1 + maxi(por_tempo, por_dano), 1, 3)

func _physics_process(delta: float) -> void:
	if morto:
		return
	if U.bloqueado(self):
		if sprite.is_playing():
			sprite.pause()
			pausou_visual = true
		return
	if pausou_visual:
		sprite.play()
		pausou_visual = false
	recarga_abraco = maxf(recarga_abraco - delta, 0.0)
	tempo_luta += delta
	tempo_estado += delta
	if estado == Estado.CHOQUE:
		paralisado = maxf(paralisado - delta, 0.0)
		if paralisado <= 0:
			voltar_parado()
		return
	var lista := U.jogadores(self)
	if lista.is_empty():
		return
	# Proximidade tem prioridade inclusive durante a preparação dos tiros.
	if recarga_abraco <= 0 and estado in [Estado.PARADO, Estado.DISPARANDO]:
		for jogador in lista:
			if global_position.distance_to(jogador.global_position) <= alcance_abraco:
				iniciar_abraco(jogador)
				return
	match estado:
		Estado.PARADO:
			velocity = Vector2.ZERO
			espera -= delta
			espera_investida -= delta
			sprite.modulate = Color(0.55, 0.9, 1.0) if poca_atual() != null else Color.WHITE
			var proximo: bool = false
			for jogador in lista:
				if global_position.distance_to(jogador.global_position) <= alcance_ativacao:
					proximo = true
			if not proximo:
				return
			if espera_investida <= 0:
				iniciar_investida(lista.pick_random())
			elif espera <= 0:
				estado = Estado.DISPARANDO
				tempo_estado = 0.0
				disparou = false
				tocar(animacao_jato)
				verificar_frame()
		Estado.DISPARANDO:
			velocity = Vector2.ZERO
			verificar_frame()
			# Nunca gera tiros por fim de temporizador: apenas pelo frame.
			if tempo_estado >= U.duracao(sprite, animacao_jato) + 0.05:
				voltar_parado()
		Estado.AVISO:
			velocity = Vector2.ZERO
			sprite.modulate = Color.WHITE
			if tempo_estado >= aviso_investida:
				if not is_instance_valid(alvo_investida) or alvo_investida.get("morto") == true:
					voltar_parado()
					return
				ponto_investida = alvo_investida.global_position
				direcao_investida = global_position.direction_to(ponto_investida)
				estado = Estado.INVESTIDA
				tempo_estado = 0.0
		Estado.INVESTIDA:
			velocity = direcao_investida * velocidade_investida
			move_and_slide()
			for jogador in lista:
				if global_position.distance_to(jogador.global_position) <= alcance_abraco:
					iniciar_abraco(jogador)
					return
			if tempo_estado >= duracao_maxima_investida or get_slide_collision_count() > 0 or global_position.distance_to(ponto_investida) < 10:
				voltar_parado()
		Estado.ABRACO:
			velocity = Vector2.ZERO
			verificar_frame()
			if tempo_estado >= U.duracao(sprite, animacao_abraco) + 0.05:
				voltar_parado()

func iniciar_investida(alvo: CharacterBody2D) -> void:
	AudioJogo.tocar(&"alarme", som_alarme)
	alvo_investida = alvo
	estado = Estado.AVISO
	tempo_estado = 0.0
	espera_investida = intervalo_investida
	tocar(animacao_parado)

func voltar_parado() -> void:
	estado = Estado.PARADO
	tempo_estado = 0.0
	velocity = Vector2.ZERO
	sprite.modulate = Color.WHITE
	espera = intervalo_ataques
	tocar(animacao_parado)

func verificar_frame() -> void:
	if morto or paralisado > 0:
		return
	if estado == Estado.DISPARANDO and not disparou and sprite.animation == animacao_jato:
		var total: int = sprite.sprite_frames.get_frame_count(animacao_jato)
		if sprite.frame >= clampi(frame_disparo_jato, 0, maxi(total - 1, 0)):
			disparar_rajada()
	elif estado == Estado.ABRACO and not acertou_abraco and sprite.animation == animacao_abraco:
		var total: int = sprite.sprite_frames.get_frame_count(animacao_abraco)
		if sprite.frame >= clampi(frame_dano_abraco, 0, maxi(total - 1, 0)):
			acertou_abraco = true
			if is_instance_valid(alvo_investida) and alvo_investida.get("morto") != true and global_position.distance_to(alvo_investida.global_position) <= alcance_abraco + 10.0:
				U.atingir(alvo_investida, global_position.direction_to(alvo_investida.global_position))

func novo_tiro(tipo: String, marcador: Marker2D, alvo: CharacterBody2D, angulo_extra: float = 0.0) -> Node2D:
	var tiro := Ataque.new()
	tiro.tipo = tipo
	tiro.origem = self
	tiro.alvo_guiado = alvo if tipo == "guiada" else null
	tiro.direcao = marcador.global_position.direction_to(alvo.global_position).rotated(angulo_extra)
	tiro.cena_visual = cena_bola_guiada if tipo == "guiada" else cena_bola_explosiva
	tiro.cena_gota = cena_gota
	tiro.cena_poca = cena_poca_agua
	tiro.mascara_paredes = mascara_paredes
	tiro.velocidade = velocidade_guiada if tipo == "guiada" else velocidade_bola
	tiro.tempo_vida = duracao_guiada if tipo == "guiada" else tempo_bola
	tiro.curva_guiada_graus = curva_guiada_graus
	tiro.quantidade_gotas = numero_gotas
	get_parent().add_child(tiro)
	tiro.global_position = marcador.global_position
	return tiro

func disparar_rajada() -> void:
	AudioJogo.tocar(&"agua", som_agua)
	if estado != Estado.DISPARANDO or sprite.animation != animacao_jato or disparou:
		return
	disparou = true
	var lista := U.jogadores(self)
	if lista.is_empty():
		return
	var mangueira_jato := $MangueiraJato as Marker2D
	var mangueira_bola := $MangueiraBola as Marker2D
	novo_tiro("guiada", mangueira_jato, lista.pick_random())
	var fase: int = fase_atual()
	if fase == 1:
		novo_tiro("bola", mangueira_bola, lista.pick_random())
	else:
		# Dois alvos distintos na dupla. No solo, dois tiros com abertura.
		for i in range(2):
			var abertura: float = deg_to_rad(-8.0 if i == 0 else 8.0) if lista.size() == 1 else 0.0
			novo_tiro("bola", mangueira_bola, lista[i % lista.size()], abertura)
		if fase == 3:
			for i in range(maxi(bolas_aleatorias_fase_3, 0)):
				var tiro: Node2D = novo_tiro("bola", mangueira_bola, lista.pick_random())
				tiro.set("direcao", Vector2.RIGHT.rotated(randf_range(0, TAU)))
				tiro.set("tempo_vida", randf_range(0.8, maxf(tempo_bola, 0.9)))

func pode_receber_disparo() -> bool:
	return not morto and estado != Estado.CHOQUE

func poca_atual() -> Node2D:
	for poca in get_tree().get_nodes_in_group("pocas_agua"):
		if poca.call("contem", global_position) == true:
			return poca as Node2D
	return null

func receber_choque() -> void:
	AudioJogo.tocar(&"choque", som_choque)
	if not pode_receber_disparo():
		return
	estado = Estado.CHOQUE
	sprite.modulate = Color.WHITE
	velocity = Vector2.ZERO
	paralisado = maxf(tempo_choque, U.duracao(sprite, animacao_choque))
	tocar(animacao_choque)
	var poca: Node2D = poca_atual()
	if poca != null:
		poca.call("consumir")
		vida -= 1
		vida_chefe_alterada.emit(vida, sobrecargas_para_derrotar)
		sobrecarga.emit(vida)
		if vida <= 0:
			morrer()

func morrer() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	morto = true
	estado = Estado.MORTO
	collision_layer = 0
	collision_mask = 0
	remove_from_group("alvos_eletricos")
	derrotado.emit()
	var tween := create_tween()
	tween.tween_property(sprite, "modulate:a", 0.0, 0.8)

func obter_vida_chefe() -> Vector2i:
	return Vector2i(maxi(vida, 0), maxi(sobrecargas_para_derrotar, 1))

func iniciar_abraco(jogador: CharacterBody2D) -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	alvo_investida = jogador
	estado = Estado.ABRACO
	tempo_estado = 0.0
	velocity = Vector2.ZERO
	sprite.modulate = Color.WHITE
	acertou_abraco = false
	recarga_abraco = intervalo_abraco_proximo
	tocar(animacao_abraco)
	verificar_frame()
