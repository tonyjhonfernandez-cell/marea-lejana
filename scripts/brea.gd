extends Node2D
## Brea, la gata del barco: sigue a Inés y avisa cuando sube la marea.

var objetivo: Node2D
var _t := 0.0
var _andando := false
var _aviso_cooldown := 0.0


func _process(delta: float) -> void:
	_t += delta
	_aviso_cooldown = maxf(0.0, _aviso_cooldown - delta)
	if objetivo == null:
		return
	var lado := -46.0 if objetivo.get("_mirando") == 1.0 else 46.0
	var meta := objetivo.position + Vector2(lado, 10)
	var dist := position.distance_to(meta)
	_andando = dist > 20.0
	if _andando:
		position = position.move_toward(meta, minf(dist * 3.0, 420.0) * delta)
		scale.x = signf(meta.x - position.x) if absf(meta.x - position.x) > 2.0 else scale.x
	# Avisa si la marea sube y la protagonista está metida en la zona que se inunda
	if Juego.marea_subiendo() and objetivo.position.y > Juego.linea_costa() - 60.0 and _aviso_cooldown <= 0.0:
		Juego.avisar("¡Brea maúlla! La marea está subiendo.")
		_aviso_cooldown = 12.0
	queue_redraw()


func _draw() -> void:
	Dibujo.dibujar(self, "brea", _t, {"andando": _andando})
