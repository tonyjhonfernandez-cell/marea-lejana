extends Node2D
## Base común de las zonas pintadas (playa, acantilados...): capas de dibujo, reglas del mapa leídas de
## capas.png, Inés, Brea, la interfaz, el reloj, la marea, la luz, las acciones y el modo de prueba web.
## Cada zona hija define su mapa y su contenido en _configurar() y _crear_contenido().

## Capas de dibujo (de atrás hacia adelante). Todo lo que se agrega al mapa va a una de estas.
enum Capa { FONDO = -20, SUELO = -10, PERSONAJES = 0, FRENTE = 10, CIELO = 20, CONTROL = 30 }
## Alto de referencia: con él Inés se ve del mismo tamaño en todas las zonas.
const ALTO_REFERENCIA := 664.0
const ANCHO_REFERENCIA := 1344.0
const RADIO_ACCION := 62.0

var id_zona := ""
var nombre_zona := ""
var ruta_mapa := ""                ## Carpeta con fondo.png, mascara_agua.png y capas.png
var mapa := Vector2(1344, 664)
var inicio := Vector2.ZERO         ## Lugar seguro donde reaparecer
var entradas: Dictionary = {}      ## id de entrada -> posición

var escala: Node2D
var capa_suelo: Node2D
var entidades: Node2D
var capa_frente: Node2D
var capa_cielo: Node2D
var fondo: Sprite2D
var jugador: Node2D
var brea: Node2D
var hud: CanvasLayer
var noche: CanvasModulate
var luz: PointLight2D
var camara: Camera2D
var _capas: Image
var _objetivos: Array[Node] = []
var _dia_visto := 1
var _durmiendo := false
var _cambiando := false
var _t := 0.0
var _cercanos: Array[Node] = []
var _textura_luz: Texture2D
var _demo := OS.get_cmdline_user_args().has("--demo")
var _demo_ruta: Array[Vector2] = []
var _demo_espera := 0.0
var _prueba_web := OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("prueba")


# ---------------------------------------------------------------- Para las zonas hijas

func _configurar() -> void:
	pass


func _crear_contenido() -> void:
	pass


## Se llama al final de _ready (intro, avisos...).
func _al_empezar() -> void:
	pass


## Contexto para los indicadores (fuego, refugio...).
func _contexto() -> Dictionary:
	return {"cerca_fuego": false, "en_refugio": false}


func _revisar_salidas() -> void:
	pass


func _fabricar(receta_id: String) -> void:
	var r := Datos.receta(receta_id)
	if r.has("construye"):
		Juego.avisar("Aquí no se puede construir. Hazlo en la arena de la playa.")
		return
	var res := Juego.fabricar(r)
	Juego.avisar("Fabricaste: %s." % Datos.nombre(str(r["salida"])) if res == "ok" else res)
	hud.call("refrescar_recetas")


# ---------------------------------------------------------------- Construcción de la escena

func _ready() -> void:
	_configurar()
	Juego.zona = id_zona
	Juego.zona_nombre = nombre_zona
	Juego.en_partida = true
	RenderingServer.set_default_clear_color(Color("1d3b4f"))
	_textura_luz = _crear_textura_luz()
	escala = Node2D.new()
	add_child(escala)
	_crear_fondo()
	capa_suelo = _nueva_capa("CapaSuelo", Capa.SUELO)
	entidades = _nueva_capa("CapaPersonajes", Capa.PERSONAJES)
	entidades.y_sort_enabled = true
	capa_frente = _nueva_capa("CapaFrente", Capa.FRENTE)
	capa_cielo = _nueva_capa("CapaCielo", Capa.CIELO)
	_crear_personajes()
	_crear_contenido()
	noche = CanvasModulate.new()
	add_child(noche)
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.connect("accion_pulsada", _accion)
	hud.connect("fabricar_pedido", _fabricar)
	hud.connect("salir_al_menu", _salir_al_menu)
	get_viewport().size_changed.connect(_ajustar_escala)
	Juego.ajustes_cambiados.connect(_aplicar_ajustes)
	if _prueba_web:
		var reloj := Timer.new()
		reloj.wait_time = 0.2
		reloj.autostart = true
		reloj.process_mode = Node.PROCESS_MODE_ALWAYS
		reloj.timeout.connect(_publicar_estado_prueba)
		add_child(reloj)
	_ajustar_escala()
	_aplicar_ajustes()
	if OS.get_cmdline_user_args().has("--ver-capas"):
		_mostrar_capas()
	if OS.get_cmdline_user_args().has("--sin-intro"):
		Juego.mostrar_intro = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tiempo="):
			Juego.tiempo = float(arg.trim_prefix("--tiempo="))
		if arg.begins_with("--ir="):  # Para capturas: --ir=x,y[,nivel]
			var v := arg.trim_prefix("--ir=").split(",")
			jugador.position = Vector2(float(v[0]), float(v[1]))
			if v.size() > 2:
				jugador.set("nivel", int(v[2]))
			brea.position = jugador.position + Vector2(-40, 4)
			camara.reset_smoothing()
	_dia_visto = Juego.dia_actual()
	_al_empezar()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--dar="):  # Para capturas y pruebas: --dar=coco:2,navaja:1
			for par: String in arg.trim_prefix("--dar=").split(","):
				var kv := par.split(":")
				Juego.agregar(kv[0], int(kv[1]) if kv.size() > 1 else 1)
		if arg.begins_with("--abrir="):
			hud.call("alternar_panel", arg.trim_prefix("--abrir="))
	Juego.guardar()


func _exit_tree() -> void:
	Juego.en_partida = false


func _crear_textura_luz() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tl := GradientTexture2D.new()
	tl.gradient = g
	tl.fill = GradientTexture2D.FILL_RADIAL
	tl.fill_from = Vector2(0.5, 0.5)
	tl.fill_to = Vector2(1.0, 0.5)
	return tl


func _nueva_capa(nombre: String, z: int) -> Node2D:
	var c := Node2D.new()
	c.name = nombre
	c.z_index = z
	c.z_as_relative = false
	escala.add_child(c)
	return c


func _crear_fondo() -> void:
	fondo = Sprite2D.new()
	fondo.texture = load(ruta_mapa + "fondo.png") as Texture2D
	fondo.centered = false
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/agua.gdshader") as Shader
	mat.set_shader_parameter("mascara", load(ruta_mapa + "mascara_agua.png") as Texture2D)
	fondo.material = mat
	fondo.z_index = Capa.FONDO
	fondo.z_as_relative = false
	escala.add_child(fondo)
	_capas = _imagen(ruta_mapa + "capas.png")


func _imagen(ruta: String) -> Image:
	var img := (load(ruta) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	return img


func _crear_personajes() -> void:
	jugador = preload("res://scripts/pixel/jugador_pixel.gd").new()
	jugador.set("zona", self)
	var pos := Juego.pos_jugador
	if Juego.entrada != "" and entradas.has(Juego.entrada):
		pos = entradas[Juego.entrada]
	Juego.entrada = ""
	jugador.position = pos if puede_pisar(pos) else inicio
	entidades.add_child(jugador)
	camara = Camera2D.new()
	camara.limit_left = 0
	camara.limit_top = 0
	camara.position_smoothing_enabled = true
	camara.position_smoothing_speed = 5.0
	jugador.add_child(camara)
	luz = PointLight2D.new()
	luz.texture = _textura_luz
	luz.color = Color(1.0, 0.85, 0.6)
	luz.position = Vector2(0, -50)
	jugador.add_child(luz)
	brea = preload("res://scripts/pixel/brea_pixel.gd").new()
	brea.position = jugador.position + Vector2(-40, 4)
	if not puede_pisar(brea.position):
		brea.position = jugador.position
	brea.set("objetivo", jugador)
	brea.set("zona", self)
	entidades.add_child(brea)


func _ajustar_escala() -> void:
	var vista := get_viewport().get_visible_rect().size
	var s := maxf(vista.y / ALTO_REFERENCIA, vista.x / ANCHO_REFERENCIA)
	escala.scale = Vector2(s, s)
	if camara != null:
		camara.limit_right = int(mapa.x * s)
		camara.limit_bottom = int(mapa.y * s)
		camara.reset_smoothing()


func _aplicar_ajustes() -> void:
	if fondo != null and fondo.material != null:
		(fondo.material as ShaderMaterial).set_shader_parameter("fuerza_mar", 1.8 if bool(Juego.ajuste("efectos_agua")) else 0.0)
		(fondo.material as ShaderMaterial).set_shader_parameter("fuerza_pozas", 0.7 if bool(Juego.ajuste("efectos_agua")) else 0.0)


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


## Sprite con el punto de apoyo (pies) en el origen, para que el orden por Y funcione.
func sprite_apoyado(ruta: String, pivote: Vector2, pos: Vector2, padre: Node = null) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ruta) as Texture2D
	s.centered = false
	s.offset = -pivote
	s.position = pos
	(padre if padre != null else entidades).add_child(s)
	return s


func agregar_punto(id: String, pos: Vector2, accion: String, botin: Array, reaparece: bool = false) -> Node2D:
	var p := preload("res://scripts/pixel/punto_interes.gd").new()
	p.set("id_mapa", id)
	p.position = pos
	p.set("accion", accion)
	p.set("botin", botin)
	p.set("reaparece", reaparece)
	escala.add_child(p)
	_objetivos.append(p)
	return p


# ---------------------------------------------------------------- Reglas del mapa

## Cuánto cubre la marea las zonas inundables (0 = seco, 1 = cubierto).
func inundacion() -> float:
	return smoothstep(0.15, 0.95, Juego.marea()) * 0.9


func _muestra(p: Vector2) -> Color:
	var x := clampi(int(p.x), 0, _capas.get_width() - 1)
	var y := clampi(int(p.y), 0, _capas.get_height() - 1)
	return _capas.get_pixel(x, y)


func en_zona_inundable(p: Vector2) -> bool:
	return _muestra(p).b > 0.02


func cubierto_por_marea(p: Vector2) -> bool:
	var b := _muestra(p).b
	return b > 0.02 and b > 1.0 - inundacion() + 0.08


## Suelo pisable (capa roja) que la marea no esté cubriendo. nivel 1 = sobre la cubierta de un barco.
func puede_pisar(p: Vector2, _nivel: int = 0) -> bool:
	if p.x < 0.0 or p.y < 0.0 or p.x >= mapa.x or p.y >= mapa.y:
		return false
	return _muestra(p).r > 0.5 and not cubierto_por_marea(p)


func en_agua(p: Vector2) -> bool:
	return _muestra(p).g > 0.5


# ---------------------------------------------------------------- Bucle

func _process(delta: float) -> void:
	_t += delta
	(fondo.material as ShaderMaterial).set_shader_parameter("inundacion", inundacion())
	if _durmiendo or _cambiando:
		return
	Juego.tiempo += delta
	Juego.pos_jugador = jugador.position
	var b := Juego.luz()
	noche.color = Color(b, b, minf(1.0, b * 1.12))
	luz.enabled = b < 0.85
	luz.texture_scale = 2.2 if Juego.contar("antorcha") > 0 else 1.1
	luz.energy = 0.9 if Juego.contar("antorcha") > 0 else 0.6
	if cubierto_por_marea(jugador.position) and int(jugador.get("nivel")) == 0 and not _en_rampa(jugador.position):
		jugador.position = jugador.position.move_toward(_lugar_seco(), 140.0 * delta)
		Juego.cambiar("salud", -2.5 * delta)
	if Juego.dia_actual() != _dia_visto:
		_dia_visto = Juego.dia_actual()
		for o: Node in _objetivos:
			if is_instance_valid(o):
				o.call("actualizar")
		_nuevo_dia()
	var ctx := _contexto()
	ctx["corriendo"] = jugador.get("corriendo")
	ctx["en_agua"] = en_agua(jugador.position)
	if Juego.actualizar_indicadores(delta, ctx):
		_desmayo()
	_buscar_objetivos()
	_revisar_salidas()
	if _demo and bool(jugador.get("controles_activos")):
		_demo_paso(delta)
	if _demo:
		var pp := get_viewport().get_canvas_transform() * jugador.global_position
		print("POS %d %d %d %d" % [Engine.get_process_frames(), int(pp.x), int(pp.y), 1 if bool(jugador.get("en_el_agua")) else 0])
	if Input.is_action_just_pressed("interactuar"):
		_accion()


func _en_rampa(_p: Vector2) -> bool:
	return false


func _lugar_seco() -> Vector2:
	return inicio


func _nuevo_dia() -> void:
	pass


func _buscar_objetivos() -> void:
	var lista: Array = []
	for n: Node in get_tree().get_nodes_in_group("interactuable"):
		var o := n as Node2D
		if o == null or not is_instance_valid(o) or not o.is_inside_tree():
			continue
		if o.get_parent() != escala and o.get_parent() != entidades:
			continue
		var texto := str(o.call("texto_accion"))
		if texto == "":
			continue
		if o.has_method("nivel_requerido") and int(o.call("nivel_requerido")) != int(jugador.get("nivel")):
			continue
		var radio := RADIO_ACCION
		if o.get("radio") != null:
			radio = float(o.get("radio"))
		var d := o.position.distance_to(jugador.position)
		if d < radio:
			lista.append([d, o])
	lista.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	_cercanos.clear()
	var lineas: Array[String] = []
	for par: Array in lista.slice(0, 2):
		_cercanos.append(par[1])
		lineas.append(str((par[1] as Node).call("texto_accion")))
	var pos_pantalla := Vector2.ZERO
	if not _cercanos.is_empty():
		var cabeza := jugador.global_position + Vector2(18, -112) * escala.scale
		pos_pantalla = get_viewport().get_canvas_transform() * cabeza
	hud.call("mostrar_acciones", lineas, pos_pantalla)


func _accion(indice: int = 0) -> void:
	if get_tree().paused or _cercanos.is_empty() or not bool(jugador.get("controles_activos")):
		return
	var o := _cercanos[clampi(indice, 0, _cercanos.size() - 1)]
	if is_instance_valid(o):
		var mirar: bool = o.get("solo_mirar") != null and bool(o.get("solo_mirar"))
		if not mirar:
			jugador.call("accion")
		o.call("interactuar", self)
		hud.call("refrescar_recetas")


func _publicar_estado_prueba() -> void:
	var pj := get_viewport().get_canvas_transform() * jugador.global_position
	var cartel: Control = hud.get("_cartel")
	var r := cartel.get_global_rect() if cartel.visible else Rect2()
	var estado := {
		"zona": id_zona,
		"vista": [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y],
		"jugador": [pj.x, pj.y], "mapa": [jugador.position.x, jugador.position.y], "nivel": jugador.get("nivel"),
		"vector": [Juego.vector_tactil.x, Juego.vector_tactil.y],
		"cartel": [r.position.x, r.position.y, r.size.x, r.size.y],
		"acciones": _cercanos.map(func(o: Node) -> String: return str(o.call("texto_accion"))),
		"inventario": Juego.inventario,
		"hambre": Juego.ind("hambre"),
		"sed": Juego.ind("sed"),
		"pausa": get_tree().paused,
		"panel_abierto": bool(hud.call("hay_panel_abierto")),
		"objetivo": Juego.objetivo_actual(),
		"controles": jugador.get("controles_activos"),
	}
	var slots: Array = hud.get("_slots")
	if not slots.is_empty():
		var r0 := (slots[0] as Control).get_global_rect()
		estado["casilla0"] = [r0.position.x, r0.position.y, r0.size.x, r0.size.y]
		var rc := (hud.get("_boton_usar") as Control).get_global_rect()
		estado["comer"] = [rc.position.x, rc.position.y, rc.size.x, rc.size.y]
	JavaScriptBridge.eval("window.__marea = %s;" % JSON.stringify(estado))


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


func cambiar_zona(destino: String, entrada: String) -> void:
	if _cambiando:
		return
	_cambiando = true
	jugador.set("controles_activos", false)
	Juego.vector_tactil = Vector2.ZERO
	Juego.zona = destino
	Juego.entrada = entrada
	Juego.guardar()
	hud.call("fundido", func() -> void: get_tree().change_scene_to_file(str(Juego.ESCENAS[destino])), "")


func _desmayo() -> void:
	_durmiendo = true
	Juego.registrar("desmayo")
	hud.call("fundido", _reaparecer, "Todo se vuelve oscuro...")


func _reaparecer() -> void:
	jugador.position = inicio
	jugador.set("nivel", 0)
	brea.position = inicio + Vector2(-40, 4)
	Juego.perder_mitad_inventario()
	for k: String in ["salud", "hambre", "sed", "energia"]:
		Juego.indicadores[k] = maxf(Juego.ind(k), 40.0)
	Juego.tiempo += 120.0
	_durmiendo = false
	Juego.avisar("Despiertas en un lugar seguro. Perdiste parte de lo que llevabas.")


func _salir_al_menu() -> void:
	Juego.guardar()
	get_tree().change_scene_to_file("res://escenas/menu.tscn")
