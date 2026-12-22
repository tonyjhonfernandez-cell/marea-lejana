extends "res://scripts/pixel/zona_base.gd"
## El mundo abierto de la isla, hecho de "trozos" pintados que se unen uno al lado del otro (datos/mundo.json).
## Inés camina de uno a otro sin cortes: cada trozo trae su fondo, su máscara de agua y sus capas lógicas,
## y solo se cargan los que están cerca de la cámara. El primer trozo es la Playa del naufragio (Parte 1).
## Capas de cada trozo:
##   capas.png    rojo = suelo pisable · verde = pozas · azul = profundidad de la marea
##   cubierta.png rojo = cubierta del barco (nivel 1) · verde = el palo caído que sirve de rampa

const INICIO := Vector2(1350, 864)
const ENTRADA_ACANTILADOS := Vector2(3330, 190)
const PIV := {"refugio": [136, 138], "fogata": [42, 26], "tortuga0": [66, 54], "tortuga1": [66, 48]}
const DISTANCIA_CARGA := 1.2       ## Se cargan los trozos a menos de 1,2 pantallas de Inés

var trozos: Array[Dictionary] = []   ## {id, origen, tam, ruta, info, capas: Image, cubierta: Image, fondo: Sprite2D, cargado}
var tiras_barco: Array[Sprite2D] = []
var _imagenes_tiras: Array[Image] = []
var _tortuga: Node2D
var limites := Rect2()              ## Rectángulo de todo el mundo (puede empezar en Y negativa: la selva está arriba)
var _trozo_actual := ""
var _palmera: Sprite2D
var _img_palmera: Image


func _configurar() -> void:
	id_zona = "playa"
	nombre_zona = "Playa del naufragio"
	ruta_mapa = "res://arte/mundo/playa/"
	inicio = INICIO
	entradas = {"inicio": INICIO, "acantilados": ENTRADA_ACANTILADOS}
	var mundo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/mundo.json"))
	var ini := Vector2.ZERO
	var fin := Vector2.ZERO
	for t: Dictionary in mundo["trozos"]:
		var id := str(t["id"])
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/trozo_%s.json" % id))
		var o: Array = t["origen"]
		var tam: Array = info["tam"]
		var d := {"id": id, "origen": Vector2(float(o[0]), float(o[1])), "tam": Vector2(float(tam[0]), float(tam[1])),
			"ruta": "res://arte/mundo/%s/" % id, "info": info, "cargado": false}
		trozos.append(d)
		fin = fin.max((d["origen"] as Vector2) + (d["tam"] as Vector2))
		ini = ini.min(d["origen"] as Vector2)
	limites = Rect2(ini, fin - ini)
	mapa = fin
	_demo_ruta = [Vector2(1640, 925), Vector2(1580, 1060), Vector2(1300, 1150), Vector2(1660, 1150), Vector2(2160, 775), Vector2(2250, 760), Vector2(2068, 700)]


## Cada trozo tiene su fondo; las capas lógicas de todos se leen al empezar (son livianas).
func _crear_fondo() -> void:
	fondo = Sprite2D.new()
	fondo.material = ShaderMaterial.new()
	(fondo.material as ShaderMaterial).shader = load("res://shaders/agua.gdshader") as Shader
	escala.add_child(fondo)
	for t: Dictionary in trozos:
		t["capas"] = _imagen(str(t["ruta"]) + "capas.png")
		var ruta_cub := str(t["ruta"]) + "cubierta.png"
		t["cubierta"] = _imagen(ruta_cub) if ResourceLoader.exists(ruta_cub) else null
	_capas = trozos[0]["capas"] as Image
	_cargar_trozo(trozos[0])


func _cargar_trozo(t: Dictionary) -> void:
	var s := Sprite2D.new()
	s.texture = load(str(t["ruta"]) + "fondo.png") as Texture2D
	s.centered = false
	s.position = t["origen"]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/agua.gdshader") as Shader
	mat.set_shader_parameter("mascara", load(str(t["ruta"]) + "mascara_agua.png") as Texture2D)
	s.material = mat
	s.z_index = Capa.FONDO
	s.z_as_relative = false
	escala.add_child(s)
	t["fondo"] = s
	t["cargado"] = true


## Carga los trozos cercanos a Inés y libera los lejanos: el mapa va apareciendo al caminar.
func _actualizar_carga() -> void:
	var vista := get_viewport().get_visible_rect().size / maxf(0.01, escala.scale.x)
	var margen := vista * DISTANCIA_CARGA
	for t: Dictionary in trozos:
		var r := Rect2(t["origen"], t["tam"]).grow_individual(margen.x, margen.y, margen.x, margen.y)
		var cerca := r.has_point(jugador.position)
		if cerca and not bool(t["cargado"]):
			_cargar_trozo(t)
			_aplicar_ajustes()
		elif not cerca and bool(t["cargado"]):
			(t["fondo"] as Node).queue_free()
			t["cargado"] = false


func _ajustar_escala() -> void:
	super._ajustar_escala()
	if camara != null:
		var s := escala.scale.x
		camara.limit_left = int(limites.position.x * s)
		camara.limit_top = int(limites.position.y * s)
		camara.limit_right = int(limites.end.x * s)
		camara.limit_bottom = int(limites.end.y * s)


func _trozo_en(p: Vector2) -> Dictionary:
	for t: Dictionary in trozos:
		if Rect2(t["origen"], t["tam"]).has_point(p):
			return t
	return {}


func _pixel(t: Dictionary, clave: String, p: Vector2) -> Color:
	var img: Image = t[clave]
	var l: Vector2 = p - (t["origen"] as Vector2)
	return img.get_pixel(clampi(int(l.x), 0, img.get_width() - 1), clampi(int(l.y), 0, img.get_height() - 1))


func _muestra(p: Vector2) -> Color:
	var t := _trozo_en(p)
	return Color(0, 0, 0) if t.is_empty() else _pixel(t, "capas", p)


func _cub(p: Vector2) -> Color:
	var t := _trozo_en(p)
	return Color(0, 0, 0) if t.is_empty() or t["cubierta"] == null else _pixel(t, "cubierta", p)


func _aplicar_ajustes() -> void:
	var agua := bool(Juego.ajuste("efectos_agua"))
	for t: Dictionary in trozos:
		if bool(t.get("cargado", false)):
			var m := (t["fondo"] as Sprite2D).material as ShaderMaterial
			m.set_shader_parameter("fuerza_mar", 1.8 if agua else 0.0)
			m.set_shader_parameter("fuerza_pozas", 0.7 if agua else 0.0)


# ---------------------------------------------------------------- Contenido de la playa

func _crear_contenido() -> void:
	var info: Dictionary = trozos[0]["info"]
	var o: Vector2 = trozos[0]["origen"]
	_trozo_actual = "playa"
	# El barco en tiras ordenadas por la altura de su casco, y la palmera de la izquierda
	for tira: Dictionary in (info["barco"] as Dictionary)["tiras"]:
		var p: Array = tira["pos"]
		var s := _sprite_ordenado(ruta_mapa + str(tira["archivo"]) + ".png", o + Vector2(float(p[0]), float(p[1])), float(tira["orden_y"]) + o.y)
		tiras_barco.append(s)
		var img := s.texture.get_image()
		if img.is_compressed():
			img.decompress()
		_imagenes_tiras.append(img)
	var pal: Dictionary = info["palmera"]
	var pp: Array = pal["pos"]
	_palmera = _sprite_ordenado(ruta_mapa + "palmera.png", o + Vector2(float(pp[0]), float(pp[1])), float(pal["orden_y"]) + o.y)
	_img_palmera = _palmera.texture.get_image()
	if _img_palmera.is_compressed():
		_img_palmera.decompress()
	_crear_puntos(o, info)
	for t: Dictionary in trozos:
		if str(t["id"]) == "selva":
			_crear_puntos_selva(t["origen"], t["info"])
	_crear_construcciones()
	for i in 4:
		var gv := preload("res://scripts/pixel/gaviota.gd").new()
		gv.position = Vector2(randf_range(300, 3300), randf_range(40, 700))
		capa_cielo.add_child(gv)
	_reponer_cangrejos()
	_tortuga = preload("res://scripts/pixel/tortuga.gd").new()
	_tortuga.position = Vector2(1215, 1188)
	_tortuga.set("zona", self)
	entidades.add_child(_tortuga)
	_tortuga.call("configurar", Vector2(66, 54))


## Sprite recortado de la pintura: esquina en "esquina" y orden por Y en "orden_y" (donde toca el suelo).
func _sprite_ordenado(ruta: String, esquina: Vector2, orden_y: float) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ruta) as Texture2D
	s.centered = false
	s.position = Vector2(esquina.x, orden_y)
	s.offset = Vector2(0, esquina.y - orden_y)
	entidades.add_child(s)
	return s


func _parche(nombre: String, o: Vector2, info: Dictionary) -> Sprite2D:
	var p: Array = (info["parches"] as Dictionary)[nombre]
	var s := Sprite2D.new()
	s.texture = load(ruta_mapa + "parche_%s.png" % nombre) as Texture2D
	s.centered = false
	s.position = o + Vector2(float(p[0]), float(p[1]))
	capa_suelo.add_child(s)
	return s


func _punto(id: String, pos: Vector2, accion: String, botin: Array, reaparece := false, opciones := {}) -> Node2D:
	var p := agregar_punto(id, pos, accion, botin, reaparece)
	p.set("zona_ref", self)
	for k: String in opciones:
		p.set(k, opciones[k])
	p.call("actualizar")
	return p


## Coordenadas en píxeles de la imagen pintada (como se ven en ella); se pasan al mapa con la escala del trozo.
func _crear_puntos(o: Vector2, info: Dictionary) -> void:
	var k := float(info["escala"])
	var m := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * k
	# Restos del barco (4): al recogerlos, un parche de arena tapa el objeto pintado
	_punto("caja_barco", m.call(1235, 680), "Abrir la caja", [["galleta", 3], ["yesca", 1]], false, {"es_resto": true, "parche": _parche("caja_barco", o, info)})
	_punto("baul_ines", m.call(1170, 782), "Abrir el baúl azul", [["cuaderno", 1], ["brujula", 1]], false, {"es_resto": true, "parche": _parche("baul", o, info), "mensaje": "¡Es tu baúl! El cuaderno de mapas y la brújula de tu padre siguen ahí."})
	_punto("caja_grande", m.call(700, 850), "Abrir la caja", [["cecina", 2], ["lona", 1]], false, {"es_resto": true, "parche": _parche("caja_grande", o, info)})
	_punto("barriles", m.call(552, 588), "Revisar los barriles", [["agua_dulce", 2], ["clavos", 1]], false, {"es_resto": true, "parche": _parche("barriles", o, info), "mensaje": "Uno está roto, pero el otro guarda agua dulce del barco."})
	_punto("barril_norte", m.call(1657, 340), "Revisar el barril", [["agua_dulce", 1], ["galleta", 1]], false, {"parche": _parche("barril_norte", o, info)})
	# El barco
	var bod := _punto("bodega", m.call(1500, 818), "Entrar a la bodega por el casco roto", [], false, {"solo_mirar": true, "requiere": "marea_baja", "aviso_requiere": "El agua entra por el casco. Espera la marea baja.", "radio": 80.0})
	bod.set("al_usar", _bodega)
	_punto("vela", m.call(1330, 835), "Cortar la vela caída", [["lona", 2]], false, {"requiere": "cortante", "aviso_requiere": "La lona es muy gruesa para rasgarla a mano. Necesitas algo con filo."})
	_punto("camarote", m.call(1532, 512), "Entrar al camarote del capitán", [["navaja", 1], ["agua_dulce", 1]], false, {"nivel": 1, "radio": 75.0, "mensaje": "En la mesa, el diario del capitán Saldías: «Ninguna carta muestra esta isla. La aguja enloquece.»"})
	_punto("escotilla", m.call(1632, 590), "Bajar por la escotilla", [["yesca", 1], ["cuerda", 2]], false, {"nivel": 1, "mensaje": "Abajo el agua llega a la cintura. Rescatas lo que flota."})
	_punto("cuerdas", m.call(1760, 575), "Recoger cuerdas sueltas", [["cuerda", 2]], false, {"nivel": 1})
	# Selva y playa
	_punto("cocos_palmera", m.call(472, 522), "Recoger cocos", [["coco", 2]], true)
	_punto("cocos_palmera2", m.call(935, 348), "Recoger cocos", [["coco", 2]], true)
	_punto("cocos_palmera3", m.call(1760, 285), "Recoger cocos", [["coco", 2]], true)
	var sin_filo := "Las lianas son duras como cuero. Necesitas algo con filo (busca en el barco o fabrica un cuchillo de piedra)."
	_punto("lianas", m.call(720, 335), "Cortar lianas", [["liana", 2]], true, {"requiere": "cortante", "aviso_requiere": sin_filo, "objetivo": "lianas"})
	_punto("lianas_b", m.call(1110, 320), "Cortar lianas", [["liana", 2]], true, {"requiere": "cortante", "aviso_requiere": sin_filo, "objetivo": "lianas"})
	_punto("platanos", m.call(845, 345), "Recoger plátanos", [["platano", 2]], true)
	_punto("hojas", m.call(640, 400), "Arrancar hojas de palma", [["hojas", 3]], true)
	_punto("hojas_b", m.call(1240, 255), "Arrancar hojas de palma", [["hojas", 3]], true)
	_punto("fibra", m.call(690, 525), "Arrancar fibra", [["fibra", 2]], true)
	_punto("fibra_b", m.call(1800, 330), "Arrancar fibra", [["fibra", 2]], true)
	_punto("ramas", m.call(905, 392), "Recoger ramas", [["rama", 3]], true)
	_punto("lena", m.call(990, 410), "Partir leña con el hacha", [["rama", 4]], true, {"requiere": "hacha", "aviso_requiere": "Es madera gruesa. Con un hacha sacarías buena leña."})
	_punto("piedras", m.call(545, 625), "Recoger piedras", [["piedra", 3]], true)
	_punto("piedras_b", m.call(2120, 520), "Recoger piedras", [["piedra", 2]], true)
	_punto("mariscos", m.call(600, 770), "Buscar mariscos en las pozas", [["mariscos", 2]], true)
	_punto("pesca", m.call(900, 965), "Pescar con la lanza", [["pescado_crudo", 1]], true, {"requiere": "lanza", "aviso_requiere": "Ves peces en el agua baja. Con una lanza podrías atraparlos."})
	var sal := _punto("sendero", m.call(2470, 140), "Subir a los acantilados", [], false, {"solo_mirar": true})
	sal.set("al_usar", func(_p: Node) -> void: cambiar_zona("acantilados", "playa"))


## Selva del norte: el sendero que sube desde la playa, un claro y lianas por todas partes.
func _crear_puntos_selva(o: Vector2, info: Dictionary) -> void:
	var k := float(info["escala"])
	var pts: Dictionary = info["puntos"]
	var m := func(id: String) -> Vector2:
		var p: Array = pts[id]
		return o + Vector2(float(p[0]), float(p[1])) * k
	var sin_filo := "Las lianas son duras como cuero. Necesitas algo con filo."
	for id: String in ["lianas_selva_a", "lianas_selva_b", "lianas_claro"]:
		_punto(id, m.call(id), "Cortar lianas", [["liana", 3]], true, {"requiere": "cortante", "aviso_requiere": sin_filo, "objetivo": "lianas"})
	_punto("ramas_selva", m.call("ramas_selva"), "Recoger ramas", [["rama", 3]], true)
	_punto("hojas_selva", m.call("hojas_selva"), "Arrancar hojas", [["hojas", 3]], true)
	_punto("hojas_claro", m.call("hojas_claro"), "Arrancar hojas", [["hojas", 3]], true)
	_punto("fibra_selva", m.call("fibra_selva"), "Arrancar fibra", [["fibra", 3]], true)
	_punto("platanos_selva", m.call("platanos_selva"), "Recoger plátanos", [["platano", 2]], true)
	_punto("cocos_selva", m.call("cocos_selva"), "Recoger cocos", [["coco", 2]], true)
	var seguir := _punto("seguir_sendero", m.call("seguir_sendero"), "Seguir el sendero", [], false, {"solo_mirar": true})
	seguir.set("al_usar", func(_p: Node) -> void:
		Juego.avisar("El sendero se pierde hacia el interior de la isla. Inés anota en su cuaderno: «Volver con provisiones». (Parte 2)"))


## La bodega: la primera vez se rescatan tablas y provisiones; al fondo, con antorcha, el hacha del carpintero.
func _bodega(_p: Node) -> void:
	if not Juego.flags.get("bodega_1", false):
		var sobra := Juego.agregar("tabla", 3) + Juego.agregar("clavos", 1) + Juego.agregar("galleta", 2)
		Juego.flags["bodega_1"] = true
		Juego.completar("bodega")
		Juego.avisar("La bodega huele a sal y brea. Rescatas tablas, clavos y galletas." + (" (No cupo todo.)" if sobra > 0 else ""))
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
	var sitios := [Vector2(1350, 1215), Vector2(1080, 1240), Vector2(2900, 760), Vector2(1700, 1180)]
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
	c.call("configurar", d, _textura_luz, PIV)
	entidades.add_child(c)
	return c


func _fabricar(receta_id: String) -> void:
	var r := Datos.receta(receta_id)
	if not r.has("construye"):
		super._fabricar(receta_id)
		return
	var tipo := str(r["construye"])
	var pos: Vector2 = jugador.position + Vector2(80.0 * float(jugador.get("_mirando")), 6)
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
	var objetivo_t := float(Juego.dia_actual()) * ciclo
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

func _en_rampa(p: Vector2) -> bool:
	return _cub(p).g > 0.5


func en_cubierta(p: Vector2) -> bool:
	return _cub(p).r > 0.5


func puede_pisar(p: Vector2, nivel: int = 0) -> bool:
	if not limites.has_point(p):
		return false
	var c := _cub(p)
	if c.g > 0.5:
		return true                       # el palo caído está por encima del agua
	if nivel == 1:
		return c.r > 0.5
	return _muestra(p).r > 0.5 and not cubierto_por_marea(p)


func _lugar_seco() -> Vector2:
	var p: Vector2 = jugador.position
	for i in 50:
		p += Vector2(0, -12)
		if puede_pisar(p) and not en_zona_inundable(p):
			return p
	return inicio


## Inés queda tapada por un dibujo si está más arriba que su base y el dibujo cubre su cuerpo
## (se miran varios puntos, de los pies a la cabeza).
func _tapa(s: Sprite2D, img: Image, p: Vector2) -> bool:
	if p.y >= s.position.y:
		return false
	for alto in [-10.0, -40.0, -75.0]:
		var l: Vector2 = p + Vector2(0, alto) - s.position - s.offset
		if l.x >= 0 and l.y >= 0 and l.x < img.get_width() and l.y < img.get_height() and img.get_pixel(int(l.x), int(l.y)).a > 0.5:
			return true
	return false


func _detras_del_barco(p: Vector2) -> bool:
	for i in tiras_barco.size():
		if _tapa(tiras_barco[i], _imagenes_tiras[i], p):
			return true
	return false


func _process(delta: float) -> void:
	super._process(delta)
	if jugador == null:
		return
	if Engine.get_process_frames() % 20 == 0:
		_actualizar_carga()
		var t := _trozo_en(jugador.position)
		if not t.is_empty() and str(t["id"]) != _trozo_actual:
			_trozo_actual = str(t["id"])
			Juego.zona_nombre = str((t["info"] as Dictionary).get("nombre", nombre_zona))
			Juego.avisar(Juego.zona_nombre + ".")
	var inund := inundacion()
	for t: Dictionary in trozos:
		if bool(t["cargado"]):
			((t["fondo"] as Sprite2D).material as ShaderMaterial).set_shader_parameter("inundacion", inund)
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
	var a := 0.45 if (not arriba and _detras_del_barco(p)) else 1.0
	for s: Sprite2D in tiras_barco:
		s.modulate.a = move_toward(s.modulate.a, a, delta * 3.0)
	# La palmera también se aclara si Inés pasa por detrás (así nunca desaparece)
	var ap := 0.4 if (not arriba and _tapa(_palmera, _img_palmera, p)) else 1.0
	_palmera.modulate.a = move_toward(_palmera.modulate.a, ap, delta * 3.0)


func _revisar_salidas() -> void:
	if jugador.position.x > mapa.x - 40.0 and jugador.position.y < 220.0:
		cambiar_zona("acantilados", "playa")


# ---------------------------------------------------------------- Inicio de la partida

func _al_empezar() -> void:
	if not Juego.mostrar_intro:
		Juego.avisar(nombre_zona + ".")
		return
	Juego.mostrar_intro = false
	Juego.tiempo = 150.0
	jugador.position = INICIO
	jugador.set("controles_activos", false)
	jugador.call("tumbar", true)
	brea.position = INICIO + Vector2(-150, 30)
	brea.set("objetivo", null)
	if ResourceLoader.exists("res://videos/inicio.ogv"):
		hud.call("reproducir_video", "res://videos/inicio.ogv", _escena_inicial)
	else:
		_escena_inicial()


func _escena_inicial() -> void:
	camara.position_smoothing_enabled = false
	camara.position = Vector2(2450, 700) - INICIO
	var tw := create_tween()
	tw.tween_callback(func() -> void: hud.call("subtitulo", "Pacífico Sur, 1791. La tormenta arrojó al bergantín Santa Rosalía contra una isla desconocida.", 4.5))
	tw.tween_interval(1.0)
	tw.tween_property(camara, "position", Vector2(1900, 820) - INICIO, 4.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: hud.call("subtitulo", "Inés Valdera, cartógrafa del barco, abre los ojos en la arena.", 4.0))
	tw.tween_property(camara, "position", Vector2.ZERO, 3.0).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void: brea.set("objetivo", jugador))
	tw.tween_interval(1.2)
	tw.tween_callback(func() -> void: jugador.call("tumbar", false))
	tw.tween_interval(1.4)
	tw.tween_callback(_fin_intro)


func _fin_intro() -> void:
	camara.position_smoothing_enabled = true
	jugador.set("controles_activos", true)
	hud.call("subtitulo", "«Brea... estás viva. Tengo una sed terrible. El barco... quizá quede algo útil.»", 4.5)
	Juego.avisar("Objetivo: " + Juego.objetivo_actual())
