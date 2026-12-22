extends Control
## Control táctil: joystick (modo "joystick"), joystick flotante invisible (modo "flotante":
## aparece donde se toca dentro de su zona y desaparece al soltar) o botón (modo "boton").
## Usa eventos multitáctiles para poder moverse y pulsar a la vez. En PC los botones también aceptan clic.

signal pulsado

var modo := "boton"
var texto := ""
var imagen: Texture2D
var excluir: Callable          ## Devuelve true si un toque en ese punto es para otra cosa (p. ej. el cartel)
var radio_flotante := 150.0
var _centro := Vector2.ZERO    ## Centro del joystick flotante (coordenadas globales)
var _dedo := -1
var _vector := Vector2.ZERO
var _apretado := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var toque := event as InputEventScreenTouch
		if toque.pressed and _dedo == -1 and get_global_rect().has_point(toque.position):
			if excluir.is_valid() and bool(excluir.call(toque.position)):
				return
			_dedo = toque.index
			_apretado = true
			if modo == "boton":
				pulsado.emit()
			elif modo == "flotante":
				_centro = toque.position
				_actualizar(toque.position)
			else:
				_actualizar(toque.position)
			get_viewport().set_input_as_handled()
		elif not toque.pressed and toque.index == _dedo:
			_soltar()
		queue_redraw()
	elif event is InputEventScreenDrag:
		var arrastre := event as InputEventScreenDrag
		if arrastre.index == _dedo and modo != "boton":
			_actualizar(arrastre.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not DisplayServer.is_touchscreen_available() and modo == "boton":
		var clic := event as InputEventMouseButton
		if clic.button_index == MOUSE_BUTTON_LEFT and modo == "boton":
			if clic.pressed and get_global_rect().has_point(clic.position) and not get_tree().paused:
				_apretado = true
				pulsado.emit()
				get_viewport().set_input_as_handled()
			elif not clic.pressed:
				_apretado = false
			queue_redraw()


func _soltar() -> void:
	_dedo = -1
	_apretado = false
	_vector = Vector2.ZERO
	if modo != "boton":
		Juego.vector_tactil = Vector2.ZERO
	queue_redraw()


func _actualizar(pos_global: Vector2) -> void:
	var centro := _centro if modo == "flotante" else get_global_rect().get_center()
	var radio := radio_flotante if modo == "flotante" else size.x * 0.4
	var v := (pos_global - centro) / radio
	if modo == "flotante" and v.length() > 1.0:
		_centro = pos_global - v.normalized() * radio  # el joystick sigue al dedo si se aleja mucho
		v = v.normalized()
	_vector = v.limit_length(1.0) if v.length() > 0.2 else Vector2.ZERO
	Juego.vector_tactil = _vector
	queue_redraw()


func _draw() -> void:
	if modo == "flotante":
		if _dedo == -1:
			return  # invisible mientras no se toca
		var c := _centro - get_global_rect().position
		draw_circle(c, radio_flotante, Color(1, 1, 1, 0.10))
		draw_arc(c, radio_flotante, 0, TAU, 64, Color(1, 1, 1, 0.35), 3.0)
		draw_circle(c + _vector * radio_flotante, radio_flotante * 0.38, Color(1, 1, 1, 0.38))
		return
	var centro := size / 2.0
	if imagen != null:
		var brillo := Color(1.15, 1.15, 1.15) if _apretado else Color.WHITE
		draw_texture_rect(imagen, Rect2(Vector2.ZERO, size), false, brillo)
		if modo == "joystick" and _vector != Vector2.ZERO:
			draw_circle(centro + _vector * size.x * 0.33, size.x * 0.09, Color(1, 1, 1, 0.35))
		return
	if modo == "joystick":
		draw_circle(centro, size.x * 0.45, Color(1, 1, 1, 0.18))
		draw_arc(centro, size.x * 0.45, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0)
		draw_circle(centro + _vector * size.x * 0.4, size.x * 0.18, Color(1, 1, 1, 0.55))
	else:
		var alfa := 0.55 if _apretado else 0.32
		draw_circle(centro, size.x * 0.48, Color(0.1, 0.1, 0.1, alfa))
		draw_arc(centro, size.x * 0.48, 0, TAU, 48, Color(1, 1, 1, 0.6), 3.0)
		var fuente := get_theme_default_font()
		var tam := 24
		var ancho := fuente.get_string_size(texto, HORIZONTAL_ALIGNMENT_CENTER, -1, tam).x
		draw_string(fuente, Vector2(centro.x - ancho / 2.0, centro.y + 9), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color.WHITE)
