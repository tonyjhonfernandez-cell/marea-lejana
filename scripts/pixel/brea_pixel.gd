extends Node2D
## Brea en pixel art, animada por piezas (cuerpo y patas): sigue a Inés, no se mete al agua
## (la espera en la orilla) y avisa si la marea sube con ella en zona inundable.

const OFFSET := Vector2(-27, -48)
const CADERA_TRAS := Vector2(17, 39)
const CADERA_DELA := Vector2(36, 39)

var objetivo: Node2D
var zona: Node
var _t := 0.0
var _fase := 0.0
var _figura: Node2D
var _cuerpo: Sprite2D
var _tras: Sprite2D
var _dela: Sprite2D
var _aviso := 0.0
var _maullo := 0.0
var _andando := false


func _ready() -> void:
	_figura = Node2D.new()
	add_child(_figura)
	_tras = _pieza("brea_patas_tras", CADERA_TRAS)
	_dela = _pieza("brea_patas_dela", CADERA_DELA)
	_cuerpo = _pieza("brea_cuerpo", Vector2.ZERO)


func _pieza(nombre: String, pivote: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load("res://arte/personajes/%s.png" % nombre) as Texture2D
	s.centered = false
	s.offset = -pivote
	s.position = OFFSET + pivote
	s.set_meta("base", s.position)
	_figura.add_child(s)
	return s


func _process(delta: float) -> void:
	_t += delta
	_aviso = maxf(0.0, _aviso - delta)
	_maullo = maxf(0.0, _maullo - delta)
	if objetivo == null:
		return
	var lado := -40.0 if float(objetivo.get("_mirando")) > 0.0 else 40.0
	var meta := objetivo.position + Vector2(lado, 4)
	if zona != null and not bool(zona.call("puede_pisar", meta)):
		meta = objetivo.position + Vector2(-lado, 4)
	var antes := position
	var dist := position.distance_to(meta)
	if dist > 10.0:
		var siguiente := position.move_toward(meta, minf(dist * 3.0, 260.0) * delta)
		# A los gatos no les gusta el agua: se queda en la orilla
		var mojado := zona != null and bool(zona.call("en_agua", siguiente))
		if not mojado:
			position = siguiente
		elif _maullo <= 0.0 and bool(objetivo.get("en_el_agua")):
			Juego.avisar("Brea te espera en la orilla. No piensa mojarse.")
			_maullo = 20.0
	var movido := position.distance_to(antes)
	_andando = movido > 0.05
	if absf(position.x - antes.x) > 0.05:
		_figura.scale.x = -1.0 if position.x < antes.x else 1.0  # La gata mira a la derecha en el dibujo
	_fase += movido * 0.22
	var giro := sin(_fase) * 0.38 if _andando else 0.0
	_tras.rotation = giro
	_dela.rotation = -giro
	var bote := absf(sin(_fase)) * 1.2 if _andando else sin(_t * 2.5) * 0.4
	_cuerpo.position = (_cuerpo.get_meta("base") as Vector2) + Vector2(0, -bote)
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
