# Marea Lejana

Juego 2D de supervivencia en una isla que cambia con la marea. Hecho en Godot 4.8.
Este repositorio contiene el **prototipo de la Playa del naufragio**.

## Cómo jugar

- **En el navegador (PC o celular):** abre la página de GitHub Pages del repositorio
  (`https://tonyjhonfernandez-cell.github.io/marea-lejana/`).
- **Windows:** entra a *Releases*, descarga `MareaLejana-Windows.zip`, descomprímelo y abre `MareaLejana.exe`.
- **Android:** entra a *Releases* desde el celular, descarga `MareaLejana-Android.apk` e instálalo
  (el celular pedirá permitir apps de "orígenes desconocidos").

### Controles

| Acción | PC | Celular |
| --- | --- | --- |
| Moverse | WASD o flechas | Tocar y arrastrar en cualquier parte de la mitad izquierda (joystick invisible) |
| Correr | Shift | Arrastrar el dedo hasta el borde del círculo |
| Recoger / usar | E o Espacio, o clic en el cartel | Tocar una vez el cartel con el nombre, o el botón **E** |
| Mochila | I o Tab | Botón **Mochila** |
| Fabricar | C | Botón **Fabricar** |
| Diario | J | Botón **Diario** |
| Pausa | Esc o P | Botón **Pausa** |

### Primeros pasos en la isla

1. Sacude palmeras (cocos y hojas), recoge ramas, piedras y fibra de los arbustos.
2. Fabrica un **cuchillo de piedra** para poder abrir los cocos y beber.
3. Construye una **fogata** para cocinar cangrejos, hervir agua y no pasar frío de noche.
4. Con la **marea baja** (reloj de arena arriba a la derecha) camina hasta el casco del barco y abre el cofre.
5. Construye un **refugio** para dormir: la partida se guarda y se escribe una página del diario.

## Activar GitHub Pages (una sola vez)

1. En GitHub, abre el repositorio → **Settings** → **Pages**.
2. En **Source** elige **GitHub Actions**.
3. Ve a la pestaña **Actions**, abre "Exportar juego" y pulsa **Run workflow** (o sube cualquier cambio).
4. Cuando termine (unos 5 minutos), el link aparece en Settings → Pages.

## Pruebas en el navegador

Abre la página con `?prueba` al final (por ejemplo `.../marea-lejana/?prueba`) y el juego publica su estado en
`window.__marea` (posición de Inés, cartel, mochila) para las pruebas automáticas que simulan un celular.

## Cómo está hecho

- Todo el código está en `scripts/` (GDScript comentado en español).
- Los valores del juego se cambian sin programar en `datos/` (objetos, recetas, tiempos y consumos).
- El arte es provisional, dibujado por código. Para poner el arte final, ver la lista en `DISEÑO.md`.
- Pruebas automáticas: `godot --headless --path . --script res://tests/test_runner.gd`.
- Cada cambio en `main` exporta Web, Windows y Android con GitHub Actions (`.github/workflows/exportar.yml`).
