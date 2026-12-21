extends Node2D
## Fogata o refugio construidos por la protagonista. Sus datos viven en Juego.construcciones.

var datos: Dictionary = {}   ## {"tipo", "x", "y", "combustible"} (referencia compartida)
var _t := 0.0
var _luz: PointLight2D


func configurar(d: Dictionary, textura_luz: Texture2D) -> void:
	datos = d
	position = Vector2(float(d["x"]), float(d["y"]))
	add_to_group("interactuable")
	add_to_group(str(d["tipo"]))
	if tipo() == "fogata":
		_luz = PointLight2D.new()
		_luz.texture = textura_luz
		_luz.texture_scale = 2.6
		_luz.color = Color(1.0, 0.72, 0.4)
		_luz.energy = 1.2
		_luz.position = Vector2(0, -20)
		add_child(_luz)
	else:
		var cuerpo := StaticBody2D.new()
		for x in [-62.0, 62.0]:
			var forma := CollisionShape2D.new()
			var c := CircleShape2D.new()
			c.radius = 12.0
			forma.shape = c
			forma.position = Vector2(x, -4)
			cuerpo.add_child(forma)
		add_child(cuerpo)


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
		if _luz != null:
			_luz.enabled = encendida()
			_luz.energy = 1.1 + sin(_t * 9.0) * 0.08
		queue_redraw()


func texto_accion() -> String:
	if tipo() == "refugio":
		return "Dormir" if Juego.es_noche() or Juego.ind("energia") < 40.0 else "Descansar en el refugio"
	for s: Dictionary in Juego.inventario:
		if not s.is_empty() and Datos.objeto(str(s["id"])).has("cocinar") and encendida():
			return "Cocinar / hervir"
	if Juego.contar("rama") > 0:
		return "Avivar el fuego (1 rama)" if encendida() else "Encender (1 rama)"
	return "Calentarse" if encendida() else "Fogata apagada: trae ramas"


func interactuar(mundo: Node) -> void:
	if tipo() == "refugio":
		mundo.call("dormir")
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
	Dibujo.dibujar(self, tipo(), _t, {"encendida": encendida()})
