extends Node
## Estado global de la partida (autoload "Juego"):
## indicadores, inventario, reloj del día, marea, diario y guardado.

signal inventario_cambiado
signal mensaje(texto: String)

const RUTA_GUARDADO := "user://partida.json"
const RUTA_AJUSTES := "user://ajustes.json"
const ESCENAS := {"playa": "res://escenas/playa.tscn", "acantilados": "res://escenas/acantilados.tscn"}
## Objetivos de la Parte 1, en orden. Se marcan con completar(id).
const OBJETIVOS: Array[Array] = [
	["agua", "Bebe algo: la sed aprieta"],
	["restos", "Revisa los restos del barco en la playa"],
	["bodega", "Entra a la bodega por el boquete del casco"],
	["cubierta", "Sube a la cubierta por el palo caído (con marea baja)"],
	["coco", "Abre un coco con algo afilado"],
	["lianas", "Corta lianas en el borde de la selva"],
	["fogata", "Enciende una fogata en la arena"],
	["refugio", "Construye un refugio antes de la noche"],
	["acantilados", "Explora los acantilados por el sendero del este"],
	["dormir", "Duerme en el refugio"],
]
const RESTOS_TOTAL := 4
const SLOTS := 12
const MAX_PILA := 20
const INDICADORES: Array[String] = ["salud", "hambre", "sed", "energia", "temperatura", "animo"]
const POS_INICIO := Vector2(1500, 1180)

var indicadores: Dictionary = {}
var inventario: Array[Dictionary] = []
var tiempo: float = 0.0          ## Segundos de juego desde el día 1 a las 06:00
var eventos: Dictionary = {}     ## Lo que pasó hoy (para el diario)
var diario: Array[String] = []
var construcciones: Array[Dictionary] = []
var recolectados: Dictionary = {}  ## id del objeto del mapa -> día en que se recogió
var flags: Dictionary = {}
var pos_jugador: Vector2 = POS_INICIO
var vector_tactil: Vector2 = Vector2.ZERO  ## Lo escribe el joystick táctil
var mostrar_intro := true
var zona_nombre := "Playa del naufragio"
var zona := "playa"               ## Escena donde está la protagonista
var entrada := ""                 ## Por dónde entra a la escena ("" = posición guardada)
var en_partida := false           ## true mientras una escena de juego está activa (para autoguardar)
var ajustes: Dictionary = {}
var _guardar_en := -1.0           ## Cuenta atrás para el autoguardado diferido
var _reloj_guardado := 0.0
var _js_visibilidad: JavaScriptObject

signal ajustes_cambiados
signal objetivo_cambiado

var _tema: Theme


## El tema (botones, fuente) también hay que ponérselo a cada interfaz que cuelga de una CanvasLayer,
## porque una CanvasLayer corta la herencia del tema de la ventana.
func tema() -> Theme:
	return _tema


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_crear_acciones()
	_aplicar_tema()
	cargar_ajustes()
	nueva_partida()
	inventario_cambiado.connect(func() -> void: pedir_guardado())
	if OS.has_feature("web"):
		# Al cambiar de pestaña o cerrar la página del navegador se guarda al instante
		_js_visibilidad = JavaScriptBridge.create_callback(func(_a: Array) -> void: guardar_ahora())
		var doc: JavaScriptObject = JavaScriptBridge.get_interface("document")
		var win: JavaScriptObject = JavaScriptBridge.get_interface("window")
		if doc != null:
			doc.addEventListener("visibilitychange", _js_visibilidad)
		if win != null:
			win.addEventListener("pagehide", _js_visibilidad)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		guardar_ahora()


## Autoguardado: diferido 2 s tras cada cambio y además cada 30 s de juego.
func _process(delta: float) -> void:
	if not en_partida or not bool(ajustes.get("autoguardado", true)):
		return
	_reloj_guardado += delta
	if _reloj_guardado >= 30.0:
		_reloj_guardado = 0.0
		guardar()
	if _guardar_en >= 0.0:
		_guardar_en -= delta
		if _guardar_en < 0.0:
			guardar()


func pedir_guardado() -> void:
	if en_partida:
		_guardar_en = 2.0


func guardar_ahora() -> void:
	if en_partida:
		guardar()


# ---------------------------------------------------------------- Ajustes

const AJUSTES_BASE := {
	"tam_controles": 1.0,      ## 0.7 .. 1.4
	"lado_joystick": "izquierda",
	"tam_texto": 1.0,          ## 0.8 .. 1.4
	"dificultad": "normal",    ## relajado, normal, naufrago
	"efectos_agua": true,
	"mostrar_objetivos": true,
	"autoguardado": true,
	"pantalla_completa": false,
}


func cargar_ajustes() -> void:
	ajustes = AJUSTES_BASE.duplicate()
	if FileAccess.file_exists(RUTA_AJUSTES):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_AJUSTES))
		if d is Dictionary:
			for k: String in (d as Dictionary):
				if ajustes.has(k):
					ajustes[k] = (d as Dictionary)[k]


func cambiar_ajuste(clave: String, valor: Variant) -> void:
	ajustes[clave] = valor
	var f := FileAccess.open(RUTA_AJUSTES, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(ajustes))
		f.close()
	if clave == "pantalla_completa" and not OS.has_feature("mobile"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(valor) else DisplayServer.WINDOW_MODE_WINDOWED)
	ajustes_cambiados.emit()


func ajuste(clave: String) -> Variant:
	return ajustes.get(clave, AJUSTES_BASE.get(clave))


## Multiplicador del hambre, la sed y el cansancio según la dificultad.
func factor_dificultad() -> float:
	match str(ajuste("dificultad")):
		"relajado":
			return 0.6
		"naufrago":
			return 1.35
	return 1.0


# ---------------------------------------------------------------- Objetivos

func objetivo_hecho(id: String) -> bool:
	return bool(flags.get("obj_" + id, false))


## Marca un objetivo como cumplido (una sola vez). Devuelve true si es nuevo.
func completar(id: String) -> bool:
	if objetivo_hecho(id):
		return false
	flags["obj_" + id] = true
	for o: Array in OBJETIVOS:
		if o[0] == id:
			avisar("✔ " + str(o[1]))
	objetivo_cambiado.emit()
	pedir_guardado()
	return true


## Texto del objetivo pendiente más temprano ("" si la Parte 1 está completa).
func objetivo_actual() -> String:
	for o: Array in OBJETIVOS:
		if not objetivo_hecho(str(o[0])):
			var t := str(o[1])
			if o[0] == "restos":
				t += " (%d/%d)" % [int(flags.get("restos", 0)), RESTOS_TOTAL]
			return t
	return ""


func objetivos_cumplidos() -> int:
	var n := 0
	for o: Array in OBJETIVOS:
		if objetivo_hecho(str(o[0])):
			n += 1
	return n


func contar_resto() -> void:
	flags["restos"] = int(flags.get("restos", 0)) + 1
	objetivo_cambiado.emit()
	if int(flags["restos"]) >= RESTOS_TOTAL:
		completar("restos")


func tiene_cortante() -> bool:
	for s: Dictionary in inventario:
		if not s.is_empty() and bool(Datos.objeto(str(s["id"])).get("cortante", false)):
			return true
	return false


# ---------------------------------------------------------------- Controles

func _crear_acciones() -> void:
	var teclas := {
		"mover_arriba": [KEY_W, KEY_UP],
		"mover_abajo": [KEY_S, KEY_DOWN],
		"mover_izquierda": [KEY_A, KEY_LEFT],
		"mover_derecha": [KEY_D, KEY_RIGHT],
		"interactuar": [KEY_E, KEY_SPACE],
		"correr": [KEY_SHIFT],
		"inventario": [KEY_I, KEY_TAB],
		"fabricar": [KEY_C],
		"diario": [KEY_J],
		"pausa": [KEY_ESCAPE, KEY_P],
	}
	for accion: String in teclas:
		if not InputMap.has_action(accion):
			InputMap.add_action(accion)
		for tecla: int in teclas[accion]:
			var ev := InputEventKey.new()
			ev.physical_keycode = tecla as Key
			InputMap.action_add_event(accion, ev)


func _aplicar_tema() -> void:
	# Tipografía del sistema estilo Arial/Helvetica (en web usa la fuente por defecto).
	var fuente := SystemFont.new()
	fuente.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "Arimo", "sans-serif"])
	_tema = Theme.new()
	_tema.default_font = fuente
	_tema.default_font_size = 26
	for estado: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = {"normal": Color(0.12, 0.19, 0.25, 0.95), "hover": Color(0.17, 0.27, 0.35, 0.97), "pressed": Color(0.22, 0.36, 0.45), "disabled": Color(0.10, 0.13, 0.16, 0.85), "focus": Color(0, 0, 0, 0)}[estado]
		s.border_color = Color(0.85, 0.72, 0.48) if estado == "focus" else Color(0.42, 0.53, 0.60)
		s.set_border_width_all(2)
		s.set_corner_radius_all(8)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.draw_center = estado != "focus"
		_tema.set_stylebox(estado, "Button", s)
	_tema.set_color("font_color", "Button", Color(0.95, 0.96, 0.97))
	_tema.set_font_size("font_size", "Button", 26)
	_tema.set_font_size("font_size", "Label", 26)
	_tema.set_color("font_disabled_color", "Button", Color(0.55, 0.6, 0.65))
	get_tree().root.theme = _tema


# ---------------------------------------------------------------- Partida

func nueva_partida() -> void:
	indicadores = {"salud": 80.0, "hambre": 60.0, "sed": 45.0, "energia": 70.0, "temperatura": 60.0, "animo": 50.0}
	inventario.clear()
	for i in SLOTS:
		inventario.append({})
	tiempo = 0.0
	eventos = {}
	construcciones = []
	recolectados = {}
	flags = {}
	pos_jugador = POS_INICIO
	mostrar_intro = true
	zona = "playa"
	entrada = "inicio"
	diario = ["Día 1. El Santa Rosalía ya no existe. Desperté en la arena, junto a su casco partido, en una isla que no figura en ningún mapa. Brea está viva. Tengo sed. Primero, agua; después, ver qué se puede salvar del barco."]
	inventario_cambiado.emit()


func hay_partida_guardada() -> bool:
	return FileAccess.file_exists(RUTA_GUARDADO)


func guardar() -> bool:
	var datos := {
		"version": 2,
		"zona": zona,
		"indicadores": indicadores,
		"inventario": inventario,
		"tiempo": tiempo,
		"eventos": eventos,
		"diario": diario,
		"construcciones": construcciones,
		"recolectados": recolectados,
		"flags": flags,
		"pos": [pos_jugador.x, pos_jugador.y],
	}
	var f := FileAccess.open(RUTA_GUARDADO, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(datos))
	f.close()
	return true


func cargar() -> bool:
	if not hay_partida_guardada():
		return false
	var dato: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_GUARDADO))
	if not dato is Dictionary:
		return false
	var d: Dictionary = dato
	nueva_partida()
	var ind: Dictionary = d.get("indicadores", {})
	for k: String in INDICADORES:
		indicadores[k] = float(ind.get(k, indicadores[k]))
	var inv: Array = d.get("inventario", [])
	for i in mini(inv.size(), SLOTS):
		var s: Dictionary = inv[i]
		if s.has("id"):
			inventario[i] = {"id": str(s["id"]), "cant": int(s["cant"])}
	tiempo = float(d.get("tiempo", 0.0))
	eventos = d.get("eventos", {})
	diario.clear()
	for e: Variant in d.get("diario", []):
		diario.append(str(e))
	construcciones.clear()
	for c: Variant in d.get("construcciones", []):
		construcciones.append(c as Dictionary)
	recolectados = d.get("recolectados", {})
	flags = d.get("flags", {})
	var p: Array = d.get("pos", [POS_INICIO.x, POS_INICIO.y])
	pos_jugador = Vector2(float(p[0]), float(p[1]))
	zona = str(d.get("zona", "acantilados" if int(d.get("version", 1)) < 2 else "playa"))
	if not ESCENAS.has(zona):
		zona = "playa"
	entrada = ""
	mostrar_intro = false
	inventario_cambiado.emit()
	return true


# ---------------------------------------------------------------- Reloj y marea

func duracion_ciclo() -> float:
	return Datos.valor("duracion_dia", 480.0) + Datos.valor("duracion_noche", 240.0)


func dia_actual() -> int:
	return int(tiempo / duracion_ciclo()) + 1


## Hora del día de 0 a 24 (el día 1 empieza a las 6:00).
func hora() -> float:
	var dur_dia := Datos.valor("duracion_dia", 480.0)
	var dur_noche := Datos.valor("duracion_noche", 240.0)
	var t := fmod(tiempo, dur_dia + dur_noche)
	var h: float
	if t < dur_dia:
		h = 6.0 + 12.0 * t / dur_dia
	else:
		h = 18.0 + 12.0 * (t - dur_dia) / dur_noche
	return fmod(h, 24.0)


func texto_hora() -> String:
	var h := hora()
	return "%02d:%02d" % [int(h), int(fmod(h, 1.0) * 60.0)]


func es_noche() -> bool:
	var h := hora()
	return h >= 18.0 or h < 6.0


## Brillo del mundo: 1 a pleno día, ~0.3 de noche, con amanecer y atardecer suaves.
func luz() -> float:
	var h := hora()
	# Amanecer de 5:00 a 6:30 y atardecer de 17:30 a 19:00
	var b := clampf(minf(h - 5.0, 19.0 - h) / 1.5, 0.0, 1.0)
	return lerpf(0.3, 1.0, b)


## Nivel de la marea: 1 = marea alta, 0 = marea baja. Empieza en marea alta.
func marea() -> float:
	var periodo := Datos.valor("periodo_marea", 360.0)
	return 0.5 + 0.5 * cos(TAU * tiempo / periodo)


func marea_subiendo() -> bool:
	var periodo := Datos.valor("periodo_marea", 360.0)
	return sin(TAU * tiempo / periodo) < 0.0


func segundos_hasta_bajamar() -> float:
	var periodo := Datos.valor("periodo_marea", 360.0)
	var fase := fmod(tiempo, periodo)
	var mitad := periodo / 2.0
	if fase < mitad:
		return mitad - fase
	return periodo + mitad - fase


## Coordenada Y de la orilla: con marea baja el agua se retira hacia el sur.
func linea_costa() -> float:
	return lerpf(1880.0, 1380.0, marea())


# ---------------------------------------------------------------- Indicadores

func ind(nombre: String) -> float:
	return float(indicadores.get(nombre, 0.0))


func cambiar(nombre: String, cantidad: float) -> void:
	indicadores[nombre] = clampf(ind(nombre) + cantidad, 0.0, 100.0)


## Avanza los indicadores. ctx: cerca_fuego, en_refugio, corriendo, en_agua (bool).
## Devuelve true si la protagonista se desmaya.
func actualizar_indicadores(delta: float, ctx: Dictionary) -> bool:
	var cerca_fuego: bool = ctx.get("cerca_fuego", false)
	var en_refugio: bool = ctx.get("en_refugio", false)
	var corriendo: bool = ctx.get("corriendo", false)
	var en_agua: bool = ctx.get("en_agua", false)

	var dif := factor_dificultad()
	cambiar("hambre", -Datos.valor("consumo_hambre", 0.09) * delta * dif)
	var sed := Datos.valor("consumo_sed", 0.15)
	if not es_noche() and hora() > 11.0 and hora() < 15.0 and not en_refugio:
		sed *= 1.4  # El sol del mediodía da más sed
	cambiar("sed", -sed * delta * dif)
	var energia := Datos.valor("consumo_energia_corriendo", 0.25) if corriendo else Datos.valor("consumo_energia", 0.06)
	if cerca_fuego and not corriendo:
		energia = -0.05  # Sentarse junto al fuego descansa
	cambiar("energia", -energia * delta * (dif if energia > 0.0 else 1.0))

	var animo := Datos.valor("consumo_animo", 0.025)
	if es_noche() and not cerca_fuego:
		animo += Datos.valor("consumo_animo_noche_sin_fuego", 0.04)
	if cerca_fuego:
		animo -= 0.05
	cambiar("animo", -animo * delta)

	# La temperatura se acerca poco a poco a la del entorno.
	var objetivo := 30.0 if es_noche() else 65.0
	if en_refugio:
		objetivo = maxf(objetivo, 55.0)
	if cerca_fuego:
		objetivo = 78.0
	if en_agua:
		objetivo -= 15.0
	indicadores["temperatura"] = move_toward(ind("temperatura"), objetivo, 0.8 * delta)

	var dano := 0.0
	var por_vacio := Datos.valor("dano_por_indicador_vacio", 0.45)
	for n: String in ["hambre", "sed", "energia"]:
		if ind(n) <= 0.0:
			dano += por_vacio
	if ind("temperatura") < 20.0:
		dano += 0.3
	if dano > 0.0:
		cambiar("salud", -dano * delta)
	elif ind("hambre") > 40.0 and ind("sed") > 40.0:
		cambiar("salud", Datos.valor("recuperacion_salud", 0.15) * delta)
	return ind("salud") <= 0.0


# ---------------------------------------------------------------- Inventario

func contar(id: String, inv: Array[Dictionary] = inventario) -> int:
	var total := 0
	for s: Dictionary in inv:
		if s.get("id", "") == id:
			total += int(s["cant"])
	return total


## Agrega objetos a un inventario. Devuelve cuántos NO cupieron.
func _agregar_en(inv: Array[Dictionary], id: String, cant: int) -> int:
	var resto := cant
	for s: Dictionary in inv:
		if resto <= 0:
			break
		if s.get("id", "") == id and int(s["cant"]) < MAX_PILA:
			var cabe := mini(MAX_PILA - int(s["cant"]), resto)
			s["cant"] = int(s["cant"]) + cabe
			resto -= cabe
	for i in inv.size():
		if resto <= 0:
			break
		if inv[i].is_empty():
			var cabe := mini(MAX_PILA, resto)
			inv[i] = {"id": id, "cant": cabe}
			resto -= cabe
	return resto


func _quitar_en(inv: Array[Dictionary], id: String, cant: int) -> bool:
	if contar(id, inv) < cant:
		return false
	var resto := cant
	for i in range(inv.size() - 1, -1, -1):
		if resto <= 0:
			break
		var s: Dictionary = inv[i]
		if s.get("id", "") == id:
			var saca := mini(int(s["cant"]), resto)
			s["cant"] = int(s["cant"]) - saca
			resto -= saca
			if int(s["cant"]) <= 0:
				inv[i] = {}
	return true


func _copia_inventario() -> Array[Dictionary]:
	var copia: Array[Dictionary] = []
	for s: Dictionary in inventario:
		copia.append(s.duplicate())
	return copia


## Agrega al inventario real. Devuelve cuántos no cupieron.
func agregar(id: String, cant: int) -> int:
	var resto := _agregar_en(inventario, id, cant)
	inventario_cambiado.emit()
	return resto


func quitar(id: String, cant: int) -> bool:
	var ok := _quitar_en(inventario, id, cant)
	if ok:
		inventario_cambiado.emit()
	return ok


func puede_fabricar(receta: Dictionary) -> bool:
	var entradas: Dictionary = receta.get("entradas", {})
	for id: String in entradas:
		if contar(id) < int(entradas[id]):
			return false
	return true


## Fabrica de forma atómica: o se hace todo, o no cambia nada.
## Devuelve "ok", "construir" (la escena coloca la construcción) o el motivo del fallo.
func fabricar(receta: Dictionary) -> String:
	if not puede_fabricar(receta):
		return "Faltan materiales."
	var copia := _copia_inventario()
	var entradas: Dictionary = receta.get("entradas", {})
	for id: String in entradas:
		_quitar_en(copia, id, int(entradas[id]))
	var resultado := "construir"
	if receta.has("salida"):
		if _agregar_en(copia, str(receta["salida"]), int(receta.get("cantidad", 1))) > 0:
			return "No hay espacio en la mochila."
		resultado = "ok"
	inventario = copia
	registrar("fabricado")
	inventario_cambiado.emit()
	return resultado


## Comer o beber lo que hay en una casilla. Devuelve un mensaje para mostrar.
func usar(slot: int) -> String:
	if slot < 0 or slot >= SLOTS or inventario[slot].is_empty():
		return ""
	var id: String = inventario[slot]["id"]
	var o := Datos.objeto(id)
	if not o.has("comer"):
		if o.has("cocinar"):
			return "Esto se usa junto a una fogata."
		return "No se puede comer ni beber."
	var req: String = o.get("requiere", "")
	if req == "cortante" and not tiene_cortante():
		return "Necesitas algo con filo para abrirlo: una navaja, un cuchillo o un hacha."
	elif req != "" and req != "cortante" and contar(req) == 0:
		return "Necesitas %s." % Datos.nombre(req)
	var copia := _copia_inventario()
	_quitar_en(copia, id, 1)
	var deja: String = o.get("deja", "")
	if deja != "" and _agregar_en(copia, deja, 1) > 0:
		return "Haz espacio en la mochila primero."
	inventario = copia
	var efectos: Dictionary = o["comer"]
	for k: String in efectos:
		cambiar(k, float(efectos[k]))
	registrar("comido")
	inventario_cambiado.emit()
	if float(efectos.get("sed", 0)) > 0.0:
		completar("agua")
	if id == "coco":
		completar("coco")
	return "%s: ¡mucho mejor!" % Datos.nombre(id)


## Cocina el primer objeto cocinable de la mochila. Devuelve un mensaje o "".
func cocinar_algo() -> String:
	for s: Dictionary in inventario:
		if s.is_empty():
			continue
		var id: String = s["id"]
		var o := Datos.objeto(id)
		if o.has("cocinar"):
			var copia := _copia_inventario()
			_quitar_en(copia, id, 1)
			var sale: String = o["cocinar"]
			if _agregar_en(copia, sale, 1) > 0:
				return "No hay espacio en la mochila."
			inventario = copia
			registrar("cocinado")
			inventario_cambiado.emit()
			return "Preparaste: %s." % Datos.nombre(sale)
	return ""


## Al desmayarse se pierde la mitad de cada pila.
func perder_mitad_inventario() -> void:
	for i in SLOTS:
		var s: Dictionary = inventario[i]
		if s.is_empty():
			continue
		var queda := int(s["cant"]) / 2
		if queda <= 0:
			inventario[i] = {}
		else:
			s["cant"] = queda
	inventario_cambiado.emit()


# ---------------------------------------------------------------- Diario

func registrar(evento: String, cant: int = 1) -> void:
	eventos[evento] = int(eventos.get(evento, 0)) + cant


func escribir_entrada() -> String:
	var d := dia_actual()
	var partes: Array[String] = []
	if int(eventos.get("recolectado", 0)) > 0:
		partes.append("Recogí lo que la isla me dio: %d cosas entre ramas, piedras y cocos." % int(eventos["recolectado"]))
	if int(eventos.get("cangrejo", 0)) > 0:
		partes.append("Atrapé %d cangrejo(s); Brea los mira con hambre." % int(eventos["cangrejo"]))
	if int(eventos.get("fabricado", 0)) > 0:
		partes.append("Mis manos no olvidan: fabriqué %d cosa(s)." % int(eventos["fabricado"]))
	if int(eventos.get("cocinado", 0)) > 0:
		partes.append("Comí caliente junto al fuego.")
	if int(eventos.get("casco", 0)) > 0:
		partes.append("Con la marea baja llegué al casco del Santa Rosalía. Aún guarda cosas útiles.")
	if int(eventos.get("desmayo", 0)) > 0:
		partes.append("Perdí el sentido en la arena. No puedo descuidarme así.")
	if partes.is_empty():
		partes.append("Un día largo y quieto. El mar no deja de hablar.")
	var cierre: String
	if ind("animo") > 60.0:
		cierre = "Esta noche me siento con fuerzas."
	elif ind("animo") > 30.0:
		cierre = "Mañana seguiré trazando esta costa."
	else:
		cierre = "Extraño Lima. Brea duerme pegada a mí."
	var texto := "Día %d. %s %s" % [d, " ".join(partes), cierre]
	diario.append(texto)
	eventos = {}
	return texto


## Para mostrar un mensaje en pantalla desde cualquier parte.
func avisar(texto: String) -> void:
	mensaje.emit(texto)
