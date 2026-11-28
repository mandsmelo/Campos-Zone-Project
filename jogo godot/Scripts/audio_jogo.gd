extends Node
## Os campos vazios dos objetos usam este catálogo. Máximo de 20 efeitos simultâneos.
@export var biblioteca: Resource
@export_range(1, 40) var maximo_efeitos: int = 20
var vozes: Array[AudioStreamPlayer] = []
var ultimos: Dictionary = {}
var musica_atual: StringName = &""
var player_musica: AudioStreamPlayer
var fade: Tween
var testes_silenciosos: bool = false
var vinheta_game_over: bool = false
@export var volume_passos_db: float = -30.0

func _ready() -> void:
	if biblioteca == null: biblioteca = load("res://Audio/biblioteca_audio.tres")
	process_mode = Node.PROCESS_MODE_ALWAYS
	for nome in ["Musica", "Efeitos"]:
		if AudioServer.get_bus_index(nome) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, nome)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var config := ConfigFile.new()
	config.load("user://opcoes.cfg")
	for nome in ["Musica", "Efeitos"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(nome), bool(config.get_value("audio", nome, false)))
	player_musica = AudioStreamPlayer.new()
	player_musica.bus = "Musica"
	player_musica.volume_db = -16.0
	add_child(player_musica)
	player_musica.finished.connect(func() -> void:
		if player_musica.stream != null and not vinheta_game_over: player_musica.play())

func esta_mutado(bus: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))

func mutar(bus: String, valor: bool) -> void:
	var indice: int = AudioServer.get_bus_index(bus)
	if indice < 0: return
	AudioServer.set_bus_mute(indice, valor)
	var config := ConfigFile.new()
	config.load("user://opcoes.cfg")
	config.set_value("audio", bus, valor)
	config.save("user://opcoes.cfg")

func tocar(evento: StringName, personalizado: AudioStream = null, posicao: Vector2 = Vector2.INF) -> void:
	if testes_silenciosos: return
	var stream: AudioStream = personalizado if personalizado != null else biblioteca.get(String(evento)) as AudioStream
	if stream == null: return
	var agora: int = Time.get_ticks_msec()
	var intervalo: int = 55 if evento != &"letra" else 45
	if agora - int(ultimos.get(evento, -1000)) < intervalo: return
	ultimos[evento] = agora
	if vozes.size() >= maximo_efeitos: return
	var volume: float = -12.0
	if evento == &"passo": volume = volume_passos_db
	elif evento == &"letra": volume = -20.0
	elif evento == &"zumbi_ambiente": volume = -18.0
	if posicao != Vector2.INF:
		var camera: Camera2D = get_viewport().get_camera_2d()
		if is_instance_valid(camera):
			var distancia: float = camera.get_screen_center_position().distance_to(posicao)
			if distancia > 900.0: return
			volume -= clampf(distancia / 60.0, 0.0, 14.0)
	var voz := AudioStreamPlayer.new()
	voz.bus = "Efeitos"
	voz.stream = stream
	voz.volume_db = volume
	voz.pitch_scale = randf_range(0.96, 1.04) if evento in [&"passo", &"agua", &"papel", &"impacto", &"zumbi"] else 1.0
	add_child(voz)
	vozes.append(voz)
	voz.finished.connect(func() -> void:
		vozes.erase(voz)
		voz.queue_free())
	voz.play()

func musica(evento: StringName) -> void:
	vinheta_game_over = false
	if evento == musica_atual: return
	musica_atual = evento
	var stream: AudioStream = biblioteca.get(String(evento)) as AudioStream
	if fade != null and fade.is_valid(): fade.kill()
	if stream == null:
		player_musica.stop()
		return
	# Troca sem deixar duas músicas tocando juntas.
	player_musica.stream = stream
	player_musica.volume_db = -30.0
	player_musica.play()
	fade = create_tween()
	fade.tween_property(player_musica, "volume_db", -16.0, 0.7)

func tema_da_cena(caminho: String) -> StringName:
	match caminho:
		"res://Fases/cena1.tscn", "res://Fases/cena_2.tscn": return &"musica_menu"
		"res://Fases/final.tscn": return &"musica_lula"
		"res://Cenas/final_ti.tscn": return &"musica_ti"
	if "enfermagem" in caminho: return &"musica_enfermagem"
	return &"musica_ambiente"

func musica_para_cena(caminho: String) -> void:
	musica(tema_da_cena(caminho))

func tocar_game_over(personalizado: AudioStream = null) -> float:
	var stream: AudioStream = personalizado if personalizado != null else biblioteca.get("game_over") as AudioStream
	if stream == null: return 0.0
	var duracao: float = minf(maxf(stream.get_length(), 0.0), 6.0)
	if vinheta_game_over: return duracao
	vinheta_game_over = true
	musica_atual = &""
	if fade != null and fade.is_valid(): fade.kill()
	player_musica.stop()
	player_musica.stream = stream
	player_musica.volume_db = -14.0
	player_musica.play()
	return duracao


func parar_tudo() -> void:
	musica_atual = &""
	if fade != null and fade.is_valid(): fade.kill()
	for voz in vozes:
		if is_instance_valid(voz):
			voz.stop()
			voz.stream = null
	vozes.clear()
	if is_instance_valid(player_musica):
		player_musica.stop()
		player_musica.stream = null

func _exit_tree() -> void:
	parar_tudo()
