extends Node2D
## Escena de juego: arma la Playa del naufragio y coordina jugador, marea, noche y HUD.

const ANCHO := 3200.0
const ALTO := 2300.0
const POS_CASCO := Vector2(2380, 1800)
const POS_COFRE := Vector2(2300, 1760)
const RADIO_ACCION := 85.0

var jugador: CharacterBody2D
var brea: Node2D
var hud: CanvasLayer
var entidades: Node2D
var noche: CanvasModulate
var luz_jugador: PointLight2D
var textura_luz: Texture2D
var _objetos: Array[Node] = []
var _dia_visto := 1
var _arrastrada := false
var _objetivo: Node = null
var _durmiendo := false
var _autoguardado := 0.0
# Modo demostración (para grabar videos): godot ... -- --demo
var _demo := OS.get_cmdline_user_args().has("--demo")
var _demo_pasos: Array[String] = ["palmera", "ramas", "cangrejo", "piedras", "arbusto"]
var _demo_espera := 0.0


func _ready() -> void:
	textura_luz = _crear_textura_luz()
	add_child(preload("res://scripts/suelo.gd").new())
	entidades = Node2D.new()
	entidades.y_sort_enabled = true
	add_child(entidades)
	noche = CanvasModulate.new()
	add_child(noche)
	_crear_mapa()
	_crear_personajes()
	for c: Dictionary in Juego.construcciones:
		_crear_construccion(c)
	_reponer_cangrejos()
	hud = preload("res://scripts/hud.gd").new()
	add_child(hud)
	hud.connect("accion_pulsada", _accion)
	hud.connect("fabricar_pedido", _fabricar)
	hud.connect("salir_al_menu", _salir_al_menu)
	_dia_visto = Juego.dia_actual()
	if OS.get_cmdline_user_args().has("--sin-intro"):
		Juego.mostrar_intro = false
	if Juego.mostrar_intro:
		Juego.mostrar_intro = false
		jugador.set("controles_activos", false)
		var lineas: Array[String] = [
			"Pacífico Sur, 1791.",
			"El bergantín Santa Rosalía zarpó del Callao para trazar islas que nadie había dibujado.",
			"Una tormenta lo partió en dos.",
			"Inés Valdera, cartógrafa, despertó en una playa que no figuraba en ningún mapa.",
		]
		hud.call("intro", lineas, _empezar)
	else:
		Juego.avisar("Partida cargada. Día %d." % Juego.dia_actual())


func _empezar() -> void:
	jugador.set("controles_activos", true)
	Juego.avisar("Brea está a salvo contigo. Tienes sed: busca cocos.")
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_callback(func() -> void: Juego.avisar("Con la marea baja podrás llegar al casco del barco."))


func _crear_textura_luz() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 256
	t.height = 256
	return t


# ---------------------------------------------------------------- Mapa

func _crear_mapa() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1791
	var usados: Array[Vector2] = [Juego.POS_INICIO, Vector2(1500, 1000)]
	var cantidades := {"palmera": 24, "roca": 12, "arbusto": 16, "ramas": 16, "piedras": 14}
	for tipo: String in cantidades:
		var n: int = cantidades[tipo]
		for i in n:
			var pos := Vector2.ZERO
			for intento in 40:
				pos = Vector2(rng.randf_range(120, ANCHO - 120), rng.randf_range(300, 1300))
				var libre := true
				for u: Vector2 in usados:
					if u.distance_to(pos) < 130.0:
						libre = false
						break
				if libre:
					break
			usados.append(pos)
			_agregar_objeto(tipo, "%s_%d" % [tipo, i], pos)
	# Restos del naufragio repartidos por la orilla alta
	var restos := [Vector2(900, 1320), Vector2(1250, 1350), Vector2(1800, 1330), Vector2(2150, 1300), Vector2(2650, 1340)]
	for i in restos.size():
		_agregar_objeto("restos", "restos_%d" % i, restos[i])
	# El casco hundido (solo accesible con marea baja) y su cofre
	var casco := Node2D.new()
	casco.position = POS_CASCO
	casco.draw.connect(func() -> void: Dibujo.dibujar(casco, "casco"))
	entidades.add_child(casco)
	_agregar_objeto("cofre", "cofre_casco", POS_COFRE)


func _agregar_objeto(tipo: String, id: String, pos: Vector2) -> void:
	var o := preload("res://scripts/objeto_mapa.gd").new()
	o.call("configurar", tipo, id, pos)
	entidades.add_child(o)
	o.call("actualizar_visibilidad")
	_objetos.append(o)


func _crear_personajes() -> void:
	jugador = preload("res://scripts/jugador.gd").new()
	jugador.position = Juego.pos_jugador
	entidades.add_child(jugador)
	var cam := Camera2D.new()
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = int(ANCHO)
	cam.limit_bottom = int(ALTO)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	jugador.add_child(cam)
	luz_jugador = PointLight2D.new()
	luz_jugador.texture = textura_luz
	luz_jugador.color = Color(1.0, 0.92, 0.75)
	luz_jugador.position = Vector2(0, -40)
	jugador.add_child(luz_jugador)
	brea = preload("res://scripts/brea.gd").new()
	brea.position = Juego.pos_jugador + Vector2(-50, 12)
	brea.set("objetivo", jugador)
	entidades.add_child(brea)


func _crear_construccion(datos: Dictionary) -> Node2D:
	var c := preload("res://scripts/construccion.gd").new()
	c.call("configurar", datos, textura_luz)
	entidades.add_child(c)
	return c


func _reponer_cangrejos() -> void:
	var hay := get_tree().get_nodes_in_group("cangrejo").size()
	for i in range(hay, 4):
		var cg := preload("res://scripts/cangrejo.gd").new()
		cg.add_to_group("cangrejo")
		cg.position = Vector2(randf_range(300, 2900), Juego.linea_costa() - randf_range(40, 160))
		cg.set("jugador", jugador)
		entidades.add_child(cg)


# ---------------------------------------------------------------- Bucle

func _process(delta: float) -> void:
	if _durmiendo:
		return
	Juego.tiempo += delta
	Juego.pos_jugador = jugador.position
	# Noche y luces
	var b := Juego.luz()
	noche.color = Color(b, b, minf(1.0, b * 1.15))
	luz_jugador.enabled = b < 0.85
	luz_jugador.texture_scale = 3.2 if Juego.contar("antorcha") > 0 else 1.6
	luz_jugador.energy = 0.9 if Juego.contar("antorcha") > 0 else 0.6
	# Día nuevo: reaparecen recursos y cangrejos
	if Juego.dia_actual() != _dia_visto:
		_dia_visto = Juego.dia_actual()
		for o: Node in _objetos:
			o.call("actualizar_visibilidad")
		_reponer_cangrejos()
	_limitar_agua(delta)
	var ctx := {
		"cerca_fuego": _cerca("fogata", 170.0, true),
		"en_refugio": _cerca("refugio", 110.0, false),
		"corriendo": jugador.get("corriendo"),
		"en_agua": jugador.position.y > Juego.linea_costa(),
	}
	if Juego.actualizar_indicadores(delta, ctx):
		_desmayo()
	_buscar_objetivo()
	if _demo and bool(jugador.get("controles_activos")):
		_demo_paso(delta)
	if Input.is_action_just_pressed("interactuar"):
		_accion()
	_autoguardado += delta
	if _autoguardado > 60.0:
		_autoguardado = 0.0
		Juego.guardar()


## La marea no deja entrar al agua profunda, y si sube arrastra a la protagonista.
func _limitar_agua(delta: float) -> void:
	var limite := Juego.linea_costa() + 70.0
	if jugador.position.y > limite:
		jugador.position.y = move_toward(jugador.position.y, limite, 260.0 * delta)
		if Juego.marea_subiendo():
			Juego.cambiar("salud", -3.0 * delta)
			if not _arrastrada:
				_arrastrada = true
				Juego.avisar("¡La marea te arrastra! Sal del agua.")
	else:
		_arrastrada = false
	jugador.position.x = clampf(jugador.position.x, 40.0, ANCHO - 40.0)
	if jugador.position.y < 250.0:
		jugador.position.y = 250.0
		Juego.avisar("La selva es demasiado espesa. Necesitarás un machete (próximamente).")


func _cerca(grupo: String, radio: float, solo_encendida: bool) -> bool:
	for n: Node in get_tree().get_nodes_in_group(grupo):
		var c := n as Node2D
		if c.position.distance_to(jugador.position) < radio:
			if not solo_encendida or bool(c.call("encendida")):
				return true
	return false


func _buscar_objetivo() -> void:
	var mejor: Node = null
	var mejor_d := RADIO_ACCION
	for n: Node in get_tree().get_nodes_in_group("interactuable"):
		var o := n as Node2D
		if o == null or not o.visible:
			continue
		var d := o.position.distance_to(jugador.position)
		var radio := 120.0 if o.is_in_group("refugio") else RADIO_ACCION
		if d < radio and d < mejor_d + (radio - RADIO_ACCION) and str(o.call("texto_accion")) != "":
			mejor = o
			mejor_d = d
	_objetivo = mejor
	hud.call("mostrar_accion", "" if mejor == null else str(mejor.call("texto_accion")))


func _accion(_indice: int = 0) -> void:
	if _objetivo != null and is_instance_valid(_objetivo) and not get_tree().paused:
		_objetivo.call("interactuar", self)
		hud.call("refrescar_recetas")


## Piloto automático para el video de demostración: va al objeto más cercano de cada tipo y lo usa.
func _demo_paso(delta: float) -> void:
	if _demo_espera > 0.0:
		_demo_espera -= delta
		Juego.vector_tactil = Vector2.ZERO
		return
	if _demo_pasos.is_empty():
		# Al final camina por la orilla hacia el casco del barco
		Juego.vector_tactil = Vector2(1.0, 0.0) * 0.8 if jugador.position.x < POS_CASCO.x - 150.0 else Vector2.ZERO
		return
	var grupo := _demo_pasos[0]
	var mejor: Node2D = null
	for n: Node in entidades.get_children():
		var o := n as Node2D
		var es := o.is_in_group("cangrejo") if grupo == "cangrejo" else str(o.get("tipo")) == grupo
		if es and o.visible and (mejor == null or o.position.distance_to(jugador.position) < mejor.position.distance_to(jugador.position)):
			mejor = o
	if mejor == null:
		_demo_pasos.pop_front()
		return
	var hacia := mejor.position + Vector2(0, 30) - jugador.position
	if hacia.length() < 45.0 or (_objetivo == mejor):
		Juego.vector_tactil = Vector2.ZERO
		_accion()
		_demo_pasos.pop_front()
		_demo_espera = 1.2
	else:
		Juego.vector_tactil = hacia.normalized() * 0.85


# ---------------------------------------------------------------- Fabricar y construir

func _fabricar(receta_id: String) -> void:
	var r := Datos.receta(receta_id)
	if r.has("construye"):
		var pos := jugador.position + Vector2(90.0 * float(jugador.get("_mirando")), 0)
		if pos.y > 1300.0:
			Juego.avisar("Aquí te alcanzaría la marea alta. Construye más arriba en la playa.")
			return
		for n: Node in get_tree().get_nodes_in_group("interactuable"):
			if (n as Node2D).position.distance_to(pos) < 70.0:
				Juego.avisar("No hay espacio aquí. Muévete un poco.")
				return
	var res := Juego.fabricar(r)
	match res:
		"ok":
			Juego.avisar("Fabricaste: %s." % Datos.nombre(str(r["salida"])))
		"construir":
			var pos2 := jugador.position + Vector2(90.0 * float(jugador.get("_mirando")), 0)
			var datos := {"tipo": str(r["construye"]), "x": pos2.x, "y": pos2.y, "combustible": 1.0}
			Juego.construcciones.append(datos)
			_crear_construccion(datos)
			hud.call("cerrar_paneles")
			Juego.avisar("Construiste: %s." % str(r["nombre"]))
		_:
			Juego.avisar(res)
	hud.call("refrescar_recetas")


# ---------------------------------------------------------------- Dormir y desmayo

func dormir() -> void:
	if not Juego.es_noche() and Juego.ind("energia") >= 40.0:
		Juego.cambiar("energia", 8.0)
		Juego.avisar("Aún es de día. Descansas un momento; Brea te mira impaciente.")
		return
	_durmiendo = true
	hud.call("fundido", _despertar, "Inés duerme. Brea vigila el fuego.")


func _despertar() -> void:
	# Avanza hasta las 6:00 del día siguiente
	var ciclo := Juego.duracion_ciclo()
	var en_ciclo := fmod(Juego.tiempo, ciclo)
	var restante := ciclo - en_ciclo
	Juego.tiempo += restante
	for c: Dictionary in Juego.construcciones:
		if str(c["tipo"]) == "fogata":
			c["combustible"] = maxf(0.0, float(c["combustible"]) - restante / (1.5 * ciclo))
	Juego.cambiar("hambre", -12.0)
	Juego.cambiar("sed", -15.0)
	Juego.indicadores["energia"] = 100.0
	Juego.cambiar("salud", 15.0)
	Juego.indicadores["temperatura"] = 60.0
	Juego.cambiar("animo", 10.0)
	Juego.escribir_entrada()
	Juego.guardar()
	_durmiendo = false
	hud.call("mostrar_diario_nuevo")


func _desmayo() -> void:
	_durmiendo = true
	Juego.registrar("desmayo")
	hud.call("fundido", _reaparecer, "Todo se vuelve oscuro...")


func _reaparecer() -> void:
	var refugios := get_tree().get_nodes_in_group("refugio")
	var destino := Juego.POS_INICIO
	if not refugios.is_empty():
		destino = (refugios[0] as Node2D).position + Vector2(0, 40)
	jugador.position = destino
	brea.position = destino + Vector2(-50, 10)
	Juego.perder_mitad_inventario()
	for k: String in ["salud", "hambre", "sed", "energia"]:
		Juego.indicadores[k] = maxf(Juego.ind(k), 40.0)
	Juego.tiempo += 120.0
	_durmiendo = false
	Juego.avisar("Despiertas en la arena. Perdiste parte de lo que llevabas.")


func _salir_al_menu() -> void:
	Juego.guardar()
	get_tree().change_scene_to_file("res://escenas/menu.tscn")
