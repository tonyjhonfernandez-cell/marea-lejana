extends Node2D
## Fogata o refugio construidos en la playa (pixel art). Sus datos viven en Juego.construcciones.

var datos: Dictionary = {}   ## {"tipo", "x", "y", "combustible", "zona"} (referencia compartida)
var radio := 70.0
var _t := 0.0
var _luz: PointLight2D
var _sprite: Sprite2D


func configurar(d: Dictionary, textura_luz: Texture2D, pivotes: Dictionary) -> void:
	datos = d
	position = Vector2(float(d["x"]), float(d["y"]))
	add_to_group("interactuable")
	add_to_group(tipo())
	_sprite = Sprite2D.new()
	_sprite.texture = load("res://arte/zonas/playa/props/%s.png" % tipo()) as Texture2D
	_sprite.centered = false
	var pv: Array = pivotes.get(tipo(), [0, 0])
	_sprite.offset = -Vector2(float(pv[0]), float(pv[1]))
	add_child(_sprite)
	if tipo() == "fogata":
		_luz = PointLight2D.new()
		_luz.texture = textura_luz
		_luz.texture_scale = 3.2
		_luz.color = Color(1.0, 0.72, 0.4)
		_luz.energy = 1.2
		_luz.position = Vector2(0, -24)
		add_child(_luz)
	else:
		radio = 110.0


func tipo() -> String:
	return str(datos.get("tipo", ""))


func encendida() -> bool:
	return tipo() == "fogata" and float(datos.get("combustible", 0.0)) > 0.0


func _process(delta: float) -> void:
	_t += delta
	if tipo() == "fogata":
		if encendida():
			# 1 de combustible dura un día y medio de juego
			datos["combustible"] = maxf(0.0, float(datos["combustible"]) - delta / (1.5 * Juego.duracion_ciclo()))
		_luz.enabled = encendida()
		_luz.energy = 1.1 + sin(_t * 9.0) * 0.1
		queue_redraw()


func texto_accion() -> String:
	if tipo() == "refugio":
		return "Dormir hasta el amanecer" if Juego.hora() >= 17.0 or Juego.hora() < 5.0 else "Descansar en el refugio"
	for s: Dictionary in Juego.inventario:
		if not s.is_empty() and Datos.objeto(str(s["id"])).has("cocinar") and encendida():
			return "Cocinar / hervir"
	if Juego.contar("rama") > 0:
		return "Avivar el fuego (1 rama)" if encendida() else "Encender (1 rama)"
	return "Calentarse" if encendida() else "Fogata apagada: trae ramas"


func interactuar(zona: Node) -> void:
	if tipo() == "refugio":
		if Juego.hora() >= 17.0 or Juego.hora() < 5.0:
			zona.call("dormir")
		else:
			Juego.cambiar("energia", 12.0)
			Juego.cambiar("animo", 4.0)
			Juego.avisar("Descansas un rato a la sombra. Duerme aquí cuando caiga la tarde.")
		return
	if encendida():
		var msg := Juego.cocinar_algo()
		if msg != "":
			Juego.avisar(msg)
			return
	if Juego.quitar("rama", 1):
		datos["combustible"] = minf(1.0, float(datos.get("combustible", 0.0)) + 0.35)
		Juego.avisar("El fuego crepita con fuerza.")
	elif encendida():
		Juego.avisar("El calor te reconforta.")
	else:
		Juego.avisar("Necesitas ramas para encenderla.")


func _draw() -> void:
	if not encendida():
		return
	# Llamas animadas en pixel art
	for i in 5:
		var fase := _t * 7.0 + i * 1.7
		var alto := 22.0 + sin(fase) * 6.0 + i * 2.0
		var x := -14.0 + i * 7.0 + sin(fase * 0.7) * 2.0
		var ancho := 9.0 - absf(i - 2.0) * 1.5
		draw_colored_polygon(PackedVector2Array([Vector2(x - ancho, -4), Vector2(x, -4 - alto), Vector2(x + ancho, -4)]), Color(0.95, 0.42, 0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(x - ancho * 0.5, -4), Vector2(x, -4 - alto * 0.6), Vector2(x + ancho * 0.5, -4)]), Color(1.0, 0.78, 0.25))
	for i in 3:
		var y := -40.0 - fmod(_t * 30.0 + i * 20.0, 60.0)
		draw_rect(Rect2(Vector2(sin(_t * 3.0 + i) * 6.0, y), Vector2(2, 2)), Color(1.0, 0.7, 0.3, 0.8))
