extends Sprite2D
## Gaviota que vuela sobre el mar aleteando y planeando; da la vuelta al salir del mapa.

var velocidad := 55.0
var direccion := 1.0
var _t := 0.0
var _base_y := 0.0


func _ready() -> void:
	texture = load("res://arte/personajes/gaviota.png") as Texture2D
	z_index = 40
	_t = randf() * 10.0
	_base_y = position.y
	velocidad = randf_range(38.0, 70.0)
	direccion = 1.0 if randf() > 0.5 else -1.0


func _process(delta: float) -> void:
	_t += delta
	position.x += velocidad * direccion * delta
	position.y = _base_y + sin(_t * 0.9) * 14.0
	# Aleteo: a ratos bate las alas, a ratos planea
	var bate := sin(_t * 0.7) > -0.2
	scale = Vector2(direccion * -1.0, 1.0 + (sin(_t * 11.0) * 0.28 if bate else 0.0))
	if position.x > 1420.0:
		direccion = -1.0
		_base_y = randf_range(20.0, 300.0)
	elif position.x < 760.0:
		direccion = 1.0
		_base_y = randf_range(20.0, 300.0)
