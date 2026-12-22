extends CanvasLayer
## Interfaz con el estilo pixel art del juego:
## indicadores con íconos, marco del reloj con día, hora, marea y zona, cartel de acciones junto al objeto,
## mochila, fabricación, diario, pausa y controles táctiles (cruceta, botón E y mochila).

signal accion_pulsada(indice: int)
signal fabricar_pedido(receta_id: String)
signal salir_al_menu

const AZUL := Color(0.09, 0.14, 0.19, 0.92)
const BORDE := Color(0.42, 0.53, 0.60)
const TEXTO := Color(0.95, 0.96, 0.97)
const CELESTE := Color(0.55, 0.80, 0.93)
const DORADO := Color(0.95, 0.85, 0.62)
const ESCALA_UI := 1.43   ## El arte de la interfaz se dibujó para 1344 px de ancho

var tactil := false
var _raiz: Control
var _valores: Dictionary = {}
var _banner: TextureRect
var _txt_dia: Label
var _txt_marea: Label
var _txt_zona: Label
var _iconos_banner: Control
var _cartel: PanelContainer
var _cartel_texto: Label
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
var _boton_mochila_txt: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	tactil = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_raiz = Control.new()
	_raiz.theme = Juego.tema()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_crear_indicadores()
	_crear_banner()
	_crear_cartel_y_mensajes()
	_crear_controles()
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


# ---------------------------------------------------------------- Utilidades

func _label(texto: String, tam: int, color: Color, sombra: bool = true) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	if sombra:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.07, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func estilo_panel(fondo: Color = AZUL, radio: int = 8, borde: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fondo
	s.border_color = BORDE
	s.set_border_width_all(borde)
	s.set_corner_radius_all(radio)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	return s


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


func _imagen(ruta: String, tam: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(ruta) as Texture2D
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = tam
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ---------------------------------------------------------------- Construcción

func _crear_indicadores() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", estilo_panel())
	panel.position = Vector2(24, 24)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(panel)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 7)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(fila)
	for k: String in Juego.INDICADORES:
		fila.add_child(_imagen("res://arte/ui/ico_%s.png" % k, Vector2(24, 24)))
		var v := _label("0", 23, TEXTO)
		v.custom_minimum_size = Vector2(66 if k == "temperatura" else 34, 0)
		fila.add_child(v)
		_valores[k] = v


func _crear_banner() -> void:
	var tex := load("res://arte/ui/banner.png") as Texture2D
	var tam := Vector2(tex.get_width(), tex.get_height()) * ESCALA_UI
	_banner = TextureRect.new()
	_banner.texture = tex
	_banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_banner.stretch_mode = TextureRect.STRETCH_SCALE
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anclar(_banner, Rect2(0.5, 0, 0.5, 0), Rect2(-tam.x / 2.0, 8, tam.x / 2.0, 8 + tam.y))
	_raiz.add_child(_banner)
	var k := ESCALA_UI
	# Paneles del marco (en píxeles del arte original): izquierdo, derecho y etiqueta de la zona
	_txt_dia = _label("", 22, TEXTO)
	_txt_dia.position = Vector2(70, 18) * k
	_txt_dia.size = Vector2(100, 30) * k
	_txt_dia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_txt_dia)
	_txt_marea = _label("", 22, CELESTE)
	_txt_marea.position = Vector2(258, 18) * k
	_txt_marea.size = Vector2(112, 30) * k
	_txt_marea.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_txt_marea)
	_txt_zona = _label("", 15, TEXTO)
	_txt_zona.position = Vector2(128, 55) * k
	_txt_zona.size = Vector2(150, 20) * k
	_txt_zona.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txt_zona.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_child(_txt_zona)
	_iconos_banner = Control.new()
	_iconos_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_iconos_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_iconos_banner.draw.connect(_dibujar_iconos_banner)
	_banner.add_child(_iconos_banner)
	# Botones pequeños para fabricar, diario y pausa (también sirven con ratón)
	var caja := HBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	_anclar(caja, Rect2(1, 0, 1, 0), Rect2(-420, 24, -24, 74))
	caja.alignment = BoxContainer.ALIGNMENT_END
	_raiz.add_child(caja)
	for par: Array in [["Fabricar", "fabricar"], ["Diario", "diario"], ["Pausa", "pausa"]]:
		var b := Button.new()
		b.text = par[0]
		b.custom_minimum_size = Vector2(124, 50)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 22)
		var que: String = par[1]
		b.pressed.connect(func() -> void: alternar_panel(que))
		caja.add_child(b)


func _dibujar_iconos_banner() -> void:
	var k := ESCALA_UI
	# Sol (de día) o luna (de noche) a la izquierda
	var c := Vector2(52, 33) * k
	if Juego.es_noche():
		_iconos_banner.draw_circle(c, 9.0 * k, Color(0.93, 0.93, 0.85))
		_iconos_banner.draw_circle(c + Vector2(4, -3) * k, 8.0 * k, Color(0.11, 0.17, 0.23))
	else:
		for i in 8:
			var a := TAU * i / 8.0
			_iconos_banner.draw_line(c + Vector2(cos(a), sin(a)) * 8.0 * k, c + Vector2(cos(a), sin(a)) * 12.0 * k, Color(0.98, 0.78, 0.30), 2.5)
		_iconos_banner.draw_circle(c, 6.5 * k, Color(0.99, 0.80, 0.33))
	# Reloj de arena a la derecha
	var r := Vector2(246, 33) * k
	var w := 6.0 * k
	var h := 10.0 * k
	var col := CELESTE
	_iconos_banner.draw_line(r + Vector2(-w, -h), r + Vector2(w, -h), col, 3.0)
	_iconos_banner.draw_line(r + Vector2(-w, h), r + Vector2(w, h), col, 3.0)
	_iconos_banner.draw_colored_polygon(PackedVector2Array([r + Vector2(-w + 1, -h + 2), r + Vector2(w - 1, -h + 2), r]), col.darkened(0.1))
	_iconos_banner.draw_colored_polygon(PackedVector2Array([r, r + Vector2(w - 1, h - 2), r + Vector2(-w + 1, h - 2)]), col.darkened(0.1))


func _crear_cartel_y_mensajes() -> void:
	_cartel = PanelContainer.new()
	_cartel.add_theme_stylebox_override("panel", estilo_panel(Color(0.08, 0.12, 0.16, 0.88), 6, 2))
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel.visible = false
	_raiz.add_child(_cartel)
	_cartel_texto = _label("", 30 if tactil else 24, TEXTO, false)
	_cartel_texto.add_theme_constant_override("line_spacing", 2)
	_cartel.add_child(_cartel_texto)
	_mensajes = VBoxContainer.new()
	_anclar(_mensajes, Rect2(0.5, 0, 0.5, 0), Rect2(-430, 190, 430, 600))
	_mensajes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(_mensajes)


func _crear_controles() -> void:
	# Botón E (acción) y mochila: siempre visibles, abajo a la derecha (más grandes en pantallas táctiles)
	var e := preload("res://scripts/tactil.gd").new() as Control
	e.set("imagen", load("res://arte/ui/boton_e.png"))
	if tactil:
		_anclar(e, Rect2(1, 1, 1, 1), Rect2(-450, -160, -320, -30))
	else:
		_anclar(e, Rect2(1, 1, 1, 1), Rect2(-386, -112, -324, -52))
	e.connect("pulsado", func() -> void: accion_pulsada.emit(0))
	_raiz.add_child(e)
	var etiqueta := PanelContainer.new()
	etiqueta.add_theme_stylebox_override("panel", estilo_panel(Color(0.08, 0.12, 0.16, 0.9), 6, 2))
	_anclar(etiqueta, Rect2(1, 1, 1, 1), Rect2(-300, -104, -128, -58))
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boton_mochila_txt = _label("Mochila" if tactil else "Mochila [I]", 24, TEXTO, false)
	_boton_mochila_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.add_child(_boton_mochila_txt)
	_raiz.add_child(etiqueta)
	var mochila := preload("res://scripts/tactil.gd").new() as Control
	mochila.set("imagen", load("res://arte/ui/mochila.png"))
	if tactil:
		_anclar(mochila, Rect2(1, 1, 1, 1), Rect2(-130, -140, -20, -30))
	else:
		_anclar(mochila, Rect2(1, 1, 1, 1), Rect2(-118, -122, -26, -30))
	mochila.connect("pulsado", func() -> void: alternar_panel("inventario"))
	_raiz.add_child(mochila)
	# Joystick flotante invisible: se toca en cualquier parte de la mitad izquierda (solo táctil)
	_controles = Control.new()
	_controles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_controles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controles.visible = tactil
	_raiz.add_child(_controles)
	var joystick := preload("res://scripts/tactil.gd").new() as Control
	joystick.set("modo", "flotante")
	joystick.set("excluir", func(p: Vector2) -> bool: return _cartel.visible and _cartel.get_global_rect().grow(16).has_point(p))
	_anclar(joystick, Rect2(0, 0, 0.5, 1), Rect2(0, 120, 0, 0))
	_controles.add_child(joystick)


func _crear_panel(nombre: String, titulo: String) -> VBoxContainer:
	var fondo := PanelContainer.new()
	var est := estilo_panel(Color(0.08, 0.12, 0.16, 0.96), 12, 3)
	est.content_margin_left = 28
	est.content_margin_right = 28
	est.content_margin_top = 20
	est.content_margin_bottom = 20
	fondo.add_theme_stylebox_override("panel", est)
	_anclar(fondo, Rect2(0.5, 0.5, 0.5, 0.5), Rect2(-460, -340, 460, 340))
	fondo.visible = false
	_raiz.add_child(fondo)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 14)
	fondo.add_child(caja)
	var cab := HBoxContainer.new()
	var t := _label(titulo, 36, DORADO)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	var cerrar := Button.new()
	cerrar.text = "Cerrar"
	cerrar.custom_minimum_size = Vector2(150, 60)
	cerrar.pressed.connect(cerrar_paneles)
	cab.add_child(cerrar)
	caja.add_child(cab)
	_paneles[nombre] = fondo
	return caja


func _crear_paneles() -> void:
	var inv := _crear_panel("inventario", "Mochila")
	var rejilla := GridContainer.new()
	rejilla.columns = 6
	rejilla.add_theme_constant_override("h_separation", 10)
	rejilla.add_theme_constant_override("v_separation", 10)
	inv.add_child(rejilla)
	for i in Juego.SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(130, 124)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", 19)
		var idx := i
		b.pressed.connect(func() -> void: _seleccionar(idx))
		rejilla.add_child(b)
		_slots.append(b)
	_detalle = _label("Toca un objeto para ver qué es.", 24, TEXTO)
	_detalle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detalle.custom_minimum_size = Vector2(840, 90)
	inv.add_child(_detalle)
	_boton_usar = Button.new()
	_boton_usar.text = "Comer / beber"
	_boton_usar.custom_minimum_size = Vector2(280, 66)
	_boton_usar.disabled = true
	_boton_usar.pressed.connect(_usar_seleccionado)
	inv.add_child(_boton_usar)
	var fab := _crear_panel("fabricar", "Fabricar")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(840, 520)
	fab.add_child(scroll)
	_lista_recetas = VBoxContainer.new()
	_lista_recetas.add_theme_constant_override("separation", 12)
	_lista_recetas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_lista_recetas)
	var dia := _crear_panel("diario", "Diario de Inés")
	var scroll2 := ScrollContainer.new()
	scroll2.custom_minimum_size = Vector2(840, 520)
	dia.add_child(scroll2)
	_texto_diario = _label("", 26, Color("f6ead0"))
	_texto_diario.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto_diario.custom_minimum_size = Vector2(810, 0)
	scroll2.add_child(_texto_diario)
	var pau := _crear_panel("pausa", "Pausa")
	for par: Array in [["Continuar", "continuar"], ["Guardar partida", "guardar"], ["Salir al menú", "menu"]]:
		var b2 := Button.new()
		b2.text = par[0]
		b2.custom_minimum_size = Vector2(420, 78)
		var que: String = par[1]
		b2.pressed.connect(func() -> void: _opcion_pausa(que))
		pau.add_child(b2)
	var ayuda := _label("PC: WASD/flechas mover · Shift correr · E acción · I mochila · C fabricar · J diario · Esc pausa", 20, Color(0.82, 0.86, 0.9))
	ayuda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ayuda.custom_minimum_size = Vector2(840, 0)
	pau.add_child(ayuda)


# ---------------------------------------------------------------- Actualización

func _process(_delta: float) -> void:
	for k: String in _valores:
		var l: Label = _valores[k]
		var v := Juego.ind(k)
		l.text = "%d°C" % int(round(8.0 + v * 0.27)) if k == "temperatura" else str(int(round(v)))
		l.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5) if v < 20.0 and k != "temperatura" else TEXTO)
	_txt_dia.text = "DÍA %d • %s" % [Juego.dia_actual(), Juego.texto_hora()]
	var nivel := Juego.marea()
	if nivel > 0.8:
		_txt_marea.text = "MAREA ALTA"
	elif nivel < 0.2:
		_txt_marea.text = "MAREA BAJA"
	elif Juego.marea_subiendo():
		_txt_marea.text = "SUBE MAREA"
	else:
		_txt_marea.text = "BAJA MAREA"
	_txt_zona.text = Juego.zona_nombre.to_upper()
	_iconos_banner.queue_redraw()


var _lineas_cartel := 0


## Tocar (o hacer clic) una vez sobre el cartel hace esa acción; con dos opciones, la línea tocada.
func _input(event: InputEvent) -> void:
	if not _cartel.visible or hay_panel_abierto():
		return
	var punto := Vector2.INF
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		punto = (event as InputEventScreenTouch).position
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		punto = (event as InputEventMouseButton).position
	if punto == Vector2.INF:
		return
	var r := _cartel.get_global_rect().grow(16)
	if r.has_point(punto):
		var alto := r.size.y / maxf(1.0, float(_lineas_cartel))
		var indice := clampi(int((punto.y - r.position.y) / alto), 0, maxi(0, _lineas_cartel - 1))
		accion_pulsada.emit(indice)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	for que: String in ["inventario", "fabricar", "diario", "pausa"]:
		if event.is_action_pressed(que):
			alternar_panel(que)
			get_viewport().set_input_as_handled()
			return


## Cartel con las acciones posibles junto al objeto más cercano (pos en pantalla).
func mostrar_acciones(lineas: Array[String], pos: Vector2) -> void:
	_cartel.visible = not lineas.is_empty() and not hay_panel_abierto()
	if not _cartel.visible:
		return
	var prefijo := "• " if tactil else "[E] "
	_lineas_cartel = lineas.size()
	var partes: Array[String] = []
	for l: String in lineas:
		partes.append(prefijo + l)
	_cartel_texto.text = "\n".join(partes)
	_cartel.reset_size()
	var vista := _raiz.get_viewport_rect().size
	var p := pos + Vector2(10, -_cartel.size.y - 4) if pos != Vector2.ZERO else Vector2((vista.x - _cartel.size.x) / 2.0, vista.y - 220)
	p.x = clampf(p.x, 10, vista.x - _cartel.size.x - 10)
	p.y = clampf(p.y, 140, vista.y - _cartel.size.y - 10)
	_cartel.position = p


## Compatibilidad con la escena de la playa.
func mostrar_accion(texto: String) -> void:
	var l: Array[String] = []
	if texto != "":
		l.append(texto)
	mostrar_acciones(l, Vector2.ZERO)


func mostrar_mensaje(texto: String) -> void:
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", estilo_panel(Color(0.08, 0.12, 0.16, 0.82), 6, 1))
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := _label(texto, 26, Color("fff6dc"), false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(l)
	_mensajes.add_child(caja)
	while _mensajes.get_child_count() > 3:
		_mensajes.get_child(0).free()
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(caja, "modulate:a", 0.0, 0.8)
	tw.tween_callback(caja.queue_free)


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
	_cartel.visible = false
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
				if d < 24.0:
					img.set_pixel(x, y, col.lightened(0.25) if d < 11.0 else col)
				elif d < 27.0:
					img.set_pixel(x, y, col.darkened(0.45))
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
		var texto := _label("%s\n%s" % [str(r["nombre"]), ", ".join(partes)], 24, TEXTO)
		texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fila.add_child(texto)
		var b := Button.new()
		b.text = "Construir" if r.has("construye") else "Fabricar"
		b.custom_minimum_size = Vector2(200, 70)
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
		tw.tween_interval(2.2)
		tw.tween_property(_intro, "modulate:a", 0.0, 0.7)
	tw.tween_callback(al_terminar)
	tw.tween_property(_fundido, "color:a", 0.0, 2.0)


func mostrar_diario_nuevo() -> void:
	alternar_panel("diario")
