extends "res://scripts/pixel/zona_base.gd"
## Zona "Acantilados de Tacana": rocas con pozas, marea, objetos para recoger, cangrejos, gaviotas y la cueva.
## Coordenadas en píxeles del mapa (1344 x 664). Las reglas del suelo están en capas.png:
##   rojo = suelo pisable · verde = agua donde se vadea (pozas) · azul = profundidad de la marea.

const MAPA := Vector2(1344, 664)
const INICIO := Vector2(498, 306)
const ENTRADA_PLAYA := Vector2(600, 600)

var capa_frente_parches: Node2D


func _configurar() -> void:
	id_zona = "acantilados"
	nombre_zona = "Acantilados de Tacana"
	ruta_mapa = "res://arte/zonas/acantilados/"
	mapa = MAPA
	inicio = INICIO
	entradas = {"playa": ENTRADA_PLAYA}
	_demo_ruta = [Vector2(600, 300), Vector2(745, 318), Vector2(770, 345), Vector2(860, 360), Vector2(820, 420), Vector2(560, 470), Vector2(440, 520), Vector2(420, 585), Vector2(300, 360)]


func _crear_contenido() -> void:
	_crear_puntos()
	for i in 3:
		var gv := preload("res://scripts/pixel/gaviota.gd").new()
		gv.position = Vector2(randf_range(800, 1340), randf_range(30, 280))
		capa_cielo.add_child(gv)
	_reponer_cangrejos()


func _al_empezar() -> void:
	if Juego.tiempo < 1.0:
		Juego.tiempo = 150.0
	if Juego.completar("acantilados"):
		Juego.avisar("Los acantilados de Tacana. La aguja de la brújula tiembla aquí.")
	else:
		Juego.avisar("Acantilados de Tacana.")


func _parche(nombre: String, pos: Vector2) -> Sprite2D:
	var p := Sprite2D.new()
	p.texture = load("res://arte/zonas/acantilados/parche_%s.png" % nombre) as Texture2D
	p.centered = false
	p.position = pos
	capa_suelo.add_child(p)
	return p


func _crear_puntos() -> void:
	var lista := [
		# id, posición, acción, botín, reaparece, parche [nombre, esquina]
		["madera1", Vector2(318, 352), "Recoger madera", [["rama", 3]], false, ["madera1", Vector2(248, 322)]],
		["madera2", Vector2(272, 614), "Recoger madera", [["rama", 3]], false, ["madera2", Vector2(206, 580)]],
		["cuerda", Vector2(418, 600), "Recoger cuerda", [["cuerda", 1]], false, ["cuerda", Vector2(352, 560)]],
		["barril1", Vector2(812, 336), "Investigar barril", [["galleta", 2], ["tabla", 1]], false, null],
		["barril2", Vector2(421, 500), "Investigar barril", [["agua_hervida", 1], ["galleta", 1]], false, null],
		["mariscos1", Vector2(765, 342), "Buscar mariscos", [["mariscos", 2]], true, null],
		["mariscos2", Vector2(415, 530), "Buscar mariscos", [["mariscos", 2]], true, null],
		["cueva", Vector2(405, 238), "", [], false, null],
		["poza", Vector2(560, 400), "Mirar la poza", [], false, null],
		["piedras_ac", Vector2(650, 470), "Recoger piedras", [["piedra", 2]], true, null],
	]
	for d: Array in lista:
		var p := agregar_punto(d[0], d[1], d[2], d[3], d[4])
		p.set("radio", 58.0)
		if d[0] == "poza":
			p.set("mensaje", "Erizos, anémonas y estrellas de mar. Mejor no tocar los erizos.")
			p.set("solo_mirar", true)
		if d[0] == "cueva":
			p.set("solo_mirar", true)
		if d[5] != null:
			var info: Array = d[5]
			p.set("parche", _parche(str(info[0]), info[1]))
			p.call("actualizar")
	var salida := agregar_punto("sendero_playa", Vector2(600, 630), "Volver a la playa", [], false)
	salida.set("solo_mirar", true)
	salida.set("al_usar", func(_p: Node) -> void: cambiar_zona("playa", "acantilados"))


func _reponer_cangrejos() -> void:
	var sitios := [Vector2(840, 440), Vector2(320, 560), Vector2(700, 520), Vector2(1080, 340)]
	var hay := get_tree().get_nodes_in_group("cangrejo").size()
	for i in range(hay, 3):
		var c := preload("res://scripts/pixel/cangrejo_pixel.gd").new()
		c.position = sitios[i]
		c.set("zona", self)
		c.set("jugador", jugador)
		entidades.add_child(c)


func _nuevo_dia() -> void:
	_reponer_cangrejos()


func _revisar_salidas() -> void:
	# Bajar por la arena del sur lleva de vuelta a la playa del naufragio
	if jugador.position.y > 645.0 and jugador.position.x > 500.0 and jugador.position.x < 720.0:
		cambiar_zona("playa", "acantilados")
