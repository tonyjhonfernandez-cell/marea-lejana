extends CanvasLayer
## Interfaz: indicadores, reloj, marea, mensajes, mochila, fabricación, diario, pausa y controles táctiles.

signal accion_pulsada
signal fabricar_pedido(receta_id: String)
signal salir_al_menu

const NOMBRES := {"salud": "Salud", "hambre": "Hambre", "sed": "Sed", "energia": "Energía", "temperatura": "Temperatura", "animo": "Ánimo"}
const COLORES := {"salud": "d9534f", "hambre": "e0a23a", "sed": "4aa8d8", "energia": "8bc34a", "temperatura": "f07c3e", "animo": "b38ad6"}

var tactil := false
var _raiz: Control
var _barras: Dictionary = {}
var _reloj: Label
var _marea: Control
var _accion: Label
var _accion_fondo: PanelContainer
var _mensajes: VBoxContainer
var _paneles: Dictionary = {}
var _slots: Array[Button] = []
var _detalle: Label
var _boton_usar: Button
var _slot_sel := -1
var _lista_recetas: VBoxContainer
var _texto_diario: Label
var _fundido: ColorRect
var _intro: Label
var _controles: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	tactil = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_crear_indicadores()
	_crear_reloj()
	_crear_accion_y_mensajes()
	_crear_controles_tactiles()
	_crear_paneles()
	_fundido = ColorRect.new()
	_fundido.color = Color(0, 0, 0, 0)
	_fundido.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fundido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_fundido)
	_intro = _label("", 44, Color.WHITE)
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro.modulate.a = 0.0
	_raiz.add_child(_intro)
	Juego.mensaje.connect(mostrar_mensaje)
	Juego.inventario_cambiado.connect(_refrescar_inventario)
	_refrescar_inventario()


# ---------------------------------------------------------------- Construcción

func _label(texto: String, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 6)
	return l


## Coloca un control con anclas (0..1) y márgenes en píxeles; se adapta a cualquier pantalla.
func _anclar(c: Control, anclas: Rect2, margenes: Rect2) -> void:
	c.anchor_left = anclas.position.x
	c.anchor_top = anclas.position.y
	c.anchor_right = anclas.size.x
	c.anchor_bottom = anclas.size.y
	c.offset_left = margenes.position.x
	c.offset_top = margenes.position.y
	c.offset_right = margenes.size.x
	c.offset_bottom = margenes.size.y


func _estilo(color: Color, radio: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radio)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _crear_indicadores() -> void:
	var caja := VBoxContainer.new()
	caja.position = Vector2(24, 20)
	caja.add_theme_constant_override("separation", 6)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(caja)
	for k: String in Juego.INDICADORES:
		var fila := HBoxContainer.new()
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nombre := _label(str(NOMBRES[k]), 22, Color.WHITE)
		nombre.custom_minimum_size = Vector2(150, 0)
		fila.add_child(nombre)
		var barra := ProgressBar.new()
		barra.custom_minimum_size = Vector2(240, 22)
		barra.show_percentage = false
		barra.max_value = 100.0
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barra.add_theme_stylebox_override("background", _estilo(Color(0, 0, 0, 0.45), 6))
		barra.add_theme_stylebox_override("fill", _estilo(Color(str(COLORES[k])), 6))
		fila.add_child(barra)
		caja.add_child(fila)
		_barras[k] = barra


func _crear_reloj() -> void:
	var caja := VBoxContainer.new()
	_anclar(caja, Rect2(1, 0, 1, 0), Rect2(-380, 20, -24, 140))
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(caja)
	_reloj = _label("", 30, Color.WHITE)
	_reloj.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caja.add_child(_reloj)
	_marea = Control.new()
	_marea.custom_minimum_size = Vector2(356, 64)
	_marea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marea.draw.connect(_dibujar_marea)
	caja.add_child(_marea)


func _dibujar_marea() -> void:
	# Reloj de arena: la arena de abajo muestra cuánto falta para la marea baja.
	var x0 := 300.0
	var c := Color(1, 1, 1, 0.9)
	_marea.draw_colored_polygon(PackedVector2Array([Vector2(x0, 6), Vector2(x0 + 40, 6), Vector2(x0 + 20, 32)]), Color(1, 1, 1, 0.25))
	_marea.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 20, 32), Vector2(x0, 58), Vector2(x0 + 40, 58)]), Color(1, 1, 1, 0.25))
	var nivel := Juego.marea()
	var alto := 26.0 * nivel
	_marea.draw_colored_polygon(PackedVector2Array([Vector2(x0 + 20 - alto * 0.77, 58 - alto), Vector2(x0 + 20 + alto * 0.77, 58 - alto), Vector2(x0 + 40, 58), Vector2(x0, 58)]), Color("4fb0c6"))
	_marea.draw_polyline(PackedVector2Array([Vector2(x0, 6), Vector2(x0 + 40, 6), Vector2(x0, 58), Vector2(x0 + 40, 58), Vector2(x0, 6)]), c, 2.0)
	var estado: String
	if nivel > 0.8:
		estado = "Marea alta"
	elif nivel < 0.2:
		estado = "Marea baja"
	elif Juego.marea_subiendo():
		estado = "Marea subiendo"
	else:
		estado = "Marea bajando"
	var falta := int(Juego.segundos_hasta_bajamar())
	var linea2 := "baja en %d:%02d" % [falta / 60, falta % 60] if nivel >= 0.2 else "¡el casco es accesible!"
	var fuente := _marea.get_theme_default_font()
	var w1 := fuente.get_string_size(estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var w2 := fuente.get_string_size(linea2, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_marea.draw_string_outline(fuente, Vector2(x0 - 12 - w1, 28), estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0, 0, 0.7))
	_marea.draw_string(fuente, Vector2(x0 - 12 - w1, 28), estado, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
	_marea.draw_string_outline(fuente, Vector2(x0 - 12 - w2, 54), linea2, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0, 0, 0, 0.7))
	_marea.draw_string(fuente, Vector2(x0 - 12 - w2, 54), linea2, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.97, 1.0))


func _crear_accion_y_mensajes() -> void:
	var centro := CenterContainer.new()
	_anclar(centro, Rect2(0, 1, 1, 1), Rect2(0, -200, 0, -120))
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(centro)
	_accion_fondo = PanelContainer.new()
	_accion_fondo.add_theme_stylebox_override("panel", _estilo(Color(0, 0, 0, 0.55), 12))
	_accion_fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accion = _label("", 28, Color.WHITE)
	_accion_fondo.add_child(_accion)
	_accion_fondo.visible = false
	centro.add_child(_accion_fondo)
	_mensajes = VBoxContainer.new()
	_anclar(_mensajes, Rect2(0.5, 0, 0.5, 0), Rect2(-420, 150, 420, 600))
	_mensajes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_mensajes)


func _crear_controles_tactiles() -> void:
	_controles = Control.new()
	_controles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controles.visible = tactil
	_raiz.add_child(_controles)
	var joy := preload("res://scripts/tactil.gd").new() as Control
	joy.set("modo", "joystick")
	_anclar(joy, Rect2(0, 1, 0, 1), Rect2(50, -350, 350, -50))
	_controles.add_child(joy)
	var botones := [["Acción", Vector2(-260, -280), 220.0, "accion"], ["Mochila", Vector2(-470, -200), 150.0, "inventario"],
		["Fabricar", Vector2(-420, -380), 150.0, "fabricar"], ["Diario", Vector2(-230, -470), 140.0, "diario"],
		["Pausa", Vector2(-170, 30), 120.0, "pausa"]]
	for b: Array in botones:
		var bt := preload("res://scripts/tactil.gd").new() as Control
		bt.set("texto", b[0])
		var pos: Vector2 = b[1]
		var lado: float = b[2]
		var abajo := 0.0 if b[3] == "pausa" else 1.0
		_anclar(bt, Rect2(1, abajo, 1, abajo), Rect2(pos.x, pos.y, pos.x + lado, pos.y + lado))
		var que: String = b[3]
		bt.connect("pulsado", func() -> void: _pulsado_tactil(que))
		_controles.add_child(bt)


func _pulsado_tactil(que: String) -> void:
	if que == "accion":
		accion_pulsada.emit()
	else:
		alternar_panel(que)


func _crear_panel(nombre: String, titulo: String) -> VBoxContainer:
	var fondo := PanelContainer.new()
	fondo.add_theme_stylebox_override("panel", _estilo(Color(0.12, 0.1, 0.08, 0.94), 18))
	_anclar(fondo, Rect2(0.5, 0.5, 0.5, 0.5), Rect2(-440, -330, 440, 330))
	fondo.visible = false
	_raiz.add_child(fondo)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	fondo.add_child(caja)
	var cab := HBoxContainer.new()
	var t := _label(titulo, 36, Color("f3dca4"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	var cerrar := Button.new()
	cerrar.text = "Cerrar"
	cerrar.custom_minimum_size = Vector2(150, 64)
	cerrar.pressed.connect(cerrar_paneles)
	cab.add_child(cerrar)
	caja.add_child(cab)
	_paneles[nombre] = fondo
	return caja


func _crear_paneles() -> void:
	# Mochila
	var inv := _crear_panel("inventario", "Mochila")
	var rejilla := GridContainer.new()
	rejilla.columns = 6
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	inv.add_child(rejilla)
	for i in Juego.SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(124, 124)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.expand_icon = false
		b.add_theme_font_size_override("font_size", 20)
		var idx := i
		b.pressed.connect(func() -> void: _seleccionar(idx))
		rejilla.add_child(b)
		_slots.append(b)
	_detalle = _label("Toca un objeto para ver qué es.", 24, Color.WHITE)
	_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.custom_minimum_size = Vector2(800, 90)
	inv.add_child(_detalle)
	_boton_usar = Button.new()
	_boton_usar.text = "Comer / beber"
	_boton_usar.custom_minimum_size = Vector2(280, 70)
	_boton_usar.disabled = true
	_boton_usar.pressed.connect(_usar_seleccionado)
	inv.add_child(_boton_usar)
	# Fabricar
	var fab := _crear_panel("fabricar", "Fabricar")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(820, 520)
	fab.add_child(scroll)
	_lista_recetas = VBoxContainer.new()
	_lista_recetas.add_theme_constant_override("separation", 12)
	_lista_recetas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lista_recetas)
	# Diario
	var dia := _crear_panel("diario", "Diario de Inés")
	var scroll2 := ScrollContainer.new()
	scroll2.custom_minimum_size = Vector2(820, 520)
	dia.add_child(scroll2)
	_texto_diario = _label("", 26, Color("f6ead0"))
	_texto_diario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_diario.custom_minimum_size = Vector2(790, 0)
	scroll2.add_child(_texto_diario)
	# Pausa
	var pau := _crear_panel("pausa", "Pausa")
	for par: Array in [["Continuar", "continuar"], ["Guardar partida", "guardar"], ["Salir al menú", "menu"]]:
		var b2 := Button.new()
		b2.text = par[0]
		b2.custom_minimum_size = Vector2(420, 80)
		var que: String = par[1]
		b2.pressed.connect(func() -> void: _opcion_pausa(que))
		pau.add_child(b2)
	var ayuda := _label("PC: WASD/flechas mover · Shift correr · E acción · I mochila · C fabricar · J diario · Esc pausa", 20, Color(0.85, 0.85, 0.85))
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size = Vector2(800, 0)
	pau.add_child(ayuda)


# ---------------------------------------------------------------- Actualización

func _process(_delta: float) -> void:
	for k: String in _barras:
		var barra: ProgressBar = _barras[k]
		barra.value = Juego.ind(k)
	_reloj.text = "Día %d · %s" % [Juego.dia_actual(), Juego.texto_hora()]
	_marea.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	for que: String in ["inventario", "fabricar", "diario", "pausa"]:
		if event.is_action_pressed(que):
			alternar_panel(que)
			get_viewport().set_input_as_handled()
			return


func mostrar_accion(texto: String) -> void:
	_accion_fondo.visible = texto != "" and not hay_panel_abierto()
	if texto != "":
		_accion.text = ("Acción · " if tactil else "E · ") + texto


func mostrar_mensaje(texto: String) -> void:
	var l := _label(texto, 28, Color("fff6dc"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(840, 0)
	_mensajes.add_child(l)
	while _mensajes.get_child_count() > 4:
		_mensajes.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func hay_panel_abierto() -> bool:
	for p: Control in _paneles.values():
		if p.visible:
			return true
	return false


func alternar_panel(nombre: String) -> void:
	var p: Control = _paneles[nombre]
	if p.visible:
		cerrar_paneles()
		return
	cerrar_paneles()
	p.visible = true
	_controles.visible = false
	get_tree().paused = true
	if nombre == "fabricar":
		_refrescar_recetas()
	elif nombre == "diario":
		var partes: Array[String] = []
		for i in range(Juego.diario.size() - 1, -1, -1):
			partes.append(Juego.diario[i])
		_texto_diario.text = "\n\n".join(partes)
	elif nombre == "inventario":
		_refrescar_inventario()


func cerrar_paneles() -> void:
	for p: Control in _paneles.values():
		p.visible = false
	_controles.visible = tactil
	get_tree().paused = false


func _opcion_pausa(que: String) -> void:
	match que:
		"continuar":
			cerrar_paneles()
		"guardar":
			cerrar_paneles()
			Juego.avisar("Partida guardada." if Juego.guardar() else "No se pudo guardar.")
		"menu":
			get_tree().paused = false
			salir_al_menu.emit()


static var _iconos: Dictionary = {}


func _icono(id: String) -> Texture2D:
	if _iconos.has(id):
		return _iconos[id] as Texture2D
	var ruta := "res://arte/objetos/obj_%s.png" % id
	var tex: Texture2D
	if ResourceLoader.exists(ruta):
		tex = load(ruta) as Texture2D
	else:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		var col := Color(str(Datos.objeto(id).get("color", "#888888")))
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length()
				if d < 26.0:
					img.set_pixel(x, y, col.lightened(0.25) if d < 12.0 else col)
				elif d < 29.0:
					img.set_pixel(x, y, col.darkened(0.4))
		tex = ImageTexture.create_from_image(img)
	_iconos[id] = tex
	return tex


func _refrescar_inventario() -> void:
	if _slots.is_empty():
		return
	for i in Juego.SLOTS:
		var s: Dictionary = Juego.inventario[i]
		var b := _slots[i]
		if s.is_empty():
			b.text = ""
			b.icon = null
		else:
			var id: String = s["id"]
			b.icon = _icono(id)
			b.text = "%s\nx%d" % [Datos.nombre(id).split(" ")[0], int(s["cant"])]
	_seleccionar(_slot_sel)


func _seleccionar(i: int) -> void:
	_slot_sel = i
	if i < 0 or Juego.inventario[i].is_empty():
		_detalle.text = "Toca un objeto para ver qué es."
		_boton_usar.disabled = true
		return
	var id: String = Juego.inventario[i]["id"]
	var o := Datos.objeto(id)
	_detalle.text = "%s (x%d): %s" % [Datos.nombre(id), int(Juego.inventario[i]["cant"]), str(o.get("desc", ""))]
	_boton_usar.disabled = not o.has("comer")


func _usar_seleccionado() -> void:
	var msg := Juego.usar(_slot_sel)
	if msg != "":
		_detalle.text = msg


func _refrescar_recetas() -> void:
	for c in _lista_recetas.get_children():
		c.queue_free()
	for r: Dictionary in Datos.recetas:
		var fila := HBoxContainer.new()
		var entradas: Dictionary = r["entradas"]
		var partes: Array[String] = []
		for id: String in entradas:
			partes.append("%d %s (%d)" % [int(entradas[id]), Datos.nombre(id), Juego.contar(id)])
		var texto := _label("%s\n%s" % [str(r["nombre"]), ", ".join(partes)], 24, Color.WHITE)
		texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(texto)
		var b := Button.new()
		b.text = "Construir" if r.has("construye") else "Fabricar"
		b.custom_minimum_size = Vector2(200, 72)
		b.disabled = not Juego.puede_fabricar(r)
		var rid: String = r["id"]
		b.pressed.connect(func() -> void: fabricar_pedido.emit(rid))
		fila.add_child(b)
		_lista_recetas.add_child(fila)


func refrescar_recetas() -> void:
	if (_paneles["fabricar"] as Control).visible:
		_refrescar_recetas()


## Pantalla a negro y de vuelta (para dormir o desmayarse).
func fundido(callback: Callable, texto: String = "") -> void:
	var tw := create_tween()
	tw.tween_property(_fundido, "color:a", 1.0, 0.8)
	if texto != "":
		_intro.text = texto
		tw.tween_property(_intro, "modulate:a", 1.0, 0.4)
		tw.tween_interval(1.4)
	tw.tween_callback(callback)
	tw.tween_property(_intro, "modulate:a", 0.0, 0.4)
	tw.tween_property(_fundido, "color:a", 0.0, 0.8)


## Texto de introducción sobre negro al empezar una partida nueva.
func intro(lineas: Array[String], al_terminar: Callable) -> void:
	_fundido.color.a = 1.0
	var tw := create_tween()
	for l: String in lineas:
		tw.tween_callback(func() -> void: _intro.text = l)
		tw.tween_property(_intro, "modulate:a", 1.0, 0.8)
		tw.tween_interval(2.4)
		tw.tween_property(_intro, "modulate:a", 0.0, 0.7)
	tw.tween_callback(al_terminar)
	tw.tween_property(_fundido, "color:a", 0.0, 2.2)


func mostrar_diario_nuevo() -> void:
	alternar_panel("diario")
