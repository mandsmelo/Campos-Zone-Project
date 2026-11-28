extends Node2D

@export_group("Áudio — vazio usa o som padrão")
@export var som_zumbi: AudioStream
@export var som_impacto: AudioStream
@export var som_tinta: AudioStream
var pausou_visual: bool = false

signal vida_chefe_alterada(atual: int, maxima: int)
signal derrotada
const U = preload("res://Scripts/Chefes/util_batalha.gd")
const AtaqueTinta = preload("res://Scripts/Chefes/ataque_procedural.gd")
@export_group("Barra de vida")
@export var cor_barra: Color = Color(1.0, 0.4, 0.68)
@export var texto_titulo_barra: String = ""
@export var cena_titulo_barra: PackedScene
@export_group("Tinta — cenas vazias usam desenho por código")
@export var tinta_habilitada: bool = true
@export var cena_bola_tinta: PackedScene
@export var cena_poca_tinta: PackedScene
@export var atraso_primeira_tinta: float = 18.0
@export var intervalo_inicial_tinta: float = 12.0
@export var intervalo_minimo_tinta: float = 3.0
@export var intervalo_entre_bolas: float = 3.0
@export var segundos_para_aumentar_tinta: float = 30.0
@export var maximo_bolas_sequencia: int = 4
@export var velocidade_tinta: float = 90.0
@export var duracao_bola_tinta: float = 3.0
@export var duracao_poca_tinta: float = 12.0
@export var deslocamento_boca_tinta: Vector2 = Vector2(-48, 45)
@export_flags_2d_physics var mascara_paredes_tinta: int = 1
@export_group("Tinta — colisores que ela atravessa")
@export var corpos_ignorados_pela_tinta: Array[CollisionObject2D] = []
var total_tentaculos: int = 0
var tempo_batalha: float = 0.0
var tempo_tinta: float = 0.0
var bolas_pendentes: int = 0
var modo_tinta: bool = false
var proximo_alvo_tinta: int = 0

enum Estado {
	PARADA,
	DANO,
	ATAQUE,
	MORRENDO
}

@export_group("Referências")
@export var controle_tentaculos: Node

@export_group("Animações")
@export var animacao_parada: StringName = &"parado"
@export var animacao_dano: StringName = &"dano"
@export var animacao_ataque: StringName = &"ataque"

@export_group("Ataque")
# Zero aplica o golpe logo no início da animação.
@export var frame_impacto: int = 0
@export var intervalo_ataques: float = 1.5
@export_range(1, 10, 1)
var dano_em_coracoes: int = 2

@export_group("Recuo do player")
# A pancada normal do tentáculo usa força 150.
@export var forca_base_recuo: float = 150.0
@export var multiplicador_recuo: float = 3.0
@export var duracao_recuo: float = 0.18

@export_group("Desaparecimento da lula")
@export var duracao_morte: float = 0.8
@export var intervalo_piscada: float = 0.08

@export_group("Diagnóstico")
@export var mostrar_diagnostico: bool = true

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var deteccao: Area2D = $Deteccao

var estado: Estado = Estado.PARADA
var configurada: bool = false
var restantes: int = -1

var recarga: float = 0.0
var tempo_animacao: float = 0.0
var duracao_animacao: float = 0.0
var instante_impacto: float = 0.0
var impacto_executado: bool = false

var material_branco: ShaderMaterial
var tempo_morte: float = 0.0
var reacao_dano_pendente: bool = false


func _ready() -> void:
	if sprite == null or deteccao == null:
		push_error("Lula: confira AnimatedSprite2D e Deteccao.")
		return

	if sprite.sprite_frames == null:
		push_error("Lula: configure os SpriteFrames.")
		return

	for nome in [
		animacao_parada,
		animacao_dano,
		animacao_ataque
	]:
		if not sprite.sprite_frames.has_animation(nome):
			push_error(
				"Lula: animação não encontrada: " + String(nome)
			)
			return

		if sprite.sprite_frames.get_frame_count(nome) == 0:
			push_error("Lula: animação vazia: " + String(nome))
			return

	if not is_instance_valid(controle_tentaculos):
		push_error("Lula: preencha Controle Tentaculos.")
		return

	if not controle_tentaculos.has_signal("quantidade_alterada"):
		push_error("Lula: confira o controlador dos tentáculos.")
		return

	sprite.sprite_frames = (
		sprite.sprite_frames.duplicate() as SpriteFrames
	)

	sprite.sprite_frames.set_animation_loop(animacao_parada, true)
	sprite.sprite_frames.set_animation_loop(animacao_dano, false)
	sprite.sprite_frames.set_animation_loop(animacao_ataque, false)

	var total: int = sprite.sprite_frames.get_frame_count(
		animacao_ataque
	)

	frame_impacto = clampi(frame_impacto, 0, total - 1)
	deteccao.monitoring = true

	controle_tentaculos.connect(
		"quantidade_alterada",
		_ao_alterar_tentaculos
	)

	call_deferred("_sincronizar_contagem")

	configurada = true
	_garantir_checkpoint.call_deferred()
	tempo_tinta = atraso_primeira_tinta
	var barra := preload("res://Scripts/Chefes/barra_chefe.gd").new()
	barra.alvo = self
	barra.cor = cor_barra
	barra.texto_titulo = texto_titulo_barra
	barra.cena_titulo = cena_titulo_barra
	add_child(barra)
	_ficar_parada()


func diagnosticar(texto: String) -> void:
	if mostrar_diagnostico:
		print("LULA: ", texto)


func _sincronizar_contagem() -> void:
	if restantes >= 0:
		return

	if is_instance_valid(controle_tentaculos):
		var valor: Variant = controle_tentaculos.get("restantes")

		if valor != null:
			restantes = int(valor)
			total_tentaculos = maxi(total_tentaculos, restantes)


func _physics_process(delta: float) -> void:
	if not configurada:
		return

	if estado == Estado.MORRENDO:
		_atualizar_morte(delta)
		return

	if U.bloqueado(self):
		if sprite.is_playing():
			sprite.pause()
			pausou_visual = true
		return
	if pausou_visual:
		sprite.play()
		pausou_visual = false
	tempo_batalha += delta
	tempo_tinta = maxf(tempo_tinta - delta, 0.0)
	recarga = maxf(recarga - delta, 0.0)

	if estado == Estado.DANO:
		tempo_animacao += delta

		if tempo_animacao >= duracao_animacao:
			_finalizar_acao()

		return

	if estado == Estado.ATAQUE:
		tempo_animacao += delta

		if not impacto_executado:
			if tempo_animacao >= instante_impacto:
				impacto_executado = true
				_executar_impacto()

		if tempo_animacao >= duracao_animacao:
			recarga = maxf(intervalo_ataques, 0.05)
			_finalizar_acao()

		return

	if recarga <= 0.0 and not _players_proximos().is_empty():
		bolas_pendentes = 0
		_iniciar_ataque()
	elif tinta_habilitada and tempo_tinta <= 0.0 and _players_proximos().is_empty():
		if bolas_pendentes <= 0:
			bolas_pendentes = quantidade_tinta_atual()
		_iniciar_ataque(true)


func _players_proximos() -> Array[CharacterBody2D]:
	var resultado: Array[CharacterBody2D] = []

	for corpo in deteccao.get_overlapping_bodies():
		var jogador := corpo as CharacterBody2D

		if jogador == null:
			continue

		if not jogador.has_method("receber_impacto"):
			continue

		if not jogador.has_method("morrer"):
			continue

		if jogador.get("morto") == true:
			continue

		var vida: Variant = jogador.get("vida_atual")

		if vida == null or int(vida) <= 0:
			continue

		if not resultado.has(jogador):
			resultado.append(jogador)

	return resultado


func _duracao(nome: StringName) -> float:
	var total: float = 0.0
	var fps: float = maxf(
		sprite.sprite_frames.get_animation_speed(nome),
		0.01
	)

	for indice in range(sprite.sprite_frames.get_frame_count(nome)):
		total += sprite.sprite_frames.get_frame_duration(
			nome, indice
		) / fps

	return maxf(total, 0.01)


func _tocar(nome: StringName) -> void:
	sprite.stop()
	sprite.speed_scale = 1.0
	sprite.play(nome)
	sprite.set_frame_and_progress(0, 0.0)

	tempo_animacao = 0.0
	duracao_animacao = _duracao(nome)


func _ficar_parada() -> void:
	estado = Estado.PARADA
	_tocar(animacao_parada)


func _finalizar_acao() -> void:
	if reacao_dano_pendente:
		reacao_dano_pendente = false
		estado = Estado.DANO
		_tocar(animacao_dano)
	else:
		_ficar_parada()


func _reagir_com_dano() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	if estado == Estado.MORRENDO:
		return

	if estado == Estado.ATAQUE or estado == Estado.DANO:
		reacao_dano_pendente = true
		return

	estado = Estado.DANO
	_tocar(animacao_dano)


func _iniciar_ataque(de_tinta: bool = false) -> void:
	AudioJogo.tocar(&"zumbi", som_zumbi)
	modo_tinta = de_tinta
	estado = Estado.ATAQUE
	impacto_executado = false
	instante_impacto = 0.0

	var fps: float = maxf(
		sprite.sprite_frames.get_animation_speed(animacao_ataque),
		0.01
	)

	for indice in range(frame_impacto):
		instante_impacto += sprite.sprite_frames.get_frame_duration(
			animacao_ataque, indice
		) / fps

	_tocar(animacao_ataque)

	# Com Frame Impacto = 0, aplica imediatamente.
	if frame_impacto == 0:
		impacto_executado = true
		_executar_impacto()


func _aplicar_ataque() -> void:
	for jogador in _players_proximos():
		_atingir_player(jogador)


func _atingir_player(jogador: CharacterBody2D) -> void:
	# Respeita a invulnerabilidade já existente no player.
	var agora: int = Time.get_ticks_msec()
	var proximo_dano: int = int(
		jogador.get("proximo_dano_permitido")
	)

	if agora < proximo_dano:
		return

	var direcao: Vector2 = (
		jogador.global_position - global_position
	).normalized()

	if direcao.is_zero_approx():
		direcao = Vector2.DOWN

	var forca: float = (
		maxf(forca_base_recuo, 0.0)
		* maxf(multiplicador_recuo, 0.0)
	)

	# A função original retira um coração e aplica:
	# brilho, recuo e proteção contra danos repetidos.
	jogador.call(
		"receber_impacto",
		direcao,
		forca,
		maxf(duracao_recuo, 0.0)
	)

	# Se morreu no primeiro coração, não aplica novamente.
	if jogador.get("morto") == true:
		return

	var dano_extra: int = maxi(dano_em_coracoes - 1, 0)

	if dano_extra > 0:
		var vida: int = maxi(
			int(jogador.get("vida_atual")) - dano_extra,
			0
		)

		jogador.set("vida_atual", vida)
		jogador.emit_signal("vida_alterada", vida)

		if vida <= 0:
			jogador.call("morrer")

	diagnosticar(
		"Golpe aplicado: %s corações | Força do recuo: %s"
		% [dano_em_coracoes, forca]
	)


func _ao_alterar_tentaculos(quantidade: int) -> void:
	var anterior: int = restantes
	restantes = quantidade
	total_tentaculos = maxi(total_tentaculos, quantidade)
	vida_chefe_alterada.emit(restantes, maxi(total_tentaculos, 1))

	if not configurada:
		return

	if anterior >= 0 and quantidade < anterior:
		tempo_tinta = minf(tempo_tinta, intervalo_tinta_atual())
		_reagir_com_dano()

	if quantidade == 0:
		diagnosticar(
			"Sem tentáculos: um golpe da garra derrota a lula."
		)


func pode_ser_destruido() -> bool:
	return configurada and estado != Estado.MORRENDO


func receber_guindaste() -> void:
	if not pode_ser_destruido():
		return

	if restantes == 0:
		_iniciar_morte()
	else:
		_reagir_com_dano()
		diagnosticar("Protegida: ainda existem tentáculos.")


func _iniciar_morte() -> void:
	AudioJogo.tocar(&"impacto", som_impacto)
	for ataque in get_tree().get_nodes_in_group("ataques_ti"):
		if ataque.get("lula_origem") == self:
			ataque.call("encerrar")
	estado = Estado.MORRENDO
	tempo_morte = 0.0
	reacao_dano_pendente = false
	sprite.stop()

	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

uniform float branco : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 cor = texture(TEXTURE, UV) * COLOR;
	cor.rgb = mix(cor.rgb, vec3(1.0), branco);
	COLOR = cor;
}
"""

	material_branco = ShaderMaterial.new()
	material_branco.shader = shader
	sprite.material = material_branco

	diagnosticar("Derrotada pela garra.")


func _atualizar_morte(delta: float) -> void:
	tempo_morte += delta

	var intervalo: float = maxf(intervalo_piscada, 0.02)
	var branco: bool = int(tempo_morte / intervalo) % 2 == 0

	material_branco.set_shader_parameter(
		"branco",
		1.0 if branco else 0.0
	)

	sprite.modulate.a = 1.0 - clampf(
		tempo_morte / maxf(duracao_morte, 0.1),
		0.0,
		1.0
	)

	if tempo_morte >= maxf(duracao_morte, 0.1):
		derrotada.emit()
		queue_free()

func obter_vida_chefe() -> Vector2i:
	return Vector2i(maxi(restantes, 0), maxi(total_tentaculos, 1))

func quantidade_tinta_atual() -> int:
	var destruidos: int = maxi(total_tentaculos - restantes, 0)
	var por_tempo: int = int(tempo_batalha / maxf(segundos_para_aumentar_tinta, 1.0))
	return clampi(1 + destruidos + por_tempo, 1, maxi(maximo_bolas_sequencia, 1))

func intervalo_tinta_atual() -> float:
	if restantes <= maxi(int(total_tentaculos / 3.0), 1):
		return maxf(intervalo_minimo_tinta, 0.1)
	var progresso: float = 1.0 - float(maxi(restantes, 0)) / float(maxi(total_tentaculos, 1))
	return maxf(lerpf(intervalo_inicial_tinta, intervalo_minimo_tinta, progresso), 0.1)

func _executar_impacto() -> void:
	if modo_tinta and _players_proximos().is_empty():
		_emitir_tinta()
	else:
		bolas_pendentes = 0
		tempo_tinta = intervalo_tinta_atual()
		_aplicar_ataque()

func _emitir_tinta() -> void:
	AudioJogo.tocar(&"tinta", som_tinta)
	var jogadores := U.jogadores(self)
	if jogadores.is_empty():
		tempo_tinta = 1.0
		return
	var alvo: CharacterBody2D = jogadores[proximo_alvo_tinta % jogadores.size()]
	proximo_alvo_tinta += 1
	var bola := AtaqueTinta.new()
	bola.tipo = "tinta"
	bola.origem = self
	bola.lula_origem = self
	bola.cena_visual = cena_bola_tinta
	bola.cena_poca = cena_poca_tinta
	bola.mascara_paredes = mascara_paredes_tinta
	bola.velocidade = velocidade_tinta
	bola.tempo_vida = duracao_bola_tinta
	bola.duracao_poca = duracao_poca_tinta
	var boca: Vector2 = to_global(deslocamento_boca_tinta)
	# Nunca expira antes de alcançar a posição para a qual foi disparada.
	bola.tempo_vida = maxf(duracao_bola_tinta, boca.distance_to(alvo.global_position) / maxf(velocidade_tinta, 1.0) + 0.75)
	bola.direcao = boca.direction_to(alvo.global_position)
	get_parent().add_child(bola)
	bola.global_position = boca
	bolas_pendentes = maxi(bolas_pendentes - 1, 0)
	tempo_tinta = maxf(intervalo_entre_bolas, 0.1) if bolas_pendentes > 0 else intervalo_tinta_atual()

func destino_escorregao(jogador: CharacterBody2D) -> Vector2:
	var destino: Vector2 = $Deteccao/CollisionShape2D.global_position + Vector2(0, 40)
	var distancia: float = INF
	if is_instance_valid(controle_tentaculos):
		var lista: Array = controle_tentaculos.get("tentaculos")
		for item in lista:
			var tentaculo := item as Node2D
			if not is_instance_valid(tentaculo) or tentaculo.is_queued_for_deletion():
				continue
			if not tentaculo.has_method("pode_ser_destruido") or tentaculo.call("pode_ser_destruido") != true:
				continue
			var forma := tentaculo.get_node_or_null("PivoAtaque/Area2D/CollisionShape2D") as CollisionShape2D
			if not is_instance_valid(forma):
				continue
			var lado: float = -1.0 if jogador.global_position.x < tentaculo.global_position.x else 1.0
			var ponto: Vector2 = tentaculo.global_position + Vector2(absf(forma.global_position.x - tentaculo.global_position.x) * lado, forma.global_position.y - tentaculo.global_position.y)
			var d: float = jogador.global_position.distance_squared_to(ponto)
			if d < distancia:
				distancia = d
				destino = ponto
	return destino

func _garantir_checkpoint() -> void:
	# A sala original da Lula não tinha ChegadaSala, sobretudo ao testar com F6.
	var sala: Node = get_parent()
	while sala != null and not sala.has_node("Player"):
		sala = sala.get_parent()
	if sala == null or sala.has_node("ChegadaSala"):
		return
	var jogador := sala.get_node_or_null("Player") as CharacterBody2D
	if not is_instance_valid(jogador):
		return
	var chegada: Node = preload("res://Scripts/chegada_sala.gd").new()
	chegada.name = "ChegadaSala"
	chegada.set("player", jogador)
	var pontos: Array[Marker2D] = []
	for nome in ["EntradaDaEnfermagem1", "entradaboss"]:
		var ponto := sala.get_node_or_null(nome) as Marker2D
		if is_instance_valid(ponto): pontos.append(ponto)
	chegada.set("pontos_entrada", pontos)
	sala.add_child(chegada)
