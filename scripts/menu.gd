extends Control
## Menú inicial: Nueva partida, Continuar y Salir.

var _t := 0.0
var _continuar: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var caja := VBoxContainer.new()
	caja.anchor_left = 0.5
	caja.anchor_right = 0.5
	caja.anchor_top = 0.5
	caja.anchor_bottom = 0.5
	caja.offset_left = -260
	caja.offset_right = 260
	caja.offset_top = -260
	caja.offset_bottom = 300
	caja.add_theme_constant_override("separation", 18)
	add_child(caja)
	var titulo := Label.new()
	titulo.text = "Marea Lejana"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_font_size_override("font_size", 92)
	titulo.add_theme_color_override("font_color", Color("fff3d6"))
	titulo.add_theme_color_override("font_outline_color", Color("1d4f66"))
	titulo.add_theme_constant_override("outline_size", 14)
	caja.add_child(titulo)
	var sub := Label.new()
	sub.text = "Prototipo · Acantilados de Tacana"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 28)
	sub.add_theme_color_override("font_color", Color("e8f4f6"))
	caja.add_child(sub)
	caja.add_child(Control.new())
	var nueva := _boton("Nueva partida", caja)
	nueva.pressed.connect(_nueva)
	_continuar = _boton("Continuar", caja)
	_continuar.disabled = not Juego.hay_partida_guardada()
	_continuar.pressed.connect(_cargar)
	if not OS.has_feature("web"):
		var salir := _boton("Salir", caja)
		salir.pressed.connect(func() -> void: get_tree().quit())
	nueva.grab_focus()


func _boton(texto: String, padre: Control) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size = Vector2(520, 92)
	b.add_theme_font_size_override("font_size", 34)
	padre.add_child(b)
	return b


func _nueva() -> void:
	Juego.nueva_partida()
	get_tree().change_scene_to_file("res://escenas/acantilados.tscn")


func _cargar() -> void:
	if Juego.cargar():
		get_tree().change_scene_to_file("res://escenas/acantilados.tscn")


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	# Fondo: cielo, mar con olas y una franja de playa
	var s := size
	draw_rect(Rect2(Vector2.ZERO, s), Color("f3c98b"))
	draw_rect(Rect2(0, 0, s.x, s.y * 0.45), Color("f7b27a"))
	draw_circle(Vector2(s.x * 0.78, s.y * 0.40), 90.0, Color("ffe1a1"))
	draw_rect(Rect2(0, s.y * 0.45, s.x, s.y * 0.35), Color("2f8fb0"))
	for i in 6:
		var y := s.y * (0.5 + i * 0.05)
		var pts := PackedVector2Array()
		var x := 0.0
		while x <= s.x:
			pts.append(Vector2(x, y + sin(x * 0.01 + _t * (1.0 + i * 0.2)) * 6.0))
			x += 30.0
		draw_polyline(pts, Color(1, 1, 1, 0.25), 3.0)
	draw_rect(Rect2(0, s.y * 0.8, s.x, s.y * 0.2), Color("eed8a4"))
