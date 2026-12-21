extends CharacterBody2D
## Inés Valdera: movimiento en 8 direcciones con teclado o joystick táctil.

const VELOCIDAD := 230.0
const VELOCIDAD_CORRER := 360.0

var corriendo := false
var andando := false
var controles_activos := true
var _t := 0.0
var _mirando := 1.0
var _visual: Node2D


func _ready() -> void:
	var forma := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 13.0
	forma.shape = c
	forma.position = Vector2(0, -6)
	add_child(forma)
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_visual = Node2D.new()
	_visual.draw.connect(_dibujar)
	add_child(_visual)


func _physics_process(delta: float) -> void:
	_t += delta
	var dir := Vector2.ZERO
	if controles_activos:
		dir = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
		if dir == Vector2.ZERO:
			dir = Juego.vector_tactil
	corriendo = Input.is_action_pressed("correr") or Juego.vector_tactil.length() > 0.95
	corriendo = corriendo and dir != Vector2.ZERO and Juego.ind("energia") > 5.0
	var vel := VELOCIDAD_CORRER if corriendo else VELOCIDAD
	if Juego.ind("energia") <= 0.0:
		vel *= 0.6
	# En el agua se avanza más lento
	if position.y > Juego.linea_costa():
		vel *= 0.6
	velocity = dir.limit_length(1.0) * vel
	move_and_slide()
	andando = dir != Vector2.ZERO
	if absf(dir.x) > 0.1:
		_mirando = signf(dir.x)
	_visual.scale.x = _mirando
	_visual.queue_redraw()


func _dibujar() -> void:
	Dibujo.dibujar(_visual, "ines", _t, {"andando": andando})
