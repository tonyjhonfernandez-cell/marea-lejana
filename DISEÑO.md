# Marea Lejana — documento de diseño (resumen para cualquier IA o persona que continúe)

## Concepto
- Juego 2D de supervivencia y exploración, vista cenital 3/4, mapa continuo. Godot 4.8, GDScript.
- Plataformas: Web, Windows y Android ahora; iOS al final (necesita Mac y cuenta Apple Developer).
- Historia: 1791. La cartógrafa Inés Valdera naufraga con el bergantín Santa Rosalía (salió del Callao)
  y despierta en Isla Tacana, que no figura en ningún mapa, con Brea, la gata negra del barco.
- Idea única: la marea sube y baja dos veces por día; en marea baja se llega a zonas que luego quedan bajo el agua.
- Todo es original: no usar nombres, arte, textos ni música de otros juegos.

## Reglas técnicas
- Resolución base 1920x1080, stretch `canvas_items` + `expand`; renderizador Compatibility.
- Fuente de la interfaz: sans-serif del sistema estilo Arial/Helvetica (no Inter ni Plus Jakarta Sans).
- Datos editables en `/datos/*.json`. Guardado en `user://partida.json` (autoguardado cada minuto y al dormir).
- Web sin hilos (thread support apagado) para funcionar en GitHub Pages.
- Antes de cada commit: importar, ejecutar las pruebas y una corrida corta sin errores.

## Zona jugable con arte final: Acantilados de Tacana
- Fondo pintado (`arte/zonas/acantilados/fondo.png`, 1344x664) sacado de la imagen de referencia de Tony,
  sin la interfaz ni los personajes. La franja superior se recortó.
- `mascara_agua.png`: rojo = mar abierto, verde = pozas, azul = profundidad de la zona que cubre la marea.
  El shader `shaders/agua.gdshader` ondula el agua y pinta la marea que sube desde el mar.
- Parches `parche_*.png` tapan la madera y la cuerda cuando se recogen.
- Sprites pixel art en `arte/personajes/` (Inés en partes para caminar, Brea, cangrejo, gaviota) y la interfaz en `arte/ui/`.
- Código: `scripts/pixel/` (zona, jugadora, Brea, cangrejos, gaviotas, puntos de interés).
- El menú "Nueva partida" empieza aquí. La playa antigua (`escenas/juego.tscn`) sigue con arte provisional.

## Sistemas del prototipo (hecho)
| Sistema | Archivo | Estado |
| --- | --- | --- |
| Estado global, reloj, marea, indicadores, inventario, diario, guardado | `scripts/juego_estado.gd` | Hecho |
| Carga de datos JSON | `scripts/datos.gd` | Hecho |
| Escena de juego, noche, luces, marea que arrastra, dormir, desmayo | `scripts/mundo.gd` | Hecho |
| Jugadora (8 direcciones, correr, agua lenta) | `scripts/jugador.gd` | Hecho |
| Brea (sigue y avisa de la marea) | `scripts/brea.gd` | Hecho |
| Objetos del mapa y botín (palmeras, ramas, piedras, fibra, restos, cofre) | `scripts/objeto_mapa.gd` | Hecho |
| Cangrejos que huyen | `scripts/cangrejo.gd` | Hecho |
| Fogata (combustible, luz, cocinar) y refugio (dormir) | `scripts/construccion.gd` | Hecho |
| Interfaz: barras, reloj de arena, mochila, fabricar, diario, pausa | `scripts/hud.gd` | Hecho |
| Controles táctiles multitáctiles | `scripts/tactil.gd` | Hecho |
| Arte provisional por código | `scripts/dibujo.gd` | Hecho |
| Menú | `scripts/menu.gd` | Hecho |
| Pruebas automáticas (35, incluida la zona de acantilados) | `tests/test_runner.gd` | Hecho |

Valores clave: día de 12 min reales (8 de día, 4 de noche); la marea completa un ciclo cada 6 min y empieza alta;
la sed baja de 45 a 0 en unos 5 min sin beber.

## Decisiones tomadas
- El juego empieza a las 6:00 con marea alta; la primera marea baja llega a los 3 minutos (el casco se vuelve accesible).
- Al desmayarse se pierde la mitad de cada pila y se reaparece en el refugio (o en la playa inicial).
- El norte (selva) está cerrado en el prototipo con un aviso: requerirá machete en la fase 3.
- Modo demostración para grabar videos: `godot --path . res://escenas/juego.tscn -- --demo` (también `--sin-intro`).

## Arte final que hay que generar (reemplaza al provisional con el mismo nombre)
Todo en PNG con fondo transparente, dibujado en vista cenital 3/4, con la base del objeto en el borde inferior.

| Archivo | Tamaño (px) | Qué es |
| --- | --- | --- |
| `arte/personajes/ines.png` | 64 x 100 | Inés de pie, chaqueta azul, trenza, cuaderno de cuero |
| `arte/personajes/brea.png` | 48 x 40 | Gata negra, ojos ámbar, oreja mordida |
| `arte/personajes/cangrejo.png` | 40 x 28 | Cangrejo rojo-naranja |
| `arte/objetos/palmera.png` | 180 x 260 | Palmera con cocos |
| `arte/objetos/roca.png` | 80 x 50 | Roca gris de playa |
| `arte/objetos/arbusto_palma.png` | 70 x 40 | Arbusto de palma pequeño (da fibra) |
| `arte/objetos/ramas_suelo.png` | 60 x 26 | Ramas secas en la arena |
| `arte/objetos/piedras_suelo.png` | 48 x 26 | Piedras pequeñas |
| `arte/objetos/restos_barco.png` | 80 x 36 | Tablas del naufragio |
| `arte/objetos/casco_hundido.png` | 320 x 220 | Casco del barco medio hundido, con mástil roto |
| `arte/objetos/cofre_barco.png` | 56 x 48 | Cofre de madera con herrajes |
| `arte/objetos/fogata.png` | 72 x 60 | Fogata con piedras alrededor |
| `arte/objetos/refugio_hojas.png` | 180 x 110 | Refugio de palos y hojas de palma |
| `arte/suelo/arena.png` | 512 x 512 | Textura de arena que se repite (sin bordes) |
| `arte/objetos/obj_<id>.png` | 64 x 64 | Ícono de cada objeto de la mochila (ids en `datos/objetos.json`) |

## Pendiente (siguiente fase: Sistemas base)
- Animación por partes de Inés con huesos 2D cuando llegue el arte.
- Clima (lluvia que llena recipientes y apaga fogatas, tormentas).
- Machete y apertura de la selva; zonas nuevas.
- Sonido ambiente (olas, viento, fuego) con licencia CC0.
- Más recetas (lanza, caña de pescar, trampas) y pesca.
- Ajustes finos de dificultad (modos Relajado y Náufrago).
