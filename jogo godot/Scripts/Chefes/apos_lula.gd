extends Node
# Reutilizável: outros chefes podem fornecer sinal, vitória e chave próprios.
const Chave = preload("res://Scripts/Chefes/chave_chefe.gd")
@export_group("Chefe")
@export var lula: Node
@export var chefe: Node
@export var sinal_derrota: StringName = &"derrotada"
@export var identificador_vitoria: StringName = &"lula_derrotada"
@export_group("Chave que será deixada no chão")
@export var identificador_chave: StringName = &"chave_lula"
@export var deslocamento_drop: Vector2 = Vector2(-48,55)
@export var ponto_drop: Marker2D
@export var cena_visual_chave: PackedScene
@export_group("Áudio da recompensa")
@export var som_chave_drop: AudioStream
var proxima_sala: String = "" # Compatibilidade com cenas antigas; não troca de fase.
var espera_transicao: float = 0.0
var fonte: Node2D
var chave_instanciada: Area2D
var vitoria_registrada: bool = false
var posicao_drop := Vector2.ZERO
func _ready() -> void:
	fonte = (chefe if is_instance_valid(chefe) else lula) as Node2D
	if not is_instance_valid(fonte) or not fonte.has_signal(sinal_derrota):
		push_error("Chave do chefe: confira Chefe/Lula e Sinal Derrota.")
		return
	posicao_drop = ponto_drop.global_position if is_instance_valid(ponto_drop) else fonte.to_global(deslocamento_drop)
	fonte.connect(sinal_derrota, continuar)
	if ProgressoJogo.get_meta(identificador_vitoria, false) == true:
		restaurar_vitoria.call_deferred()
func continuar() -> void:
	if SessaoJogo.modo_chefes:
		if not vitoria_registrada:
			vitoria_registrada = true
			interromper_tentaculos()
			SessaoJogo.avancar_chefe()
		return
	if vitoria_registrada: return
	vitoria_registrada = true
	if is_instance_valid(fonte):
		posicao_drop = ponto_drop.global_position if is_instance_valid(ponto_drop) else fonte.to_global(deslocamento_drop)
	ProgressoJogo.set_meta(identificador_vitoria, true)
	var sala: Node = get_tree().current_scene
	ProgressoJogo.set_meta(StringName("drop_" + String(identificador_chave)), {"cena": sala.scene_file_path, "posicao": posicao_drop})
	interromper_tentaculos()
	criar_chave.call_deferred(true)
	# Não muda a sala: o jogador recolhe a chave e escolhe a porta.
func interromper_tentaculos() -> void:
	if not is_instance_valid(fonte): return
	var controle: Node = fonte.get("controle_tentaculos") as Node
	if not is_instance_valid(controle): return
	var timer: Timer = controle.get("timer_troca") as Timer
	if is_instance_valid(timer): timer.stop()
	var lista: Array = controle.get("tentaculos")
	for item in lista:
		if is_instance_valid(item):
			item.set_physics_process(false)
			item.queue_free()
	lista.clear()
	controle.set("restantes",0)
func restaurar_vitoria() -> void:
	vitoria_registrada = true
	var dados: Dictionary = ProgressoJogo.get_meta(StringName("drop_" + String(identificador_chave)), {})
	if dados.get("cena", "") == get_tree().current_scene.scene_file_path:
		posicao_drop = dados.get("posicao",posicao_drop)
	interromper_tentaculos()
	if is_instance_valid(fonte): fonte.queue_free()
	criar_chave()
func criar_chave(tocar_drop: bool = false) -> void:
	if ProgressoJogo.get_meta(identificador_chave,false) == true or is_instance_valid(chave_instanciada): return
	var chave := Chave.new()
	chave.identificador_chave = identificador_chave
	chave.cena_visual = cena_visual_chave
	get_tree().current_scene.add_child(chave)
	chave.global_position = posicao_drop
	chave_instanciada = chave
	if tocar_drop: AudioJogo.tocar(&"chave_drop", som_chave_drop)
