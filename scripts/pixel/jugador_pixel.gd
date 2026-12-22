extends Node2D
## Inés en pixel art: se mueve por la zona respetando dónde se puede pisar.
## Camina moviendo las botas por separado y con un leve balanceo.

const VELOCIDAD := 118.0        ## Píxeles del mapa por segundo
const VELOCIDAD_CORRER := 182.0
const OFFSET := Vector2(-36, -101)  ## Los pies quedan en el origen

var corriendo := false
var andando := false
var controles_activos := true
var zona: Node                  ## Debe tener puede_pisar(pos) y en_agua(pos)
var _mirando := 1.0
var _t := 0.0
var _figura: Node2D
var _cuerpo: Sprite2D
var _bota_izq: Sprite2D
var _bota_der: Sprite2D


func _ready() -> void:
	_figura = Node2D.new()
	add_child(_figura)
	_bota_izq = _sprite("res://arte/personajes/ines_bota_izq.png")
	_bota_der = _sprite("res://arte/personajes/ines_bota_der.png")
	_cuerpo = _sprite("res://arte/personajes/ines_cuerpo.png")


func _sprite(ruta: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ruta) as Texture2D
	s.centered = false
	s.offset = OFFSET
	_figura.add_child(s)
	return s


func _physics_process(delta: float) -> void:
	_t += delta
	var dir := Vector2.ZERO
	if controles_activos:
		dir = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
		if dir == Vector2.ZERO:
			dir = Juego.vector_tactil
	dir = dir.limit_length(1.0)
	corriendo = (Input.is_action_pressed("correr") or Juego.vector_tactil.length() > 0.95) and dir != Vector2.ZERO and Juego.ind("energia") > 5.0
	var vel := VELOCIDAD_CORRER if corriendo else VELOCIDAD
	if Juego.ind("energia") <= 0.0:
		vel *= 0.6
	if zona != null and bool(zona.call("en_agua", position)):
		vel *= 0.55  # Dentro de una poza se avanza despacio
	var paso := dir * vel * delta
	if paso != Vector2.ZERO and zona != null:
		var nuevo := position + paso
		if bool(zona.call("puede_pisar", nuevo)):
			position = nuevo
		elif bool(zona.call("puede_pisar", position + Vector2(paso.x, 0))):
			position += Vector2(paso.x, 0)
		elif bool(zona.call("puede_pisar", position + Vector2(0, paso.y))):
			position += Vector2(0, paso.y)
	andando = dir != Vector2.ZERO
	if absf(dir.x) > 0.15:
		_mirando = signf(dir.x)
	_animar()
	queue_redraw()


func _animar() -> void:
	_figura.scale.x = _mirando
	if andando:
		var f := _t * (14.0 if corriendo else 10.0)
		var a := sin(f)
		_bota_izq.position = Vector2(a * 2.0, -maxf(0.0, a) * 3.0)
		_bota_der.position = Vector2(-a * 2.0, -maxf(0.0, -a) * 3.0)
		_cuerpo.position.y = -absf(a) * 1.5
		_figura.rotation = sin(f) * 0.025
	else:
		_bota_izq.position = Vector2.ZERO
		_bota_der.position = Vector2.ZERO
		_cuerpo.position.y = sin(_t * 2.0) * 0.6  # respiración
		_figura.rotation = 0.0


func _draw() -> void:
	var pts := PackedVector2Array()
	for i in 20:
		var ang := TAU * i / 20.0
		pts.append(Vector2(cos(ang) * 20.0, sin(ang) * 6.0 - 1.0))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.32))
