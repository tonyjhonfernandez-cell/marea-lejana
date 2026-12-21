extends Node2D
## Cangrejo: camina de lado por la orilla y huye si la protagonista se acerca corriendo.

var _t := 0.0
var _destino := Vector2.ZERO
var _espera := 0.0
var jugador: Node2D


func _ready() -> void:
	add_to_group("interactuable")
	_t = randf() * 10.0
	_nuevo_destino()


func _nuevo_destino() -> void:
	var costa := Juego.linea_costa()
	_destino = Vector2(clampf(position.x + randf_range(-220, 220), 120, 3080), randf_range(costa - 220, costa - 30))
	_espera = randf_range(0.5, 2.5)


func _process(delta: float) -> void:
	_t += delta
	var vel := 60.0
	if jugador != null:
		var dist := position.distance_to(jugador.position)
		var corriendo: bool = jugador.get("corriendo")
		if dist < 140.0 and corriendo:
			# Huye en dirección contraria
			_destino = position + (position - jugador.position).normalized() * 160.0
			vel = 170.0
	if _espera > 0.0 and vel < 100.0:
		_espera -= delta
	else:
		position = position.move_toward(_destino, vel * delta)
		if position.distance_to(_destino) < 4.0:
			_nuevo_destino()
	# Nunca se queda bajo el agua profunda
	position.y = minf(position.y, Juego.linea_costa() + 20.0)
	position.x = clampf(position.x, 60.0, 3140.0)
	queue_redraw()


func texto_accion() -> String:
	return "Atrapar cangrejo"


func interactuar(_mundo: Node) -> void:
	if Juego.agregar("cangrejo_crudo", 1) > 0:
		Juego.avisar("La mochila está llena.")
		return
	Juego.registrar("cangrejo")
	Juego.registrar("recolectado")
	Juego.avisar("¡Atrapaste un cangrejo!")
	queue_free()


func _draw() -> void:
	Dibujo.dibujar(self, "cangrejo", _t)
