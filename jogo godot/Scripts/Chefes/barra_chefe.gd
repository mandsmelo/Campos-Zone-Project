extends CanvasLayer
# Reutilizada pelos dois chefes, sem título por padrão.
@export var alvo: Node
@export var cor: Color = Color(1.0, 0.73, 0.16)
@export var largura: float = 340.0
@export var altura: float = 16.0
@export var margem_superior: float = 26.0
@export var texto_titulo: String = ""
@export var cena_titulo: PackedScene
var barra: ProgressBar
var titulo: Label
var visual_titulo: Control
func _ready() -> void:
	layer = 32
	barra = ProgressBar.new()
	barra.show_percentage = false
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.1, 0.12, 0.16, 0.96)
	fundo.border_color = Color(0.75, 0.77, 0.82)
	fundo.set_border_width_all(2)
	fundo.set_corner_radius_all(3)
	var preenchimento := StyleBoxFlat.new()
	preenchimento.bg_color = cor
	preenchimento.set_corner_radius_all(2)
	barra.add_theme_stylebox_override("background", fundo)
	barra.add_theme_stylebox_override("fill", preenchimento)
	add_child(barra)
	if cena_titulo != null:
		var instancia: Node = cena_titulo.instantiate()
		if instancia is Control:
			visual_titulo = instancia as Control
			add_child(visual_titulo)
		else:
			instancia.free()
	if visual_titulo == null and not texto_titulo.is_empty():
		titulo = Label.new()
		titulo.text = texto_titulo
		titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		titulo.add_theme_font_size_override("font_size", 14)
		add_child(titulo)
func _process(_delta: float) -> void:
	if not is_instance_valid(alvo) or not alvo.has_method("obter_vida_chefe"):
		hide()
		return
	var dados: Vector2i = alvo.call("obter_vida_chefe")
	barra.max_value = maxi(dados.y, 1)
	barra.value = maxi(dados.x, 0)
	var viewport: Vector2 = get_viewport().get_visible_rect().size
	var w: float = minf(largura, viewport.x * 0.45)
	barra.position = Vector2((viewport.x - w) * 0.5, margem_superior)
	barra.size = Vector2(w, altura)
	if is_instance_valid(titulo):
		titulo.position = barra.position - Vector2(0, 22)
		titulo.size.x = w
	if is_instance_valid(visual_titulo):
		visual_titulo.position = barra.position - Vector2(0, visual_titulo.size.y + 4)
