extends Node2D
## Cangrejo en pixel art: camina de lado por las rocas y huye si Inés llega corriendo.

var zona: Node
var jugador: Node2D
var _t := 0.0
var _destino := Vector2.ZERO
var _espera := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	add_to_group("interactuable")
	add_to_group("cangrejo")
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://arte/personajes/cangrejo_pixel.png") as Texture2D
	_sprite.centered = false
	_sprite.offset = Vector2(-22, -26)
	_sprite.scale = Vector2(0.8, 0.8)
	add_child(_sprite)
	_t = randf() * 10.0
	_nuevo_destino()


func _nuevo_destino() -> void:
	for i in 12:
		var p := position + Vector2(randf_range(-120, 120), randf_range(-30, 30))
		if zona == null or bool(zona.call("puede_pisar", p)):
			_destino = p
			break
	_espera = randf_range(0.6, 2.8)


func _process(delta: float) -> void:
	_t += delta
	var vel := 38.0
	if jugador != null and bool(jugador.get("corriendo")) and position.distance_to(jugador.position) < 90.0:
		var huida := position + (position - jugador.position).normalized() * 70.0
		if zona == null or bool(zona.call("puede_pisar", huida)):
			_destino = huida
			_espera = 0.0
		vel = 110.0
	if _espera > 0.0:
		_espera -= delta
		_sprite.position = Vector2.ZERO
	else:
		position = position.move_toward(_destino, vel * delta)
		_sprite.position = Vector2(0, -absf(sin(_t * 24.0)) * 1.0)
		if position.distance_to(_destino) < 2.0:
			_nuevo_destino()
	queue_redraw()


func texto_accion() -> String:
	return "Atrapar cangrejo"


func interactuar(_zona: Node) -> void:
	if Juego.agregar("cangrejo_crudo", 1) > 0:
		Juego.avisar("La mochila está llena.")
		return
	Juego.registrar("cangrejo")
	Juego.registrar("recolectado")
	Juego.avisar("¡Atrapaste un cangrejo!")
	queue_free()


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 12:
		var ang := TAU * i / 12.0
		pts.append(Vector2(cos(ang) * 13.0, sin(ang) * 3.5))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.25))
