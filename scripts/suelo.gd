extends Node2D
## Dibuja el suelo de la playa: selva al norte, arena, arena mojada y el mar que sube y baja.

const ANCHO := 3200.0
const ALTO := 2300.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var tex := load("res://arte/suelo/arena.png") as Texture2D if ResourceLoader.exists("res://arte/suelo/arena.png") else null
	if tex != null:
		draw_texture_rect(tex, Rect2(0, 0, ANCHO, ALTO), true)
	else:
		draw_rect(Rect2(0, 0, ANCHO, ALTO), Color("eed8a4"))
		# Granos de arena (pocos, fijos)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in 500:
			var p := Vector2(rng.randf() * ANCHO, 200 + rng.randf() * (ALTO - 200))
			draw_circle(p, rng.randf_range(1.5, 3.0), Color("dcc28c"))
	# Selva al norte (zona aún cerrada en el prototipo)
	draw_rect(Rect2(0, 0, ANCHO, 210), Color("2f6b33"))
	for i in 40:
		var x := i * 82.0 + 20.0
		draw_circle(Vector2(x, 205 + sin(i * 1.7) * 10.0), 46.0, Color("3a7d3a"))
		draw_circle(Vector2(x + 30, 170 + cos(i * 1.3) * 12.0), 40.0, Color("2a5f2d"))
	# Mar: arena mojada, espuma y agua
	var costa := Juego.linea_costa()
	draw_rect(Rect2(0, costa - 70, ANCHO, 80), Color("d6bb85"))
	var ola := PackedVector2Array()
	ola.append(Vector2(0, ALTO + 50))
	var paso := 40.0
	var x2 := 0.0
	while x2 <= ANCHO:
		ola.append(Vector2(x2, costa + sin(x2 * 0.012 + _t * 1.6) * 8.0))
		x2 += paso
	ola.append(Vector2(ANCHO, ALTO + 50))
	draw_colored_polygon(ola, Color("e9f5f2"))
	var agua := PackedVector2Array()
	agua.append(Vector2(0, ALTO + 50))
	x2 = 0.0
	while x2 <= ANCHO:
		agua.append(Vector2(x2, costa + 10 + sin(x2 * 0.012 + _t * 1.6) * 8.0))
		x2 += paso
	agua.append(Vector2(ANCHO, ALTO + 50))
	draw_colored_polygon(agua, Color("4fb0c6"))
	draw_rect(Rect2(0, costa + 120, ANCHO, ALTO), Color("2f8fb0"))
	draw_rect(Rect2(0, costa + 320, ANCHO, ALTO), Color("1f6f94"))
