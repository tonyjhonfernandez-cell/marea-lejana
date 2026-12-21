class_name Dibujo
extends RefCounted
## Arte provisional dibujado por código.
## Si existe una imagen en /arte con el nombre esperado, se usa la imagen en su lugar.

const RUTAS := {
	"ines": "res://arte/personajes/ines.png",
	"brea": "res://arte/personajes/brea.png",
	"palmera": "res://arte/objetos/palmera.png",
	"roca": "res://arte/objetos/roca.png",
	"arbusto": "res://arte/objetos/arbusto_palma.png",
	"ramas": "res://arte/objetos/ramas_suelo.png",
	"piedras": "res://arte/objetos/piedras_suelo.png",
	"restos": "res://arte/objetos/restos_barco.png",
	"casco": "res://arte/objetos/casco_hundido.png",
	"cofre": "res://arte/objetos/cofre_barco.png",
	"cangrejo": "res://arte/personajes/cangrejo.png",
	"fogata": "res://arte/objetos/fogata.png",
	"refugio": "res://arte/objetos/refugio_hojas.png",
}

static var _cache: Dictionary = {}

const SOMBRA := Color(0.0, 0.0, 0.0, 0.18)


## Textura del arte final si ya existe; null si todavía no.
static func textura(tipo: String) -> Texture2D:
	if _cache.has(tipo):
		return _cache[tipo] as Texture2D
	var tex: Texture2D = null
	var ruta: String = RUTAS.get(tipo, "")
	if ruta != "" and ResourceLoader.exists(ruta):
		tex = load(ruta) as Texture2D
	_cache[tipo] = tex
	return tex


static func elipse(ci: CanvasItem, centro: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(centro + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


## Dibuja el objeto "tipo" con su base en (0, 0). t = tiempo para animar.
static func dibujar(ci: CanvasItem, tipo: String, t: float = 0.0, extra: Dictionary = {}) -> void:
	var tex := textura(tipo)
	if tex != null:
		elipse(ci, Vector2.ZERO, tex.get_width() * 0.3, 8.0, SOMBRA)
		ci.draw_texture(tex, Vector2(-tex.get_width() / 2.0, -tex.get_height()))
		return
	match tipo:
		"ines": _ines(ci, t, extra)
		"brea": _brea(ci, t, extra)
		"palmera": _palmera(ci, t, extra)
		"roca": _roca(ci)
		"arbusto": _arbusto(ci)
		"ramas": _ramas(ci)
		"piedras": _piedras(ci)
		"restos": _restos(ci)
		"casco": _casco(ci)
		"cofre": _cofre(ci, extra)
		"cangrejo": _cangrejo(ci, t)
		"fogata": _fogata(ci, t, extra)
		"refugio": _refugio(ci)


static func _ines(ci: CanvasItem, t: float, extra: Dictionary) -> void:
	var andando: bool = extra.get("andando", false)
	var bob := sin(t * 12.0) * 2.5 if andando else 0.0
	var paso := sin(t * 12.0) * 6.0 if andando else 0.0
	elipse(ci, Vector2(0, 0), 18, 7, SOMBRA)
	# Piernas
	ci.draw_rect(Rect2(-9, -26 + paso * 0.2, 7, 24), Color("5b4636"))
	ci.draw_rect(Rect2(2, -26 - paso * 0.2, 7, 24), Color("5b4636"))
	# Chaqueta azul gastada
	var cuerpo := PackedVector2Array([Vector2(-15, -26), Vector2(15, -26), Vector2(12, -62 + bob), Vector2(-12, -62 + bob)])
	ci.draw_colored_polygon(cuerpo, Color("2e5f8a"))
	ci.draw_line(Vector2(0, -60 + bob), Vector2(0, -28), Color("234a6b"), 2.0)
	# Brazos
	ci.draw_line(Vector2(-14, -58 + bob), Vector2(-18, -34 - paso * 0.3), Color("2e5f8a"), 6.0)
	ci.draw_line(Vector2(14, -58 + bob), Vector2(18, -34 + paso * 0.3), Color("2e5f8a"), 6.0)
	# Cuaderno de cuero al costado
	ci.draw_rect(Rect2(12, -46 + bob, 9, 12), Color("7a4a2a"))
	# Cabeza y trenza
	ci.draw_circle(Vector2(0, -74 + bob), 12.0, Color("c99572"))
	ci.draw_arc(Vector2(0, -76 + bob), 12.0, PI, TAU, 16, Color("3a2418"), 7.0)
	ci.draw_line(Vector2(-9, -72 + bob), Vector2(-14, -44 + bob), Color("3a2418"), 5.0)
	ci.draw_circle(Vector2(4, -74 + bob), 1.8, Color("2a1a12"))


static func _brea(ci: CanvasItem, t: float, extra: Dictionary) -> void:
	var andando: bool = extra.get("andando", false)
	var cola := sin(t * 4.0) * 0.4
	elipse(ci, Vector2.ZERO, 14, 5, SOMBRA)
	var negro := Color("1c1c22")
	elipse(ci, Vector2(0, -12), 14, 9, negro)
	ci.draw_circle(Vector2(12, -22), 8.0, negro)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(7, -27), Vector2(9, -36), Vector2(13, -28)]), negro)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(13, -28), Vector2(17, -35), Vector2(18, -26)]), negro)
	ci.draw_circle(Vector2(14, -23), 1.8, Color("f0b030"))
	var base := Vector2(-13, -14)
	ci.draw_line(base, base + Vector2(-10, -14).rotated(cola), negro, 4.0)
	if andando:
		var p := sin(t * 14.0) * 3.0
		ci.draw_line(Vector2(-6, -6), Vector2(-6 + p, 0), negro, 3.0)
		ci.draw_line(Vector2(6, -6), Vector2(6 - p, 0), negro, 3.0)


static func _palmera(ci: CanvasItem, t: float, extra: Dictionary) -> void:
	var con_cocos: bool = extra.get("cocos", true)
	var mece := sin(t * 1.3 + extra.get("fase", 0.0)) * 3.0
	elipse(ci, Vector2(10, 0), 40, 10, SOMBRA)
	var tronco := Color("8a6038")
	for i in 7:
		var y0 := -i * 22.0
		var x0 := sin(i * 0.35) * 6.0 + mece * i / 7.0
		ci.draw_rect(Rect2(x0 - 8, y0 - 22, 16, 22), tronco.darkened(0.08 * (i % 2)))
	var copa := Vector2(mece + 4, -158)
	var verde := Color("3f8a3a")
	var verde2 := Color("57a64c")
	for a in [-2.6, -2.0, -1.2, -0.4, 0.4]:
		var ang: float = a
		var punta := copa + Vector2(cos(ang), sin(ang) * 0.6 + 0.35) * 78.0
		var medio := copa + Vector2(cos(ang), sin(ang) * 0.6) * 40.0 + Vector2(0, -10)
		ci.draw_colored_polygon(PackedVector2Array([copa, medio + Vector2(0, -8), punta, medio + Vector2(0, 8)]), verde if int(ang * 10) % 2 == 0 else verde2)
	if con_cocos:
		ci.draw_circle(copa + Vector2(-6, 8), 6.0, Color("6e4523"))
		ci.draw_circle(copa + Vector2(6, 10), 6.0, Color("6e4523"))


static func _roca(ci: CanvasItem) -> void:
	elipse(ci, Vector2(0, 2), 34, 9, SOMBRA)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-32, 0), Vector2(-24, -26), Vector2(-4, -38), Vector2(20, -30), Vector2(32, -4), Vector2(18, 4)]), Color("7f8186"))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-24, -26), Vector2(-4, -38), Vector2(6, -22), Vector2(-14, -16)]), Color("9a9ca1"))


static func _arbusto(ci: CanvasItem) -> void:
	elipse(ci, Vector2.ZERO, 26, 7, SOMBRA)
	for i in 7:
		var a := -PI + 0.15 + i * (PI - 0.3) / 6.0
		ci.draw_line(Vector2.ZERO, Vector2(cos(a) * 32.0, sin(a) * 28.0), Color("5c9a3e"), 6.0)
	ci.draw_circle(Vector2(0, -4), 6.0, Color("c9b26b"))


static func _ramas(ci: CanvasItem) -> void:
	elipse(ci, Vector2.ZERO, 22, 5, SOMBRA)
	ci.draw_line(Vector2(-22, -2), Vector2(18, -8), Color("8b6540"), 5.0)
	ci.draw_line(Vector2(-14, -10), Vector2(22, 0), Color("9b7046"), 4.0)
	ci.draw_line(Vector2(4, -6), Vector2(10, -16), Color("8b6540"), 3.0)


static func _piedras(ci: CanvasItem) -> void:
	elipse(ci, Vector2.ZERO, 20, 5, SOMBRA)
	elipse(ci, Vector2(-8, -5), 10, 7, Color("8d8f93"))
	elipse(ci, Vector2(8, -4), 8, 6, Color("a3a5a9"))
	elipse(ci, Vector2(1, -11), 7, 5, Color("7c7e82"))


static func _restos(ci: CanvasItem) -> void:
	elipse(ci, Vector2.ZERO, 34, 7, SOMBRA)
	ci.draw_set_transform(Vector2.ZERO, -0.15, Vector2.ONE)
	ci.draw_rect(Rect2(-34, -10, 60, 10), Color("7a5a3c"))
	ci.draw_set_transform(Vector2.ZERO, 0.2, Vector2.ONE)
	ci.draw_rect(Rect2(-20, -20, 48, 9), Color("8c6a48"))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	ci.draw_circle(Vector2(10, -6), 2.0, Color("3c3c3c"))


static func _casco(ci: CanvasItem) -> void:
	var madera := Color("5e4129")
	var oscuro := Color("3e2a19")
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-150, 0), Vector2(-120, -70), Vector2(80, -80), Vector2(150, -20), Vector2(120, 10)]), madera)
	for i in 6:
		var y := -10.0 - i * 12.0
		ci.draw_line(Vector2(-140 + i * 5, y), Vector2(130 - i * 4, y - 6), oscuro, 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-30, -78), Vector2(10, -80), Vector2(-5, -40), Vector2(-40, -50)]), Color(0.1, 0.07, 0.05, 0.7))
	ci.draw_line(Vector2(-60, -76), Vector2(-90, -190), Color("4a331f"), 8.0)
	ci.draw_line(Vector2(-90, -190), Vector2(-60, -150), Color("4a331f"), 4.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-88, -180), Vector2(-40, -150), Vector2(-70, -120)]), Color(0.85, 0.82, 0.72, 0.85))


static func _cofre(ci: CanvasItem, extra: Dictionary) -> void:
	var abierto: bool = extra.get("abierto", false)
	elipse(ci, Vector2.ZERO, 26, 6, SOMBRA)
	ci.draw_rect(Rect2(-24, -26, 48, 26), Color("6b4a2b"))
	ci.draw_rect(Rect2(-24, -26, 48, 26), Color("3f2a17"), false, 2.0)
	if abierto:
		ci.draw_rect(Rect2(-24, -44, 48, 14), Color("5a3d22"))
	else:
		ci.draw_rect(Rect2(-26, -34, 52, 10), Color("7d5733"))
		ci.draw_rect(Rect2(-4, -30, 8, 10), Color("c9a548"))


static func _cangrejo(ci: CanvasItem, t: float) -> void:
	var p := sin(t * 18.0) * 3.0
	var rojo := Color("d4643a")
	elipse(ci, Vector2.ZERO, 16, 4, SOMBRA)
	for i in 3:
		var x := -6.0 + i * 6.0
		ci.draw_line(Vector2(x - 2, -8), Vector2(x - 12, -2 + p), rojo.darkened(0.2), 2.0)
		ci.draw_line(Vector2(x + 2, -8), Vector2(x + 12, -2 - p), rojo.darkened(0.2), 2.0)
	elipse(ci, Vector2(0, -10), 12, 8, rojo)
	ci.draw_circle(Vector2(-14, -16), 5.0, rojo)
	ci.draw_circle(Vector2(14, -16), 5.0, rojo)
	ci.draw_circle(Vector2(-4, -18), 2.0, Color.BLACK)
	ci.draw_circle(Vector2(4, -18), 2.0, Color.BLACK)


static func _fogata(ci: CanvasItem, t: float, extra: Dictionary) -> void:
	var encendida: bool = extra.get("encendida", true)
	elipse(ci, Vector2.ZERO, 30, 9, Color(0.1, 0.08, 0.06, 0.4))
	for i in 8:
		var a := TAU * i / 8.0
		ci.draw_circle(Vector2(cos(a) * 24.0, sin(a) * 8.0 - 2.0), 6.0, Color("85878b"))
	ci.draw_line(Vector2(-16, -4), Vector2(14, -10), Color("6a4a2c"), 6.0)
	ci.draw_line(Vector2(-14, -10), Vector2(16, -3), Color("5a3d22"), 6.0)
	if encendida:
		var f := 1.0 + sin(t * 9.0) * 0.12 + sin(t * 17.0) * 0.06
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -6), Vector2(0, -46 * f), Vector2(14, -6)]), Color("e8742a"))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(-8, -6), Vector2(2, -32 * f), Vector2(9, -6)]), Color("f6c544"))


static func _refugio(ci: CanvasItem) -> void:
	elipse(ci, Vector2(0, 2), 90, 18, SOMBRA)
	var palo := Color("6a4a2c")
	ci.draw_line(Vector2(-70, 0), Vector2(-40, -90), palo, 7.0)
	ci.draw_line(Vector2(70, 0), Vector2(40, -90), palo, 7.0)
	ci.draw_line(Vector2(-46, -88), Vector2(46, -88), palo, 6.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-80, 0), Vector2(-44, -96), Vector2(44, -96), Vector2(80, 0), Vector2(40, -20), Vector2(-40, -20)]), Color("4f8f3f"))
	for i in 5:
		var y := -20.0 - i * 16.0
		ci.draw_line(Vector2(-74 + i * 7, y), Vector2(74 - i * 7, y), Color("3b7030"), 2.0)
	ci.draw_colored_polygon(PackedVector2Array([Vector2(-30, 0), Vector2(-24, -36), Vector2(24, -36), Vector2(30, 0)]), Color(0.12, 0.1, 0.06, 0.55))
