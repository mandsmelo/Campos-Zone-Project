extends Node
# Ordena apenas o mundo. CanvasLayers de HUD/diálogo/final ficam independentes.
var cena: Node
var pendente: bool = false
var objetos: Array[Node2D] = []
var efeitos: Array[Node2D] = []
var registros: Dictionary = {}
var cache_bases: Dictionary = {}
var cache_texturas: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	get_tree().node_added.connect(_mudou_arvore)
	get_tree().node_removed.connect(_mudou_arvore)

func _mudou_arvore(_no: Node) -> void:
	if not pendente:
		pendente = true
		redescobrir.call_deferred()

func _process(_delta: float) -> void:
	if cena != get_tree().current_scene:
		cena = get_tree().current_scene
		_mudou_arvore(self)
	atualizar_ordem()

func redescobrir() -> void:
	pendente = false
	cena = get_tree().current_scene
	objetos.clear()
	efeitos.clear()
	registros.clear()
	cache_bases.clear()
	if not is_instance_valid(cena): return
	separar_grupos_de_objetos(cena)
	percorrer(cena, null)
	for objeto in objetos:
		normalizar_partes(objeto, objeto)
	atualizar_ordem()

func separar_grupos_de_objetos(no: Node) -> void:
	for filho in no.get_children():
		if filho is CanvasLayer: continue
		if filho is CanvasGroup and not tem_tilemap(filho) and filho.get_script() == null and filho.material == null:
			# Mantém hierarquia, nomes e transformações; remove só a composição em bloco.
			var grupo := filho as CanvasGroup
			var substituto := Node2D.new()
			var nome: StringName = grupo.name
			substituto.transform = grupo.transform
			substituto.visible = grupo.visible
			substituto.modulate = grupo.modulate
			substituto.self_modulate = grupo.self_modulate
			substituto.texture_filter = grupo.texture_filter
			substituto.texture_repeat = grupo.texture_repeat
			substituto.visibility_layer = grupo.visibility_layer
			substituto.light_mask = grupo.light_mask
			for chave in grupo.get_meta_list():
				substituto.set_meta(chave, grupo.get_meta(chave))
			grupo.replace_by(substituto, true)
			substituto.name = nome
			substituto.set_meta(&"profundidade_container", true)
			grupo.free()
			separar_grupos_de_objetos(substituto)
		else:
			separar_grupos_de_objetos(filho)

func tem_tilemap(no: Node) -> bool:
	if no is TileMap or no is TileMapLayer: return true
	for filho in no.get_children():
		if tem_tilemap(filho): return true
	return false

func arquivo_script(no: Node) -> String:
	var script: Script = no.get_script()
	return script.resource_path.get_file().to_lower() if script != null else ""

func configuracao(no: Node) -> Node:
	for filho in no.get_children():
		if arquivo_script(filho) == "config_profundidade.gd": return filho
	return null

func percorrer(no: Node, dono: Node2D) -> void:
	if no is CanvasLayer or no.is_in_group("profundidade_ignorar"): return
	if no is CanvasItem and (no is TileMap or no is TileMapLayer): return
	var config: Node = configuracao(no)
	if config != null and config.get("ativo") != true: return
	var arquivo: String = arquivo_script(no)
	if no is Node2D and (arquivo == "ataque_procedural.gd" or arquivo == "guindaste.gd"):
		efeitos.append(no as Node2D)
		return
	if no is Line2D:
		no.z_as_relative = false
		no.z_index = 3200
		return
	var atual: Node2D = dono
	if no is Node2D and candidato(no as Node2D, dono):
		atual = no as Node2D
		objetos.append(atual)
		registros[atual.get_instance_id()] = true
	for filho in no.get_children():
		percorrer(filho, atual)

func candidato(no: Node2D, dono: Node2D) -> bool:
	if no.get_meta(&"profundidade_container",false): return false
	if no == cena or no is CanvasGroup or no is Marker2D or no is CollisionObject2D and not no is PhysicsBody2D:
		# Áreas com desenho próprio são exceções conhecidas.
		if arquivo_script(no) not in ["chave_chefe.gd", "porta_chefes_ti.gd"]:
			return false
	var config: Node = configuracao(no)
	if config != null: return bool(config.get("ativo"))
	if no.is_in_group("profundidade_objeto") or no.has_node("PontoProfundidade"): return true
	if arquivo_script(no) in ["chave_chefe.gd", "porta_chefes_ti.gd"]: return true
	if no is PhysicsBody2D:
		return visual_principal(no) != null
	if no.has_method("receber_guindaste") and (no.has_node("Visual") or no.has_node("AnimatedSprite2D")):
		return true
	var nome: String = String(no.name).to_lower()
	for palavra in ["fundo", "cenario", "chao", "piso", "sombra", "buraco"]:
		if palavra in nome: return false
	if no is Sprite2D:
		if dono != null and not dono is Sprite2D: return false
		return no.texture != null or visual_principal(no) != null
	if no is AnimatedSprite2D: return dono == null
	var visuais_diretos: int = 0
	for filho in no.get_children():
		if filho is Sprite2D or filho is AnimatedSprite2D: visuais_diretos += 1
	return dono == null and visuais_diretos == 1 and visual_principal(no) != null

func visual_principal(no: Node2D) -> Node2D:
	if no is Sprite2D and no.texture != null: return no
	if no is AnimatedSprite2D: return no
	for caminho in ["Visual/AnimatedSprite2D", "AnimatedSprite2D", "Sprite2D", "Visual/Sprite2D"]:
		var visual := no.get_node_or_null(caminho) as Node2D
		if visual is Sprite2D or visual is AnimatedSprite2D: return visual
	return null

func normalizar_partes(no: Node, raiz: Node2D) -> void:
	if no is CanvasLayer: return
	if no is Line2D:
		no.z_as_relative = false
		no.z_index = 3200
		return
	if no != raiz and registros.has(no.get_instance_id()): return
	if no is Node2D:
		var nome: String = String(no.name).to_lower()
		if "buraco" in nome or "sombra" in nome:
			no.z_as_relative = false
			no.z_index = 1
			return
		if no != raiz:
			no.z_as_relative = true
			no.z_index = 0
	for filho in no.get_children(): normalizar_partes(filho, raiz)

func base_y(no: Node2D) -> float:
	var config: Node = configuracao(no)
	var deslocamento: float = float(config.get("deslocamento_y")) if config != null else 0.0
	if config != null:
		var ponto_config := config.get("ponto_base") as Marker2D
		if is_instance_valid(ponto_config): return ponto_config.global_position.y + deslocamento
	var ponto := no.get_node_or_null("PontoProfundidade") as Marker2D
	if is_instance_valid(ponto): return ponto.global_position.y + deslocamento
	if no.has_meta(&"profundidade_base_y"):
		return no.to_global(Vector2(0,float(no.get_meta(&"profundidade_base_y")))).y + deslocamento
	# Corpos usam o colisor dos pés/base. A cabeça e a animação não afetam a ordem.
	if no is PhysicsBody2D:
		var y: float = -INF
		for filho in no.get_children():
			if filho is CollisionShape2D and not filho.disabled and filho.shape != null:
				if filho.name == &"ColisorEmPe" and no.get("posicao_y_original_colisor") != null:
					var retangulo: Rect2 = filho.shape.get_rect()
					y = maxf(y, no.to_global(Vector2(filho.position.x, float(no.get("posicao_y_original_colisor")) + retangulo.end.y)).y)
				else:
					y = maxf(y, base_forma(filho))
		if y != -INF: return y + deslocamento
	# Lula e tentáculos: o Alvo marca a base; Deteccao não define profundidade.
	var alvo := no.get_node_or_null("Alvo/CollisionShape2D") as CollisionShape2D
	if alvo != null and alvo.shape != null: return base_forma(alvo) + deslocamento
	var visual: Node2D = visual_principal(no)
	if visual != null:
		var id: int = visual.get_instance_id()
		if not cache_bases.has(id): cache_bases[id] = base_visual_local(visual)
		return visual.to_global(Vector2(0, float(cache_bases[id]))).y + deslocamento
	return no.global_position.y + deslocamento

func base_forma(forma: CollisionShape2D) -> float:
	var retangulo: Rect2 = forma.shape.get_rect()
	var y: float = -INF
	for p in [retangulo.position, retangulo.position + Vector2(retangulo.size.x,0), retangulo.end, retangulo.position + Vector2(0,retangulo.size.y)]:
		y = maxf(y, forma.to_global(p).y)
	return y

func rect_usado(textura: Texture2D) -> Rect2:
	var id: int = textura.get_instance_id()
	if not cache_texturas.has(id):
		var imagem: Image = textura.get_image()
		cache_texturas[id] = Rect2(imagem.get_used_rect()) if imagem != null else Rect2(Vector2.ZERO,textura.get_size())
	return cache_texturas[id]

func base_visual_local(visual: Node2D) -> float:
	var baixo: float = -INF
	if visual is Sprite2D and visual.texture != null:
		var retangulo: Rect2 = visual.get_rect()
		var usado: Rect2 = rect_usado(visual.texture)
		var altura_textura: float = maxf(visual.texture.get_height(),1)
		baixo = retangulo.position.y + usado.end.y * retangulo.size.y / altura_textura
	elif visual is AnimatedSprite2D and visual.sprite_frames != null:
		var frames: SpriteFrames = visual.sprite_frames
		for animacao in frames.get_animation_names():
			for i in range(frames.get_frame_count(animacao)):
				var textura: Texture2D = frames.get_frame_texture(animacao,i)
				if textura == null: continue
				var usado: Rect2 = rect_usado(textura)
				var inicio: float = -textura.get_height() * 0.5 if visual.centered else 0.0
				baixo = maxf(baixo,inicio + visual.offset.y + usado.end.y)
	return baixo if baixo != -INF else 0.0

func atualizar_ordem() -> void:
	var validos: Array[Node2D] = []
	for no in objetos:
		if is_instance_valid(no) and not no.is_queued_for_deletion(): validos.append(no)
	objetos = validos
	var alturas: Dictionary = {}
	for objeto in objetos:
		alturas[objeto.get_instance_id()] = base_y(objeto)
	objetos.sort_custom(func(a: Node2D,b: Node2D) -> bool:
		var ya: float = alturas[a.get_instance_id()]
		var yb: float = alturas[b.get_instance_id()]
		return a.get_instance_id() < b.get_instance_id() if is_equal_approx(ya,yb) else ya < yb)
	var passo: int = clampi(int(800.0 / maxf(objetos.size(),1)),1,4)
	for i in range(objetos.size()):
		objetos[i].z_as_relative = false
		objetos[i].z_index = mini(100 + i * passo,900)
	for no in efeitos:
		if not is_instance_valid(no): continue
		no.z_as_relative = false
		var tipo: Variant = no.get("tipo")
		no.z_index = 1 if tipo in ["poca","poca_tinta"] else 3000
