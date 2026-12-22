extends Node2D
## Inés en pixel art, animada por piezas (piernas, cuerpo y bastón):
## camina, corre, respira, se agacha a recoger y se hunde en las pozas con ondas y salpicaduras.

const VELOCIDAD := 118.0         ## Píxeles del mapa por segundo
const VELOCIDAD_CORRER := 182.0
const OFFSET := Vector2(-36, -101)   ## Esquina del dibujo respecto a los pies
const CADERA_IZQ := Vector2(25, 70)  ## Pivotes en píxeles del dibujo
const CADERA_DER := Vector2(40, 70)
const MANO := Vector2(56, 50)
const CINTURA := Vector2(32, 72)    ## El cuerpo se inclina desde aquí
const LARGO_PIERNA := 31.0
const HUNDIMIENTO := 18.0        ## Cuánto se hunde dentro de una poza

var corriendo := false
var andando := false
var en_el_agua := false
var controles_activos := true
var nivel := 0                   ## 0 = suelo, 1 = cubierta del barco
var _tumbada := 0.0              ## 0 = de pie, 1 = acostada en la arena (inicio de la partida)
var _tumbar_meta := 0.0
var zona: Node                   ## Debe tener puede_pisar(pos) y en_agua(pos)
var _mirando := 1.0
var _t := 0.0
var _fase := 0.0
var _hundido := 0.0
var _agachado := 0.0             ## Tiempo restante de la animación de recoger
var _figura: Node2D
var _cuerpo: Sprite2D
var _pierna_izq: Sprite2D
var _pierna_der: Sprite2D
var _baston: Sprite2D
var _ondas: Node2D
var _gotas: Array[Dictionary] = []
var _anillos: Array[Dictionary] = []
var _material: ShaderMaterial


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/sumergido.gdshader") as Shader
	_figura = Node2D.new()
	add_child(_figura)
	_pierna_der = _pieza("ines_pierna_der", CADERA_DER)
	_pierna_izq = _pieza("ines_pierna_izq", CADERA_IZQ)
	_cuerpo = _pieza("ines_cuerpo", CINTURA)
	_baston = _pieza("ines_baston", MANO)
	_ondas = Node2D.new()
	_ondas.draw.connect(_dibujar_ondas)
	add_child(_ondas)


## Cada pieza gira alrededor de su pivote (cadera o mano).
func _pieza(nombre: String, pivote: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://arte/personajes/%s.png" % nombre) as Texture2D
	s.centered = false
	s.offset = -pivote
	s.position = OFFSET + pivote
	s.material = _material
	s.set_meta("base", s.position)
	_figura.add_child(s)
	return s


## Acostarla en la arena (true) o que se levante despacio (false).
func tumbar(si: bool) -> void:
	_tumbar_meta = 1.0 if si else 0.0
	if si:
		_tumbada = 1.0


## Animación de agacharse para recoger algo.
func accion() -> void:
	_agachado = 0.5


func _physics_process(delta: float) -> void:
	_t += delta
	var dir := Vector2.ZERO
	if controles_activos and _agachado <= 0.0:
		dir = Input.get_vector("mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo")
		if dir == Vector2.ZERO:
			dir = Juego.vector_tactil
	dir = dir.limit_length(1.0)
	corriendo = (Input.is_action_pressed("correr") or Juego.vector_tactil.length() > 0.95) and dir != Vector2.ZERO and Juego.ind("energia") > 5.0
	en_el_agua = zona != null and bool(zona.call("en_agua", position))
	if en_el_agua:
		corriendo = false
	var vel := VELOCIDAD_CORRER if corriendo else VELOCIDAD
	if Juego.ind("energia") <= 0.0:
		vel *= 0.6
	if en_el_agua:
		vel *= 0.5
	var paso := dir * vel * delta
	var antes := position
	if paso != Vector2.ZERO and zona != null:
		var nuevo := position + paso
		if bool(zona.call("puede_pisar", nuevo, nivel)):
			position = nuevo
		elif bool(zona.call("puede_pisar", position + Vector2(paso.x, 0), nivel)):
			position += Vector2(paso.x, 0)
		elif bool(zona.call("puede_pisar", position + Vector2(0, paso.y), nivel)):
			position += Vector2(0, paso.y)
	var movido := position.distance_to(antes)
	andando = movido > 0.01
	if absf(dir.x) > 0.15:
		_mirando = signf(dir.x)
	# El ciclo de pasos avanza según lo que realmente se movió (así no "patina")
	_fase += movido * (0.115 if not corriendo else 0.085)
	_hundido = move_toward(_hundido, HUNDIMIENTO if en_el_agua else 0.0, 60.0 * delta)
	_agachado = maxf(0.0, _agachado - delta)
	_animar(delta)
	_actualizar_agua(delta, movido)
	queue_redraw()
	_ondas.queue_redraw()


func _animar(_delta: float) -> void:
	_figura.scale.x = _mirando
	var amplitud := 0.0
	var bote := 0.0
	var inclinacion := 0.0
	if andando:
		amplitud = 0.46 if corriendo else 0.32
		bote = absf(sin(_fase)) * (3.0 if corriendo else 2.0)
		inclinacion = 0.07 if corriendo else 0.02
	else:
		_fase = lerpf(_fase, roundf(_fase / PI) * PI, 0.2)  # junta los pies al parar
		bote = sin(_t * 2.2) * 0.6  # respiración
	var giro := sin(_fase) * amplitud
	_aplicar_pose(giro, bote, inclinacion, _progreso_agachado())
	_tumbada = move_toward(_tumbada, _tumbar_meta, _delta * 0.9)
	if _tumbada > 0.0:
		var t := smoothstep(0.0, 1.0, _tumbada)
		_figura.rotation = lerpf(inclinacion, -PI / 2.0, t)
		_figura.position = Vector2(lerpf(0.0, 46.0, t), lerpf(0.0, -4.0, t))
	else:
		_figura.position = Vector2.ZERO


## Progreso del gesto de recoger: 0 = de pie, 1 = inclinada del todo (sube y baja en 0,5 s).
func _progreso_agachado() -> float:
	return sin(PI * (1.0 - _agachado / 0.5)) if _agachado > 0.0 else 0.0


## Coloca las piezas. Regla: los pies nunca dejan el suelo y el bastón sigue a la mano.
## Recoger = inclinarse desde la cintura abriendo un poco las piernas (sin aplastarlas).
func _aplicar_pose(giro: float, bote: float, inclinacion: float, p: float) -> void:
	var abre := p * 0.22                       # piernas un poco abiertas al inclinarse
	var giro_izq := giro + abre
	var giro_der := -giro - abre
	# Bajar la cadera lo justo para que el pie más girado siga apoyado
	var caida := LARGO_PIERNA * (1.0 - cos(maxf(absf(giro_izq), absf(giro_der))))
	var cadera_y := _hundido + caida
	_pierna_izq.rotation = giro_izq
	_pierna_der.rotation = giro_der
	_pierna_izq.scale = Vector2.ONE
	_pierna_der.scale = Vector2.ONE
	_pierna_izq.position = (_pierna_izq.get_meta("base") as Vector2) + Vector2(0, cadera_y)
	_pierna_der.position = (_pierna_der.get_meta("base") as Vector2) + Vector2(0, cadera_y)
	var rot_cuerpo := p * 0.5
	_cuerpo.rotation = rot_cuerpo
	_cuerpo.position = (_cuerpo.get_meta("base") as Vector2) + Vector2(0, cadera_y + bote * (1.0 - p))
	# La mano gira con el cuerpo alrededor de la cintura; el bastón cuelga de ella
	var mano := (MANO - CINTURA).rotated(rot_cuerpo) + CINTURA + OFFSET + Vector2(0, cadera_y + bote * (1.0 - p))
	_baston.position = mano
	_baston.rotation = -giro * 0.3 + rot_cuerpo * 0.6
	_figura.rotation = inclinacion


## Para las pruebas: pies, cintura y mano en coordenadas de la figura con una pose dada.
func pose_para_prueba(fase: float, corre: bool, anda: bool, agachado: float, hundido: float) -> Dictionary:
	_fase = fase
	corriendo = corre
	andando = anda
	_hundido = hundido
	var amplitud := (0.46 if corre else 0.32) if anda else 0.0
	var bote := absf(sin(fase)) * (3.0 if corre else 2.0) if anda else 0.0
	_aplicar_pose(sin(fase) * amplitud, bote, 0.0, agachado)
	var pies: Array[Vector2] = []
	for pierna: Sprite2D in [_pierna_izq, _pierna_der]:
		pies.append(pierna.position + Vector2(0, LARGO_PIERNA).rotated(pierna.rotation))
	var mano_cuerpo := _cuerpo.position + (MANO - CINTURA).rotated(_cuerpo.rotation)
	return {"pies": pies, "mano_cuerpo": mano_cuerpo, "mano_baston": _baston.position, "cintura": _cuerpo.position}


func _actualizar_agua(delta: float, movido: float) -> void:
	var escala := global_scale.y
	var superficie := global_position.y + (_hundido - HUNDIMIENTO - 1.0) * escala if _hundido > 0.5 else 100000.0
	_material.set_shader_parameter("agua_y", superficie)
	if en_el_agua:
		if movido > 0.01 and randf() < 0.5:
			_gotas.append({"p": Vector2(randf_range(-14, 14), -2), "v": Vector2(randf_range(-30, 30), randf_range(-70, -40)), "vida": 0.5})
		if (movido > 0.01 and fmod(_t, 0.35) < delta) or (movido <= 0.01 and fmod(_t, 1.1) < delta):
			_anillos.append({"r": 12.0, "vida": 1.0})
	for g: Dictionary in _gotas:
		g["v"] = (g["v"] as Vector2) + Vector2(0, 220) * delta
		g["p"] = (g["p"] as Vector2) + (g["v"] as Vector2) * delta
		g["vida"] = float(g["vida"]) - delta
	for a: Dictionary in _anillos:
		a["r"] = float(a["r"]) + 18.0 * delta
		a["vida"] = float(a["vida"]) - delta * 0.9
	_gotas = _gotas.filter(func(g: Dictionary) -> bool: return float(g["vida"]) > 0.0)
	_anillos = _anillos.filter(func(a: Dictionary) -> bool: return float(a["vida"]) > 0.0)


static func _elipse(ci: CanvasItem, centro: Vector2, rx: float, ry: float, desde: float, hasta: float, color: Color, ancho: float) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var a := lerpf(desde, hasta, i / 16.0)
		pts.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, color, ancho)


## Sombra en seco; en el agua, la mitad trasera de la onda (queda detrás de Inés).
func _draw() -> void:
	if _hundido < 0.5:
		var pts := PackedVector2Array()
		for i in 20:
			var ang := TAU * i / 20.0
			pts.append(Vector2(cos(ang) * 20.0, sin(ang) * 6.0 - 1.0))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.32))
	else:
		var a := _hundido / HUNDIMIENTO
		_elipse(self, Vector2(0, -1), 17.0, 4.5, PI, TAU, Color(0.80, 0.93, 0.97, 0.45 * a), 1.0)


## Delante de Inés: mitad frontal de la onda, anillos que se abren y gotas que salpican.
func _dibujar_ondas() -> void:
	if _hundido < 0.5 and _gotas.is_empty() and _anillos.is_empty():
		return
	var a := _hundido / HUNDIMIENTO
	_elipse(_ondas, Vector2(0, -1), 17.0, 4.5, 0.0, PI, Color(0.82, 0.94, 0.98, 0.6 * a), 1.1)
	for an: Dictionary in _anillos:
		var r := float(an["r"])
		_elipse(_ondas, Vector2(0, -1), r, r * 0.28, 0.0, TAU, Color(0.80, 0.93, 0.97, 0.32 * float(an["vida"]) * a), 0.9)
	for g: Dictionary in _gotas:
		_ondas.draw_circle(g["p"] as Vector2, 1.3, Color(0.9, 0.97, 1.0, clampf(float(g["vida"]) * 2.0, 0.0, 1.0)))
