extends Node2D
## Zona "Acantilados de Tacana": mapa pintado con agua animada, marea, pozas,
## objetos para recoger, cangrejos, gaviotas, Inés y Brea.
## Todas las coordenadas están en píxeles del mapa (1344 x 664); la capa "escala" lo agranda a la pantalla.

const MAPA := Vector2(1344, 664)
const INICIO := Vector2(498, 306)

## Las reglas del mapa están en capas.png (dibujada a mano, no se adivina por colores):
##   rojo = suelo pisable · verde = agua donde se vadea (interior de las pozas) · azul = profundidad de la marea.
## La zona que cubre la marea está en el canal azul de mascara_agua.png (profundidad: 1 junto al mar).
## Capas de dibujo (de atrás hacia adelante). Todo lo que se agrega al mapa va a una de estas.
enum Capa { FONDO = -20, SUELO = -10, PERSONAJES = 0, FRENTE = 10, CIELO = 20, CONTROL = 30 }

var escala: Node2D
var capa_suelo: Node2D       ## Parches y marcas pintadas en el suelo: siempre debajo de los personajes
var capa_frente: Node2D      ## Cosas que tapan a los personajes (rocas en primer plano)
var capa_cielo: Node2D       ## Gaviotas
var fondo: Sprite2D
var entidades: Node2D
var jugador: Node2D
var brea: Node2D
var hud: CanvasLayer
var noche: CanvasModulate
var luz: PointLight2D
var camara: Camera2D
var _mascara: Image
var _capas: Image
var _objetivos: Array[Node] = []
var _dia_visto := 1
var _durmiendo := false
var _autoguardado := 0.0
var _t := 0.0
# Modo demostración para grabar videos y pruebas automáticas
var _demo := OS.get_cmdline_user_args().has("--demo")
var _demo_ruta: Array[Vector2] = [Vector2(600, 300), Vector2(745, 318), Vector2(770, 345), Vector2(860, 360), Vector2(820, 420), Vector2(560, 470), Vector2(440, 520), Vector2(420, 585), Vector2(300, 360)]
var _demo_espera := 0.0
# Modo prueba en la web (abrir con ?prueba): publica el estado para las pruebas automáticas
var _prueba_web := OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("prueba")


func _ready() -> void:
	Juego.zona_nombre = "Acantilados de Tacana"
	RenderingServer.set_default_clear_color(Color("1d3b4f"))
	escala = Node2D.new()
	add_child(escala)
	_crear_fondo()
	capa_suelo = _nueva_capa("CapaSuelo", Capa.SUELO)
	entidades = _nueva_capa("CapaPersonajes", Capa.PERSONAJES)
	entidades.y_sort_enabled = true
	capa_frente = _nueva_capa("CapaFrente", Capa.FRENTE)
	capa_cielo = _nueva_capa("CapaCielo", Capa.CIELO)
	_crear_puntos()
	_crear_personajes()
	for i in 3:
		_crear_gaviota(Vector2(randf_range(800, 1340), randf_range(30, 280)))
	_reponer_cangrejos()
	noche = CanvasModulate.new()
	add_child(noche)
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.connect("accion_pulsada", _accion)
	hud.connect("fabricar_pedido", _fabricar)
	hud.connect("salir_al_menu", _salir_al_menu)
	get_viewport().size_changed.connect(_ajustar_escala)
	if _prueba_web:
		var reloj := Timer.new()
		reloj.wait_time = 0.2
		reloj.autostart = true
		reloj.process_mode = Node.PROCESS_MODE_ALWAYS  # sigue informando con la mochila abierta (pausa)
		reloj.timeout.connect(_publicar_estado_prueba)
		add_child(reloj)
	_ajustar_escala()
	if OS.get_cmdline_user_args().has("--ver-capas"):
		_mostrar_capas()
	if OS.get_cmdline_user_args().has("--sin-intro"):
		Juego.mostrar_intro = false
	if Juego.mostrar_intro:
		Juego.mostrar_intro = false
		Juego.tiempo = 150.0  # Media mañana, con la marea casi baja
		jugador.set("controles_activos", false)
		var lineas: Array[String] = [
			"Pacífico Sur, 1791.",
			"El Santa Rosalía se partió en dos contra las rocas.",
			"Inés Valdera despertó al pie de los acantilados de una isla que no figura en ningún mapa.",
		]
		hud.call("intro", lineas, _empezar)
	elif Juego.tiempo < 1.0:
		Juego.tiempo = 150.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tiempo="):
			Juego.tiempo = float(arg.trim_prefix("--tiempo="))  # Para pruebas: elegir la hora y la marea
	_dia_visto = Juego.dia_actual()


## Vista de control: tiñe de rojo lo no pisable y de azul el agua (godot ... -- --ver-capas).
func _mostrar_capas() -> void:
	var img := Image.create(_capas.get_width(), _capas.get_height(), false, Image.FORMAT_RGBA8)
	for y in _capas.get_height():
		for x in _capas.get_width():
			var c := _capas.get_pixel(x, y)
			if c.r < 0.5:
				img.set_pixel(x, y, Color(0.8, 0.0, 0.0, 0.45))
			elif c.g > 0.5:
				img.set_pixel(x, y, Color(0.0, 0.4, 1.0, 0.45))
	var s := Sprite2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.centered = false
	s.z_index = Capa.CONTROL
	s.z_as_relative = false
	escala.add_child(s)


func _empezar() -> void:
	jugador.set("controles_activos", true)
	Juego.avisar("Brea está contigo. Busca comida en las pozas antes de que suba la marea.")


func _ajustar_escala() -> void:
	var vista := get_viewport().get_visible_rect().size
	var s := maxf(vista.y / MAPA.y, vista.x / MAPA.x)
	escala.scale = Vector2(s, s)
	if camara != null:
		camara.limit_right = int(MAPA.x * s)
		camara.limit_bottom = int(MAPA.y * s)


func _nueva_capa(nombre: String, z: int) -> Node2D:
	var c := Node2D.new()
	c.name = nombre
	c.z_index = z
	c.z_as_relative = false
	escala.add_child(c)
	return c


func _crear_fondo() -> void:
	fondo = Sprite2D.new()
	fondo.texture = load("res://arte/zonas/acantilados/fondo.png") as Texture2D
	fondo.centered = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/agua.gdshader") as Shader
	var tex_mascara := load("res://arte/zonas/acantilados/mascara_agua.png") as Texture2D
	mat.set_shader_parameter("mascara", tex_mascara)
	fondo.material = mat
	fondo.z_index = Capa.FONDO
	fondo.z_as_relative = false
	escala.add_child(fondo)
	_mascara = tex_mascara.get_image()
	if _mascara.is_compressed():
		_mascara.decompress()
	_capas = (load("res://arte/zonas/acantilados/capas.png") as Texture2D).get_image()
	if _capas.is_compressed():
		_capas.decompress()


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
	]
	for d: Array in lista:
		var p := preload("res://scripts/pixel/punto_interes.gd").new()
		p.set("id_mapa", d[0])
		p.position = d[1]
		p.set("accion", d[2])
		p.set("botin", d[3])
		p.set("reaparece", d[4])
		if d[0] == "poza":
			p.set("mensaje", "Erizos, anémonas y estrellas de mar. Mejor no tocar los erizos.")
		if d[5] != null:
			var info: Array = d[5]
			p.set("parche", _parche(str(info[0]), info[1]))
		escala.add_child(p)
		_objetivos.append(p)


func _crear_personajes() -> void:
	jugador = preload("res://scripts/pixel/jugador_pixel.gd").new()
	jugador.set("zona", self)
	var pos := Juego.pos_jugador
	jugador.position = pos if puede_pisar(pos) else INICIO
	entidades.add_child(jugador)
	camara = Camera2D.new()
	camara.limit_left = 0
	camara.limit_top = 0
	camara.position_smoothing_enabled = true
	camara.position_smoothing_speed = 5.0
	jugador.add_child(camara)
	luz = PointLight2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tl := GradientTexture2D.new()
	tl.gradient = g
	tl.fill = GradientTexture2D.FILL_RADIAL
	tl.fill_from = Vector2(0.5, 0.5)
	tl.fill_to = Vector2(1.0, 0.5)
	luz.texture = tl
	luz.color = Color(1.0, 0.85, 0.6)
	luz.position = Vector2(0, -50)
	jugador.add_child(luz)
	brea = preload("res://scripts/pixel/brea_pixel.gd").new()
	brea.position = jugador.position + Vector2(-40, 4)
	brea.set("objetivo", jugador)
	brea.set("zona", self)
	entidades.add_child(brea)


func _crear_gaviota(pos: Vector2) -> void:
	var gv := preload("res://scripts/pixel/gaviota.gd").new()
	gv.position = pos
	capa_cielo.add_child(gv)


func _reponer_cangrejos() -> void:
	var sitios := [Vector2(840, 440), Vector2(320, 560), Vector2(700, 520), Vector2(1080, 340)]
	var hay := get_tree().get_nodes_in_group("cangrejo").size()
	for i in range(hay, 3):
		var c := preload("res://scripts/pixel/cangrejo_pixel.gd").new()
		c.position = sitios[i]
		c.set("zona", self)
		c.set("jugador", jugador)
		entidades.add_child(c)


# ---------------------------------------------------------------- Reglas del mapa

## Cuánto cubre la marea las zonas inundables (0 = seco, 1 = cubierto).
func inundacion() -> float:
	return smoothstep(0.15, 0.95, Juego.marea()) * 0.9  # nunca cubre hasta el borde de la roca


func _muestra(p: Vector2) -> Color:
	var x := clampi(int(p.x), 0, _capas.get_width() - 1)
	var y := clampi(int(p.y), 0, _capas.get_height() - 1)
	return _capas.get_pixel(x, y)


## Zona que la marea alta puede cubrir (capa azul).
func en_zona_inundable(p: Vector2) -> bool:
	return _muestra(p).b > 0.02


## Si el agua de la marea está cubriendo este punto ahora mismo.
func cubierto_por_marea(p: Vector2) -> bool:
	var b := _muestra(p).b
	return b > 0.02 and b > 1.0 - inundacion() + 0.08  # el agua muy baja de la orilla sí se puede pisar


## Suelo pisable (capa roja) que la marea no esté cubriendo.
func puede_pisar(p: Vector2) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= MAPA.x or p.y >= MAPA.y:
		return false
	return _muestra(p).r > 0.5 and not cubierto_por_marea(p)


## Dentro de una poza (capa verde): ahí Inés se hunde hasta media pierna.
func en_agua(p: Vector2) -> bool:
	return _muestra(p).g > 0.5


# ---------------------------------------------------------------- Bucle

func _process(delta: float) -> void:
	_t += delta
	(fondo.material as ShaderMaterial).set_shader_parameter("inundacion", inundacion())
	if _durmiendo:
		return
	Juego.tiempo += delta
	Juego.pos_jugador = jugador.position
	var b := Juego.luz()
	noche.color = Color(b, b, minf(1.0, b * 1.12))
	luz.enabled = b < 0.85
	luz.texture_scale = 2.2 if Juego.contar("antorcha") > 0 else 1.1
	luz.energy = 0.9 if Juego.contar("antorcha") > 0 else 0.6
	# Si la marea sube con Inés encima de una zona inundable, la empuja a lo seco
	if cubierto_por_marea(jugador.position):
		jugador.position = jugador.position.move_toward(INICIO, 140.0 * delta)
		Juego.cambiar("salud", -2.5 * delta)
	if Juego.dia_actual() != _dia_visto:
		_dia_visto = Juego.dia_actual()
		for o: Node in _objetivos:
			o.call("actualizar")
		_reponer_cangrejos()
	var ctx := {"cerca_fuego": false, "en_refugio": false, "corriendo": jugador.get("corriendo"), "en_agua": en_agua(jugador.position)}
	if Juego.actualizar_indicadores(delta, ctx):
		_desmayo()
	_buscar_objetivos()
	if _demo and bool(jugador.get("controles_activos")):
		_demo_paso(delta)
	if _demo:
		var pp := get_viewport().get_canvas_transform() * jugador.global_position
		print("POS %d %d %d %d" % [Engine.get_process_frames(), int(pp.x), int(pp.y), 1 if bool(jugador.get("en_el_agua")) else 0])
	if Input.is_action_just_pressed("interactuar"):
		_accion()
	_autoguardado += delta
	if _autoguardado > 60.0:
		_autoguardado = 0.0
		Juego.guardar()


var _cercanos: Array[Node] = []


func _buscar_objetivos() -> void:
	var lista: Array = []
	for n: Node in get_tree().get_nodes_in_group("interactuable"):
		var o := n as Node2D
		if o == null or not is_instance_valid(o):
			continue
		var texto := str(o.call("texto_accion"))
		if texto == "":
			continue
		var d := o.position.distance_to(jugador.position)
		if d < 58.0:
			lista.append([d, o])
	lista.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	_cercanos.clear()
	var lineas: Array[String] = []
	for par: Array in lista.slice(0, 2):
		_cercanos.append(par[1])
		lineas.append(str((par[1] as Node).call("texto_accion")))
	var pos_pantalla := Vector2.ZERO
	if not _cercanos.is_empty():
		# El cartel va sobre la cabeza de Inés, a su derecha, para no taparla
		var cabeza := jugador.global_position + Vector2(18, -112) * escala.scale
		pos_pantalla = get_viewport().get_canvas_transform() * cabeza
	hud.call("mostrar_acciones", lineas, pos_pantalla)


func _publicar_estado_prueba() -> void:
	var pj := get_viewport().get_canvas_transform() * jugador.global_position
	var cartel: Control = hud.get("_cartel")
	var r := cartel.get_global_rect() if cartel.visible else Rect2()
	var estado := {
		"vista": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"jugador": [pj.x, pj.y], "vector": [Juego.vector_tactil.x, Juego.vector_tactil.y],
		"cartel": [r.position.x, r.position.y, r.size.x, r.size.y],
		"acciones": _cercanos.map(func(o: Node) -> String: return str(o.call("texto_accion"))),
		"inventario": Juego.inventario,
		"hambre": Juego.ind("hambre"),
		"pausa": get_tree().paused,
		"panel_abierto": bool(hud.call("hay_panel_abierto")),
	}
	var slots: Array = hud.get("_slots")
	if not slots.is_empty():
		var r0 := (slots[0] as Control).get_global_rect()
		estado["casilla0"] = [r0.position.x, r0.position.y, r0.size.x, r0.size.y]
		var rc := (hud.get("_boton_usar") as Control).get_global_rect()
		estado["comer"] = [rc.position.x, rc.position.y, rc.size.x, rc.size.y]
	JavaScriptBridge.eval("window.__marea = %s;" % JSON.stringify(estado))


func _accion(indice: int = 0) -> void:
	if get_tree().paused or _cercanos.is_empty():
		return
	var o := _cercanos[clampi(indice, 0, _cercanos.size() - 1)]
	if is_instance_valid(o):
		if str(o.get("id_mapa")) not in ["cueva", "poza"]:
			jugador.call("accion")  # se agacha a recoger
		o.call("interactuar", self)
		hud.call("refrescar_recetas")


func _demo_paso(delta: float) -> void:
	if _demo_espera > 0.0:
		_demo_espera -= delta
		Juego.vector_tactil = Vector2.ZERO
		return
	if _demo_ruta.is_empty():
		Juego.vector_tactil = Vector2.ZERO
		return
	var meta := _demo_ruta[0]
	var hacia := meta - jugador.position
	if hacia.length() < 8.0:
		_demo_ruta.pop_front()
		Juego.vector_tactil = Vector2.ZERO
		if not _cercanos.is_empty():
			_accion()
			_demo_espera = 1.4
		else:
			_demo_espera = 0.4
	else:
		Juego.vector_tactil = hacia.normalized() * 0.8


func _fabricar(receta_id: String) -> void:
	var r := Datos.receta(receta_id)
	if r.has("construye"):
		Juego.avisar("Aquí la roca es muy irregular para construir. Hazlo en la playa.")
		return
	var res := Juego.fabricar(r)
	Juego.avisar("Fabricaste: %s." % Datos.nombre(str(r["salida"])) if res == "ok" else res)
	hud.call("refrescar_recetas")


func _desmayo() -> void:
	_durmiendo = true
	Juego.registrar("desmayo")
	hud.call("fundido", _reaparecer, "Todo se vuelve oscuro...")


func _reaparecer() -> void:
	jugador.position = INICIO
	brea.position = INICIO + Vector2(-40, 4)
	Juego.perder_mitad_inventario()
	for k: String in ["salud", "hambre", "sed", "energia"]:
		Juego.indicadores[k] = maxf(Juego.ind(k), 40.0)
	Juego.tiempo += 120.0
	_durmiendo = false
	Juego.avisar("Despiertas junto a la cueva. Perdiste parte de lo que llevabas.")


func _salir_al_menu() -> void:
	Juego.guardar()
	get_tree().change_scene_to_file("res://escenas/menu.tscn")
