extends "res://scripts/pixel/zona_base.gd"
## Zona "Playa del naufragio" (Parte 1): el casco del Santa Rosalía encallado a escala real, la selva con
## palmeras, cocos, lianas y plátanos, los restos del barco, la marea, la tortuga y las construcciones.
## Mapa de 3000 x 1150 px. Capas lógicas:
##   capas.png    rojo = arena pisable · azul = profundidad de la marea
##   cubierta.png rojo = cubierta pisable (nivel 1) · verde = el palo caído que sirve de rampa

const MAPA := Vector2(3000, 1150)
const INICIO := Vector2(1100, 700)
const ENTRADA_ACANTILADOS := Vector2(2880, 360)

var barco: Sprite2D
var datos_playa: Dictionary = {}
var _cubierta: Image
var _pivotes: Dictionary = {}
var _orden_barco := 819.0
var _tortuga: Node2D
var _intro_activa := false


func _configurar() -> void:
	id_zona = "playa"
	nombre_zona = "Playa del naufragio"
	ruta_mapa = "res://arte/zonas/playa/"
	mapa = MAPA
	inicio = INICIO
	entradas = {"inicio": INICIO, "acantilados": ENTRADA_ACANTILADOS}
	datos_playa = JSON.parse_string(FileAccess.get_file_as_string("res://datos/playa.json")) as Dictionary
	_pivotes = datos_playa["pivotes"]
	_cubierta = _imagen(ruta_mapa + "cubierta.png")
	_demo_ruta = [Vector2(1180, 772), Vector2(1250, 860), Vector2(1536, 850), Vector2(1536, 832), Vector2(1690, 872), Vector2(1940, 612), Vector2(1800, 560), Vector2(1580, 575), Vector2(1940, 612), Vector2(1700, 880), Vector2(1200, 700), Vector2(905, 445), Vector2(770, 330), Vector2(640, 350)]


# ---------------------------------------------------------------- Contenido

func _crear_contenido() -> void:
	_crear_barco()
	_crear_vegetacion()
	_crear_puntos()
	_crear_construcciones()
	for i in 4:
		var gv := preload("res://scripts/pixel/gaviota.gd").new()
		gv.position = Vector2(randf_range(200, 2900), randf_range(40, 600))
		capa_cielo.add_child(gv)
	_reponer_cangrejos()
	_tortuga = preload("res://scripts/pixel/tortuga.gd").new()
	_tortuga.position = Vector2(620, 800)
	_tortuga.set("zona", self)
	entidades.add_child(_tortuga)
	var pv: Array = _pivotes["tortuga0"]
	_tortuga.call("configurar", Vector2(float(pv[0]), float(pv[1])))


func _piv(nombre: String) -> Vector2:
	var p: Array = _pivotes.get(nombre, [0, 0])
	return Vector2(float(p[0]), float(p[1]))


func _crear_barco() -> void:
	var info: Dictionary = datos_playa["barco"]
	var sp: Array = info["sprite_pos"]
	_orden_barco = float(info["orden_y"])
	barco = Sprite2D.new()
	barco.name = "SantaRosalia"
	barco.texture = load(ruta_mapa + "barco.png") as Texture2D
	barco.centered = false
	barco.position = Vector2(float(sp[0]), _orden_barco)
	barco.offset = Vector2(0, float(sp[1]) - _orden_barco)
	entidades.add_child(barco)


## Objetos dibujados sobre la cubierta: hijos del barco para quedar encima de él.
func _sobre_cubierta(nombre: String, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ruta_mapa + "props/%s.png" % nombre) as Texture2D
	s.centered = false
	s.offset = -_piv(nombre)
	s.position = pos - barco.position
	barco.add_child(s)
	return s


## Algunos dibujos se reducen para respetar la escala real (Inés ~1,65 m = 92 px).
const ESCALA_PROP := {"barril": 0.75, "barril_tumbado": 0.75, "caja": 0.9, "caja_rota": 0.9}


func _prop(nombre: String, pos: Vector2) -> Sprite2D:
	var s := sprite_apoyado(ruta_mapa + "props/%s.png" % nombre, _piv(nombre), pos)
	var k: float = ESCALA_PROP.get(nombre, 1.0)
	s.scale = Vector2(k, k)
	return s


func _crear_vegetacion() -> void:
	for d: Array in datos_playa["props"]:
		_prop(str(d[0]), Vector2(float(d[1]), float(d[2])))


func _punto(id: String, pos: Vector2, accion: String, botin: Array, reaparece := false, opciones := {}) -> Node2D:
	var p := agregar_punto(id, pos, accion, botin, reaparece)
	p.set("zona_ref", self)
	for k: String in opciones:
		p.set(k, opciones[k])
	p.call("actualizar")
	return p


func _crear_puntos() -> void:
	var baja := "La marea lo cubre. Espera a que baje."
	# Restos del barco en la playa (4)
	_punto("caja_proa", Vector2(1180, 772), "Abrir la caja", [["galleta", 3], ["yesca", 1]], false, {"es_resto": true, "sprite": _prop("caja", Vector2(1180, 760))})
	_punto("barril_agua", Vector2(960, 712), "Revisar el barril", [["agua_dulce", 2]], false, {"es_resto": true, "sprite": _prop("barril", Vector2(960, 700)), "mensaje": "Agua dulce del barco. Un tesoro."})
	_punto("caja_orilla", Vector2(1300, 912), "Sacar la caja del agua", [["cecina", 2], ["lona", 1]], false, {"es_resto": true, "requiere": "marea_baja", "aviso_requiere": baja, "sprite": _prop("caja_rota", Vector2(1300, 900))})
	_punto("baul_ines", Vector2(2050, 872), "Abrir el baúl azul", [["cuaderno", 1], ["brujula", 1]], false, {"es_resto": true, "requiere": "marea_baja", "aviso_requiere": baja, "sprite": _prop("baul", Vector2(2050, 860)), "mensaje": "¡Es tu baúl! El cuaderno de mapas y la brújula de tu padre siguen ahí."})
	_punto("barril_tumbado", Vector2(700, 832), "Revisar el barril tumbado", [["galleta", 1], ["clavos", 1]], false, {"sprite": _prop("barril_tumbado", Vector2(700, 820))})
	# El barco
	var bod := _punto("bodega", Vector2(1536, 832), "Entrar a la bodega", [], false, {"solo_mirar": true, "requiere": "marea_baja", "aviso_requiere": "El agua entra por el boquete. Espera la marea baja.", "radio": 70.0})
	bod.set("al_usar", _bodega)
	_punto("vela", Vector2(1850, 846), "Cortar la vela", [["lona", 2]], false, {"requiere": "cortante", "aviso_requiere": "La lona es muy gruesa para rasgarla a mano. Necesitas algo con filo."})
	var puntos: Dictionary = (datos_playa["barco"] as Dictionary)["puntos"]
	var pc: Array = puntos["caja_cubierta"]
	_punto("caja_cubierta", Vector2(float(pc[0]), float(pc[1])), "Abrir la caja", [["galleta", 2], ["cecina", 1]], false, {"nivel": 1, "sprite": _sobre_cubierta("caja", Vector2(float(pc[0]), float(pc[1]) - 12))})
	var pe: Array = puntos["escotilla_abierta"]
	_punto("escotilla", Vector2(float(pe[0]), float(pe[1]) + 30), "Bajar por la escotilla", [["yesca", 1], ["cuerda", 2]], false, {"nivel": 1, "mensaje": "Abajo el agua llega a la cintura. Rescatas lo que flota."})
	var pk: Array = puntos["camarote"]
	var cam := _punto("camarote", Vector2(float(pk[0]), float(pk[1])), "Entrar al camarote del capitán", [["navaja", 1], ["agua_dulce", 1]], false, {"nivel": 1, "mensaje": "En la mesa, el diario del capitán Saldías: «Ninguna carta muestra esta isla. La aguja enloquece.»"})
	cam.set("objetivo", "")
	var pt: Array = puntos["timon"]
	_punto("timon", Vector2(float(pt[0]), float(pt[1]) + 20), "Mirar el timón", [], false, {"nivel": 1, "solo_mirar": true, "mensaje": "El timón gira suelto. El Santa Rosalía no volverá a navegar."})
	# Selva y playa
	for p: Array in [[Vector2(380, 380), "palma_a"], [Vector2(640, 350), "palma_b"], [Vector2(905, 445), "palma_c"], [Vector2(2290, 325), "palma_d"]]:
		_punto(p[1], p[0], "Recoger cocos", [["coco", 2]], true)
	_punto("cocos_a", Vector2(445, 412), "Recoger cocos caídos", [["coco", 2]], false, {"sprite": _prop("cocos_suelo", Vector2(445, 412))})
	_punto("cocos_b", Vector2(960, 470), "Recoger cocos caídos", [["coco", 2]], false, {"sprite": _prop("cocos_suelo", Vector2(960, 470))})
	var sin_filo := "Las lianas son duras como cuero. Necesitas algo con filo (busca en el barco o fabrica un cuchillo de piedra)."
	_punto("lianas_a", Vector2(770, 318), "Cortar lianas", [["liana", 2]], true, {"requiere": "cortante", "aviso_requiere": sin_filo, "objetivo": "lianas"})
	_punto("lianas_b", Vector2(1290, 326), "Cortar lianas", [["liana", 2]], true, {"requiere": "cortante", "aviso_requiere": sin_filo, "objetivo": "lianas"})
	_punto("platanos", Vector2(520, 326), "Recoger plátanos", [["platano", 2]], true)
	_punto("lena", Vector2(1010, 548), "Partir leña con el hacha", [["rama", 4]], true, {"requiere": "hacha", "aviso_requiere": "El tronco es grueso. Con un hacha sacarías buena leña."})
	_punto("ramas", Vector2(1080, 560), "Recoger ramas sueltas", [["rama", 2]], true)
	_punto("hojas_a", Vector2(300, 352), "Arrancar hojas de palma", [["hojas", 3]], true)
	_punto("hojas_b", Vector2(1190, 362), "Arrancar hojas de palma", [["hojas", 3]], true)
	_punto("fibra_a", Vector2(560, 490), "Arrancar fibra", [["fibra", 2]], true)
	_punto("fibra_b", Vector2(1395, 367), "Arrancar fibra", [["fibra", 2]], true)
	_punto("piedras", Vector2(240, 600), "Recoger piedras", [["piedra", 3]], true)
	_punto("piedras_b", Vector2(2700, 560), "Recoger piedras", [["piedra", 2]], true)
	_punto("pesca_a", Vector2(480, 985), "Pescar con la lanza", [["pescado_crudo", 1]], true, {"requiere": "lanza", "aviso_requiere": "Ves peces en el agua baja. Con una lanza podrías atraparlos."})
	_punto("pesca_b", Vector2(1000, 950), "Pescar con la lanza", [["pescado_crudo", 1]], true, {"requiere": "lanza", "aviso_requiere": "Ves peces en el agua baja. Con una lanza podrías atraparlos."})
	var sal := _punto("sendero", Vector2(2900, 360), "Ir a los acantilados", [], false, {"solo_mirar": true})
	sal.set("al_usar", func(_p: Node) -> void: cambiar_zona("acantilados", "playa"))


## La bodega: la primera vez se rescatan tablas y provisiones; al fondo, con antorcha, el hacha del carpintero.
func _bodega(_p: Node) -> void:
	if not Juego.flags.get("bodega_1", false):
		var dentro := Juego.agregar("tabla", 3) + Juego.agregar("clavos", 1) + Juego.agregar("galleta", 2)
		Juego.flags["bodega_1"] = true
		Juego.completar("bodega")
		Juego.avisar("La bodega huele a sal y brea. Rescatas tablas, clavos y galletas." + (" (No cupo todo.)" if dentro > 0 else ""))
		Juego.avisar("Al fondo está muy oscuro. Con una antorcha podrías ver más.")
	elif not Juego.flags.get("bodega_2", false):
		if Juego.contar("antorcha") > 0:
			Juego.agregar("hacha", 1)
			Juego.agregar("agua_dulce", 1)
			Juego.flags["bodega_2"] = true
			Juego.avisar("La antorcha ilumina el pañol del carpintero: ¡un hacha! Y un barrilito de agua.")
		else:
			Juego.avisar("El fondo de la bodega está a oscuras. Fabrica una antorcha.")
	else:
		Juego.avisar("Ya no queda nada útil en la bodega.")


func _reponer_cangrejos() -> void:
	var sitios := [Vector2(820, 870), Vector2(1420, 900), Vector2(560, 920), Vector2(2400, 840)]
	var hay := get_tree().get_nodes_in_group("cangrejo").size()
	for i in range(hay, 3):
		var c := preload("res://scripts/pixel/cangrejo_pixel.gd").new()
		c.position = sitios[i]
		c.set("zona", self)
		c.set("jugador", jugador)
		entidades.add_child(c)


func _nuevo_dia() -> void:
	_reponer_cangrejos()


# ---------------------------------------------------------------- Construcciones

func _crear_construcciones() -> void:
	for d: Dictionary in Juego.construcciones:
		if str(d.get("zona", "playa")) == "playa":
			_crear_construccion(d)


func _crear_construccion(d: Dictionary) -> Node2D:
	var c := preload("res://scripts/pixel/construccion_pixel.gd").new()
	c.call("configurar", d, _textura_luz, _pivotes)
	entidades.add_child(c)
	return c


func _fabricar(receta_id: String) -> void:
	var r := Datos.receta(receta_id)
	if not r.has("construye"):
		super._fabricar(receta_id)
		return
	var tipo := str(r["construye"])
	var pos: Vector2 = jugador.position + Vector2(70.0 * float(jugador.get("_mirando")), 6)
	if int(jugador.get("nivel")) != 0 or not puede_pisar(pos) or en_zona_inundable(pos) or en_zona_inundable(jugador.position):
		Juego.avisar("Busca arena seca, lejos de la marea y fuera del barco.")
		return
	for n: Node in get_tree().get_nodes_in_group(tipo):
		if (n as Node2D).position.distance_to(pos) < 400.0:
			Juego.avisar("Ya tienes una %s cerca." % ("fogata" if tipo == "fogata" else "construcción"))
			return
	var res := Juego.fabricar(r)
	if res != "construir":
		Juego.avisar(res)
		return
	var d := {"tipo": tipo, "x": pos.x, "y": pos.y, "combustible": 0.6 if tipo == "fogata" else 0.0, "zona": "playa"}
	Juego.construcciones.append(d)
	_crear_construccion(d)
	hud.call("cerrar_paneles")
	if tipo == "fogata":
		Juego.completar("fogata")
		Juego.avisar("Con la yesca, la fogata prende enseguida. Aquí puedes cocinar y hervir agua." if Juego.contar("yesca") > 0 else "Frotando palos, por fin prende la fogata.")
	else:
		Juego.completar("refugio")
		Juego.avisar("El refugio está listo. Cuando caiga la tarde, duerme en él.")
	Juego.guardar()


func _cerca(grupo: String, radio: float, solo_encendida: bool) -> bool:
	for n: Node in get_tree().get_nodes_in_group(grupo):
		var c := n as Node2D
		if c.position.distance_to(jugador.position) < radio and (not solo_encendida or bool(c.call("encendida"))):
			return true
	return false


func _contexto() -> Dictionary:
	return {"cerca_fuego": _cerca("fogata", 170.0, true), "en_refugio": _cerca("refugio", 120.0, false)}


func dormir() -> void:
	_durmiendo = true
	jugador.set("controles_activos", false)
	hud.call("fundido", _despertar, "Inés duerme con Brea acurrucada a su lado...")


func _despertar() -> void:
	var ciclo := Juego.duracion_ciclo()
	var dia := Juego.dia_actual()
	var objetivo_t := float(dia) * ciclo  # 6:00 del día siguiente
	if Juego.hora() < 6.0:
		objetivo_t = float(dia - 1) * ciclo + ciclo
	var horas := (objetivo_t - Juego.tiempo) / ciclo * 24.0
	Juego.tiempo = objetivo_t + 1.0
	for c: Dictionary in Juego.construcciones:
		if str(c["tipo"]) == "fogata":
			c["combustible"] = maxf(0.0, float(c["combustible"]) - 0.4)
	Juego.cambiar("energia", 60.0)
	Juego.cambiar("animo", 10.0)
	Juego.cambiar("hambre", -minf(25.0, horas * 2.0))
	Juego.cambiar("sed", -minf(30.0, horas * 2.5))
	var texto := Juego.escribir_entrada()
	_durmiendo = false
	jugador.set("controles_activos", true)
	Juego.completar("dormir")
	Juego.guardar()
	hud.call("mostrar_diario_nuevo")
	if Juego.objetivos_cumplidos() >= Juego.OBJETIVOS.size() and not Juego.flags.get("parte1_fin", false):
		Juego.flags["parte1_fin"] = true
		Juego.guardar()
		hud.call("fin_de_parte", texto)


# ---------------------------------------------------------------- Reglas: suelo, cubierta y rampa

func _cub(p: Vector2) -> Color:
	var x := clampi(int(p.x), 0, _cubierta.get_width() - 1)
	var y := clampi(int(p.y), 0, _cubierta.get_height() - 1)
	return _cubierta.get_pixel(x, y)


func _en_rampa(p: Vector2) -> bool:
	return _cub(p).g > 0.5


func en_cubierta(p: Vector2) -> bool:
	return _cub(p).r > 0.5


func puede_pisar(p: Vector2, nivel: int = 0) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= mapa.x or p.y >= mapa.y:
		return false
	var c := _cub(p)
	if c.g > 0.5:
		return true                       # el palo caído está por encima del agua
	if nivel == 1:
		return c.r > 0.5
	return super.puede_pisar(p)


func _lugar_seco() -> Vector2:
	# El punto seco más cercano hacia la selva
	var p: Vector2 = jugador.position
	for i in 40:
		p += Vector2(0, -12)
		if puede_pisar(p) and not en_zona_inundable(p):
			return p
	return inicio


func _process(delta: float) -> void:
	super._process(delta)
	if jugador == null:
		return
	# Cambio de nivel: al pisar la cubierta se sube; al bajar del palo a la arena, se baja
	var p: Vector2 = jugador.position
	var en_rampa := _en_rampa(p)
	if en_cubierta(p) and not en_rampa:
		if int(jugador.get("nivel")) == 0:
			jugador.set("nivel", 1)
			Juego.completar("cubierta")
	elif not en_rampa and int(jugador.get("nivel")) == 1 and not en_cubierta(p):
		jugador.set("nivel", 0)
	var arriba := int(jugador.get("nivel")) == 1 or en_rampa
	jugador.z_index = 2 if arriba else 0
	# Si Inés pasa por detrás del casco, el barco se vuelve translúcido para no perderla de vista
	var detras := not arriba and p.x > 1260.0 and p.x < 2760.0 and p.y < _borde_lejano(p.x) + 6.0
	barco.modulate.a = move_toward(barco.modulate.a, 0.45 if detras else 1.0, delta * 3.0)


## Borde del casco más alejado de la cámara, en el suelo: más arriba de esta línea Inés queda detrás del barco.
func _borde_lejano(x: float) -> float:
	var t := clampf((x - 1250.0) / 330.0, 0.0, 1.0)
	return _orden_barco - 4.0 - 285.0 * sqrt(t) * 0.95


func _revisar_salidas() -> void:
	if jugador.position.x > 2965.0 and jugador.position.y > 290.0 and jugador.position.y < 430.0:
		cambiar_zona("acantilados", "playa")


# ---------------------------------------------------------------- Inicio de la partida

func _al_empezar() -> void:
	if not Juego.mostrar_intro:
		Juego.avisar(nombre_zona + ".")
		return
	Juego.mostrar_intro = false
	Juego.tiempo = 150.0  # media mañana, con la marea baja
	jugador.position = INICIO
	jugador.set("controles_activos", false)
	jugador.call("tumbar", true)
	brea.position = INICIO + Vector2(-140, 30)
	brea.set("objetivo", null)
	_intro_activa = true
	if ResourceLoader.exists("res://videos/inicio.ogv"):
		hud.call("reproducir_video", "res://videos/inicio.ogv", _escena_inicial)
	else:
		_escena_inicial()


## Primera escena: la cámara recorre el casco del Santa Rosalía y baja hasta Inés, que despierta en la arena.
func _escena_inicial() -> void:
	camara.position_smoothing_enabled = false
	camara.position = (Vector2(1950, 560) - INICIO)
	var tw := create_tween()
	tw.tween_callback(func() -> void: hud.call("subtitulo", "Pacífico Sur, 1791. La tormenta arrojó al bergantín Santa Rosalía contra una isla desconocida.", 4.5))
	tw.tween_interval(1.0)
	tw.tween_property(camara, "position", (Vector2(1500, 600) - INICIO), 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: hud.call("subtitulo", "Inés Valdera, cartógrafa del barco, abre los ojos en la arena.", 4.0))
	tw.tween_property(camara, "position", Vector2.ZERO, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: brea.set("objetivo", jugador))
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void: jugador.call("tumbar", false))
	tw.tween_interval(1.4)
	tw.tween_callback(_fin_intro)


func _fin_intro() -> void:
	_intro_activa = false
	camara.position_smoothing_enabled = true
	jugador.set("controles_activos", true)
	hud.call("subtitulo", "«Brea... estás viva. Tengo una sed terrible. El barco... quizá quede algo útil.»", 4.5)
	Juego.avisar("Objetivo: " + Juego.objetivo_actual())
