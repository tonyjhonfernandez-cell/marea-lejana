extends Node2D
## Brea en pixel art: sigue a Inés a su lado y avisa si la marea sube con ella en zona inundable.

var objetivo: Node2D
var zona: Node
var _t := 0.0
var _sprite: Sprite2D
var _aviso := 0.0


func _ready() -> void:
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://arte/personajes/brea_pixel.png") as Texture2D
	_sprite.centered = false
	_sprite.offset = Vector2(-27, -48)
	add_child(_sprite)


func _process(delta: float) -> void:
	_t += delta
	_aviso = maxf(0.0, _aviso - delta)
	if objetivo == null:
		return
	var lado := -40.0 if float(objetivo.get("_mirando")) > 0.0 else 40.0
	var meta := objetivo.position + Vector2(lado, 4)
	if zona != null and not bool(zona.call("puede_pisar", meta)):
		meta = objetivo.position + Vector2(-lado, 4)
	var dist := position.distance_to(meta)
	var andando := dist > 10.0
	if andando:
		var antes := position.x
		position = position.move_toward(meta, minf(dist * 3.0, 260.0) * delta)
		if absf(position.x - antes) > 0.05:
			_sprite.flip_h = position.x < antes  # La gata mira a la derecha en el dibujo
		_sprite.position.y = -absf(sin(_t * 12.0)) * 1.5
	else:
		_sprite.position.y = 0.0
	if zona != null and Juego.marea_subiendo() and bool(zona.call("en_zona_inundable", objetivo.position)) and _aviso <= 0.0:
		Juego.avisar("¡Brea maúlla! La marea está subiendo.")
		_aviso = 12.0
	queue_redraw()


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var ang := TAU * i / 16.0
		pts.append(Vector2(cos(ang) * 16.0, sin(ang) * 4.5 - 1.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.28))
