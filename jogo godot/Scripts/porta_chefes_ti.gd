extends "res://Scripts/porta_generica.gd"
# Visual provisório opcional. Pode continuar usando seu sprite de porta.
func _process(_delta: float) -> void:
	queue_redraw()
func _draw() -> void:
	if is_instance_valid(sprite_porta): return
	draw_rect(Rect2(-14,-22,28,44), Color(0.12,0.3,0.24) if aberta else Color(0.24,0.22,0.2))
	draw_rect(Rect2(-14,-22,28,44),Color(0.7,0.7,0.65),false,2)
	draw_circle(Vector2(8,0),2,Color(1,0.8,0.2))
