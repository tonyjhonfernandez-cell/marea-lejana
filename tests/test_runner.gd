extends SceneTree
## Pruebas automáticas de la lógica del juego.
## Ejecutar: godot --headless --path . --script res://tests/test_runner.gd

var passed := 0
var failed := 0
var J: Node
var D: Node


func _initialize() -> void:
	await process_frame
	J = root.get_node("Juego")
	D = root.get_node("Datos")
	for t: String in ["test_recetas_alcanzables", "test_fabricar_atomico", "test_marea", "test_indicadores", "test_comer", "test_guardado", "test_reloj", "test_zona_acantilados", "test_poses_ines", "test_iconos", "test_objetivos", "test_ajustes", "test_zona_playa"]:
		J.call("nueva_partida")
		if await call(t) != true:
			failed += 1
			push_error("FAIL %s: no terminó (¿error en tiempo de ejecución?)" % t)
	print("Results: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(cond: bool, nombre: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + nombre)


## Todo lo fabricable se puede lograr partiendo de lo que da la playa.
func test_recetas_alcanzables() -> bool:
	var tengo := {"coco": true, "hojas": true, "fibra": true, "rama": true, "piedra": true, "tabla": true, "galleta": true, "cuerda": true, "cangrejo_crudo": true, "liana": true, "lona": true}
	var cambio := true
	while cambio:
		cambio = false
		for r: Dictionary in D.get("recetas"):
			var ok := true
			for id: String in (r["entradas"] as Dictionary):
				if not tengo.has(id):
					ok = false
			var sale: String = str(r.get("salida", r.get("construye", "")))
			if ok and not tengo.has(sale):
				tengo[sale] = true
				cambio = true
	for r: Dictionary in D.get("recetas"):
		check(tengo.has(str(r.get("salida", r.get("construye", "")))), "receta alcanzable " + str(r["id"]))
	return true


func test_fabricar_atomico() -> bool:
	var r: Dictionary = D.call("receta", "cuchillo_piedra")
	check(J.call("fabricar", r) == "Faltan materiales.", "sin materiales no fabrica")
	J.call("agregar", "piedra", 2)
	J.call("agregar", "fibra", 1)
	check(J.call("fabricar", r) == "ok", "fabrica cuchillo")
	check(int(J.call("contar", "cuchillo_piedra")) == 1, "hay cuchillo")
	check(int(J.call("contar", "piedra")) == 0, "gastó piedras")
	# Mochila llena con otros objetos: no debe perder materiales
	J.call("nueva_partida")
	for i in 12:
		J.call("agregar", "obj_%d" % i, 20)
	check(int(J.call("contar", "piedra")) == 0, "mochila llena")
	return true


func test_marea() -> bool:
	J.set("tiempo", 0.0)
	check(is_equal_approx(float(J.call("marea")), 1.0), "empieza en marea alta")
	check(float(J.call("linea_costa")) < 1400.0, "costa alta cubre el casco")
	J.set("tiempo", 180.0)
	check(float(J.call("marea")) < 0.01, "a los 3 minutos marea baja")
	check(float(J.call("linea_costa")) + 70.0 > 1800.0, "con marea baja se llega al casco")
	return true


func test_indicadores() -> bool:
	var ctx := {"cerca_fuego": false, "en_refugio": false, "corriendo": false, "en_agua": false}
	var minutos := 0.0
	while float(J.call("ind", "sed")) > 0.0 and minutos < 60.0:
		J.call("actualizar_indicadores", 1.0, ctx)
		minutos += 1.0 / 60.0
	print("Sed de 45 a 0 en %.1f minutos reales" % minutos)
	check(minutos > 3.0 and minutos < 10.0, "la sed baja a un ritmo razonable")
	J.call("nueva_partida")
	J.set("indicadores", {"salud": 1.0, "hambre": 0.0, "sed": 0.0, "energia": 0.0, "temperatura": 60.0, "animo": 50.0})
	var desmayo := false
	for i in 30:
		desmayo = desmayo or bool(J.call("actualizar_indicadores", 1.0, ctx))
	check(desmayo, "sin comida ni agua se desmaya")
	return true


func test_comer() -> bool:
	J.call("agregar", "coco", 1)
	var msg: String = J.call("usar", 0)
	check(msg.contains("filo"), "el coco necesita algo con filo")
	J.call("agregar", "cuchillo_piedra", 1)
	var sed_antes: float = J.call("ind", "sed")
	J.call("usar", 0)
	check(float(J.call("ind", "sed")) > sed_antes, "el coco quita la sed")
	check(int(J.call("contar", "cascara_coco")) == 1, "deja la cáscara")
	return true


func test_guardado() -> bool:
	J.call("agregar", "rama", 7)
	J.set("tiempo", 500.0)
	(J.get("construcciones") as Array).append({"tipo": "fogata", "x": 100.0, "y": 200.0, "combustible": 0.5})
	check(bool(J.call("guardar")), "guarda")
	J.call("nueva_partida")
	check(bool(J.call("cargar")), "carga")
	check(int(J.call("contar", "rama")) == 7, "recupera inventario")
	check(is_equal_approx(float(J.get("tiempo")), 500.0), "recupera la hora")
	check((J.get("construcciones") as Array).size() == 1, "recupera construcciones")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://partida.json"))
	return true


func test_reloj() -> bool:
	J.set("tiempo", 0.0)
	check(J.call("texto_hora") == "06:00", "empieza a las 6:00")
	check(not bool(J.call("es_noche")), "de día")
	J.set("tiempo", 480.0)
	check(bool(J.call("es_noche")), "a las 18:00 es de noche")
	J.set("tiempo", 720.0)
	check(int(J.call("dia_actual")) == 2, "día 2")
	return true


## La zona de los acantilados: dónde se puede pisar y cómo la cubre la marea.
func test_zona_acantilados() -> bool:
	var escena: Node = (load("res://escenas/acantilados.tscn") as PackedScene).instantiate()
	J.set("mostrar_intro", false)
	root.add_child(escena)
	await process_frame
	var inicio: Vector2 = escena.get("INICIO")
	check(bool(escena.call("puede_pisar", inicio)), "se puede pisar el inicio")
	check(not bool(escena.call("puede_pisar", Vector2(1300, 120))), "no se camina sobre el mar abierto")
	check(not bool(escena.call("puede_pisar", Vector2(60, 300))), "no se atraviesa el acantilado")
	check(not bool(escena.call("puede_pisar", Vector2(812, 326))), "no se atraviesa el barril")
	J.set("tiempo", 180.0)  # marea baja
	check(bool(escena.call("puede_pisar", Vector2(1150, 340))), "con marea baja se llega a la plataforma de la derecha")
	J.set("tiempo", 360.0)  # marea alta
	check(not bool(escena.call("puede_pisar", Vector2(1150, 340))), "con marea alta la plataforma queda bajo el agua")
	check(bool(escena.call("puede_pisar", inicio)), "la marea alta no llega a la cueva")
	# Capas: las rocas junto a la cueva no se pisan y los lugares donde Inés se agacha son roca seca
	check(not bool(escena.call("puede_pisar", Vector2(290, 290))), "las rocas grandes junto a la cueva no se pisan")
	for seco: Vector2 in [Vector2(415, 535), Vector2(398, 530), Vector2(318, 352), Vector2(300, 360), Vector2(765, 342), Vector2(812, 345)]:
		check(not bool(escena.call("en_agua", seco)), "roca seca, no agua: %s" % str(seco))
	check(bool(escena.call("en_agua", Vector2(560, 420))), "el centro de la poza grande es agua")
	# Capas de dibujo: los parches del suelo siempre quedan debajo de Inés y Brea
	var suelo: Node2D = escena.get("capa_suelo")
	var personajes: Node2D = escena.get("entidades")
	check(suelo.z_index < personajes.z_index, "la capa del suelo está debajo de los personajes")
	check(suelo.get_child_count() >= 3, "los parches de madera y cuerda están en la capa del suelo")
	for hijo: Node in (escena.get("escala") as Node2D).get_children():
		if hijo is Sprite2D and str(hijo.name) != "" and hijo != escena.get("fondo"):
			check((hijo as Sprite2D).z_index >= 30, "ningún dibujo suelto encima de los personajes salvo la vista de control")
	# La interfaz recibe el tema (si no, los botones salen con letra diminuta en el celular)
	var hud: CanvasLayer = escena.get("hud")
	var raiz_hud := hud.get_child(0) as Control
	check(raiz_hud.theme != null and raiz_hud.theme.get_font_size("font_size", "Button") >= 24, "los botones de la interfaz usan el tema con letra grande")
	# Todos los objetos se pueden alcanzar desde suelo pisable
	for n: Node in root.get_tree().get_nodes_in_group("interactuable"):
		var o := n as Node2D
		var alcanzable := false
		for ang in 16:
			for r in [10.0, 25.0, 40.0, 55.0]:
				if bool(escena.call("puede_pisar", o.position + Vector2(r, 0).rotated(TAU * ang / 16.0))):
					alcanzable = true
		check(alcanzable, "se puede llegar a %s" % str(o.get("id_mapa")))
	escena.queue_free()
	await process_frame
	return true


## Poses de Inés: en ninguna pose los pies dejan el suelo ni el bastón se separa de la mano.
func test_poses_ines() -> bool:
	var ines: Node2D = (load("res://scripts/pixel/jugador_pixel.gd") as GDScript).new()
	root.add_child(ines)
	await process_frame
	var peor_pie := 0.0
	var peor_mano := 0.0
	for estado: Array in [[false, false, 0.0], [false, true, 0.0], [true, true, 0.0], [false, false, 0.5], [false, false, 1.0], [false, true, 0.0, 18.0]]:
		var hundido: float = estado[3] if estado.size() > 3 else 0.0
		for i in 24:
			var fase := TAU * i / 24.0
			var pose: Dictionary = ines.call("pose_para_prueba", fase, estado[0], estado[1], estado[2], hundido)
			var pie_mas_bajo := -INF
			for pie: Vector2 in pose["pies"]:
				pie_mas_bajo = maxf(pie_mas_bajo, pie.y - hundido)
			peor_pie = maxf(peor_pie, absf(pie_mas_bajo))
			peor_mano = maxf(peor_mano, (pose["mano_cuerpo"] as Vector2).distance_to(pose["mano_baston"]))
	print("Poses: el pie apoyado se aleja del suelo como máximo %.2f px; bastón-mano %.2f px" % [peor_pie, peor_mano])
	check(peor_pie <= 2.0, "los pies quedan en el suelo en todas las poses")
	check(peor_mano <= 1.0, "el bastón sigue a la mano en todas las poses")
	ines.queue_free()
	await process_frame
	return true


## Cada objeto tiene su ícono dibujado (en la mochila se ve el dibujo y el nombre, no un círculo).
func test_iconos() -> bool:
	for id: String in (D.get("objetos") as Dictionary):
		check(ResourceLoader.exists("res://arte/objetos/obj_%s.png" % id), "ícono de " + id)
		check(str(D.call("nombre", id)) != id, "nombre legible de " + id)
	return true


## Objetivos de la Parte 1: se completan una sola vez, cuentan los restos y se guardan.
func test_objetivos() -> bool:
	check(str(J.call("objetivo_actual")).begins_with("Bebe"), "el primer objetivo es beber")
	J.call("agregar", "agua_dulce", 1)
	J.call("usar", 0)
	check(bool(J.call("objetivo_hecho", "agua")), "beber cumple el objetivo del agua")
	check(not bool(J.call("completar", "agua")), "un objetivo no se cumple dos veces")
	for i in 4:
		J.call("contar_resto")
	check(bool(J.call("objetivo_hecho", "restos")), "cuatro restos cumplen el objetivo")
	J.call("agregar", "coco", 1)
	check(str(J.call("usar", 0)).contains("filo"), "sin filo no se abre el coco")
	J.call("agregar", "navaja", 1)
	var idx := -1
	var inv: Array = J.get("inventario")
	for i in inv.size():
		if (inv[i] as Dictionary).get("id", "") == "coco":
			idx = i
	J.call("usar", idx)
	check(bool(J.call("objetivo_hecho", "coco")), "con la navaja se abre el coco")
	check(J.call("guardar"), "guarda")
	J.call("nueva_partida")
	check(not bool(J.call("objetivo_hecho", "coco")), "partida nueva sin objetivos")
	J.call("cargar")
	check(bool(J.call("objetivo_hecho", "coco")) and str(J.get("zona")) == "playa", "al cargar vuelven los objetivos y la zona")
	return true


func test_ajustes() -> bool:
	var antes: Variant = J.call("ajuste", "dificultad")
	J.call("cambiar_ajuste", "dificultad", "relajado")
	check(is_equal_approx(float(J.call("factor_dificultad")), 0.6), "relajado gasta menos")
	J.call("cargar_ajustes")
	check(str(J.call("ajuste", "dificultad")) == "relajado", "los ajustes se guardan en disco")
	J.call("cambiar_ajuste", "dificultad", antes)
	return true


## Playa del naufragio: arena, mar, el casco a escala real, la cubierta, la rampa y los objetos.
func test_zona_playa() -> bool:
	J.set("mostrar_intro", false)
	J.set("tiempo", 180.0)  # marea baja
	var escena: Node = (load("res://escenas/playa.tscn") as PackedScene).instantiate()
	root.add_child(escena)
	await process_frame
	var inicio: Vector2 = escena.get("INICIO")
	check(bool(escena.call("puede_pisar", inicio)), "playa: se pisa el inicio")
	check(not bool(escena.call("puede_pisar", Vector2(3300, 1450))), "playa: no se camina mar adentro")
	check(not bool(escena.call("puede_pisar", Vector2(300, 60))), "playa: la selva cerrada no se atraviesa")
	check(not bool(escena.call("puede_pisar", Vector2(2430, 945))), "playa: no se atraviesa el casco")
	check(bool(escena.call("puede_pisar", Vector2(2295, 756), 1)), "playa: la cubierta se pisa estando arriba")
	check(not bool(escena.call("puede_pisar", Vector2(2295, 756), 0)), "playa: desde la arena no se entra a la cubierta sin la rampa")
	check(bool(escena.call("puede_pisar", Vector2(1940, 979), 0)) and bool(escena.call("puede_pisar", Vector2(1940, 979), 1)), "playa: el palo caído sirve de rampa")
	check(bool(escena.call("puede_pisar", Vector2(3307, 243))), "playa: el sendero a los acantilados se pisa")
	var tiras: Array = escena.get("tiras_barco")
	var x0 := 1e9
	var x1 := -1e9
	for t: Sprite2D in tiras:
		x0 = minf(x0, t.position.x)
		x1 = maxf(x1, t.position.x + t.texture.get_width())
	check(tiras.size() >= 6 and x1 - x0 > 1400.0, "playa: el barco es grande (%d px) y va en tiras ordenadas" % int(x1 - x0))
	# Cada objeto se alcanza desde su nivel (arena o cubierta)
	for n: Node in root.get_tree().get_nodes_in_group("interactuable"):
		var o := n as Node2D
		if o.get_parent() != escena.get("escala") and o.get_parent() != escena.get("entidades"):
			continue
		var nivel := int(o.get("nivel")) if o.get("nivel") != null else 0
		var alcanzable := false
		for ang in 16:
			for r in [10.0, 25.0, 40.0, 55.0]:
				if bool(escena.call("puede_pisar", o.position + Vector2(r, 0).rotated(TAU * ang / 16.0), nivel)):
					alcanzable = true
		check(alcanzable, "playa: se llega a %s" % str(o.get("id_mapa") if o.get("id_mapa") != null else o.name))
	# Mundo abierto: desde la arena se llega caminando hasta el final del sendero de la selva (sin cortes)
	var lim: Rect2 = escena.get("limites")
	check(lim.position.y < -900.0, "playa: la selva del norte está encima de la playa")
	var paso := 12.0
	var cols := int(lim.size.x / paso)
	var filas := int(lim.size.y / paso)
	var celda := func(q: Vector2) -> Vector2i: return Vector2i(int((q.x - lim.position.x) / paso), int((q.y - lim.position.y) / paso))
	var visto := {}
	var cola: Array[Vector2i] = [celda.call(inicio)]
	visto[cola[0]] = true
	while not cola.is_empty():
		var c: Vector2i = cola.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if n.x < 0 or n.y < 0 or n.x >= cols or n.y >= filas or visto.has(n):
				continue
			if bool(escena.call("puede_pisar", lim.position + (Vector2(n) + Vector2(0.5, 0.5)) * paso)):
				visto[n] = true
				cola.append(n)
	var meta_selva := Vector2.ZERO
	for n: Node in root.get_tree().get_nodes_in_group("interactuable"):
		if str(n.get("id_mapa")) == "seguir_sendero":
			meta_selva = (n as Node2D).position
	var llega := false
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			if visto.has(celda.call(meta_selva) + Vector2i(dx, dy)):
				llega = true
	check(llega, "playa: se camina de la playa hasta el final del sendero de la selva")
	# La fogata se construye en arena seca y cumple su objetivo
	var jugador: Node2D = escena.get("jugador")
	jugador.position = Vector2(1080, 810)
	J.call("agregar", "rama", 4)
	J.call("agregar", "piedra", 3)
	escena.call("_fabricar", "fogata")
	check(bool(J.call("objetivo_hecho", "fogata")), "playa: se enciende una fogata")
	check(root.get_tree().get_nodes_in_group("fogata").size() == 1, "playa: la fogata aparece en el mapa")
	escena.queue_free()
	await process_frame
	return true
