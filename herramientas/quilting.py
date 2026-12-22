"""Extiende la pintura hacia arriba con "image quilting" guiado: pega bloques reales de la propia imagen
(follaje, roca, tierra) con corte de mínimo error, siguiendo un mapa guía (dónde va selva, roca o sendero).
Así el terreno nuevo tiene exactamente el mismo estilo de pintura que la playa."""
import numpy as np, cv2, sys

B = 72          # tamaño del bloque (px de la imagen original)
O = 20          # solape
src = cv2.imread("ref.jpg")
H0, W0 = src.shape[:2]
hsv = cv2.cvtColor(src, cv2.COLOR_BGR2HSV).astype(int)
h, s, v = hsv[:, :, 0], hsv[:, :, 1], hsv[:, :, 2]
# Etiquetas de la fuente: 0 follaje, 1 tierra/arena, 2 roca
lab = np.zeros((H0, W0), np.uint8)
lab[(h >= 8) & (h <= 30) & (v > 130) & (s > 30) & (s < 150)] = 1
lab[(s < 45) & (v < 140)] = 2
lab = cv2.medianBlur(lab, 9)
# Zonas válidas como fuente: la franja de selva y roca de arriba (sin barco ni mar)
fuente_ok = np.zeros((H0, W0), bool)
fuente_ok[0:470, 0:1080] = True       # selva y claro de la izquierda
fuente_ok[0:230, 1080:1700] = True    # selva del centro
fuente_ok[0:470, 1960:2576] = True    # acantilado y sendero de piedra
fuente_ok[180:470, 0:420] &= True

ALTO = int(sys.argv[1]) if len(sys.argv) > 1 else 760
SEMILLA = 280                          # franja de la imagen original que se conserva abajo para empalmar
Hc = ALTO + SEMILLA
canvas = np.zeros((Hc, W0, 3), np.uint8)
conocido = np.zeros((Hc, W0), bool)
canvas[ALTO:] = src[:SEMILLA]
conocido[ALTO:] = True
# Pasillo por la selva de la playa original, para que el sendero baje hasta la arena
pasillo = np.zeros((Hc, W0), bool)
pyy, pxx = np.mgrid[0:Hc, 0:W0]
centro_p = 1290 + 0.12 * (pyy - ALTO)
pasillo[(pyy >= ALTO) & (pyy < ALTO + 250) & (np.abs(pxx - centro_p) < 85)] = True
conocido[pasillo] = False
# Mapa guía: sendero de tierra que sube serpenteando desde el claro del centro; roca a la derecha
guia = np.zeros((Hc, W0), np.uint8)
yy, xx = np.mgrid[0:Hc, 0:W0]
centro_sendero = 1420 + 180 * np.sin(yy / 170.0) - 120 * (1 - yy / Hc)
guia[np.abs(xx - centro_sendero) < 70 + 25 * np.sin(yy / 50.0)] = 1
claro = ((xx - 700) / 260.0) ** 2 + ((yy - 380) / 150.0) ** 2 < 1
guia[claro] = 1
# Ramal que une el claro con el sendero principal
def _dist_seg(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = np.clip(((px - ax) * vx + (py - ay) * vy) / (vx * vx + vy * vy), 0, 1)
    return np.hypot(px - (ax + t * vx), py - (ay + t * vy))
guia[_dist_seg(xx, yy, 900, 420, 1290, 640) < 42] = 1
guia[xx > 2000 - 80 * np.sin(yy / 120.0)] = 2
guia[(xx > 2250) & (np.abs(xx - (2400 - 0.25 * (Hc - yy))) < 55)] = 1   # el sendero de piedra sigue subiendo
guia[ALTO:] = lab[:SEMILLA]
guia[pasillo] = 1

# Candidatos: posiciones de bloques en la fuente
cand = []
for y in range(0, H0 - B, 6):
    for x in range(0, W0 - B, 6):
        if fuente_ok[y:y + B, x:x + B].all():
            cand.append((y, x))
cand = np.array(cand)
print("candidatos", len(cand))
src_f = src.astype(np.float32)
lab_onehot = np.stack([(lab == k).astype(np.float32) for k in range(3)], 2)


def corte_vertical(err):
    """Camino de mínimo error de arriba a abajo en una matriz (alto x ancho)."""
    hgt, wid = err.shape
    E = err.copy()
    for i in range(1, hgt):
        izq = np.r_[np.inf, E[i - 1, :-1]]
        der = np.r_[E[i - 1, 1:], np.inf]
        E[i] += np.minimum(np.minimum(izq, E[i - 1]), der)
    camino = np.zeros(hgt, int)
    camino[-1] = int(np.argmin(E[-1]))
    for i in range(hgt - 2, -1, -1):
        j = camino[i + 1]
        lo, hi = max(0, j - 1), min(wid, j + 2)
        camino[i] = lo + int(np.argmin(E[i, lo:hi]))
    return camino


rng = np.random.default_rng(3)
filas = list(range(Hc - B, -B + O, -(B - O)))
for fy in filas:
    y0 = max(0, fy)
    for fx in range(0, W0, B - O):
        x0 = min(fx, W0 - B)
        if conocido[y0:y0 + min(B, Hc - y0), x0:x0 + B].all():
            continue
        bh = min(B, Hc - y0)
        reg = canvas[y0:y0 + bh, x0:x0 + B].astype(np.float32)
        kn = conocido[y0:y0 + bh, x0:x0 + B]
        g = guia[y0:y0 + bh, x0:x0 + B]
        # error de solape + error de guía, para una muestra aleatoria de candidatos
        idx = rng.choice(len(cand), size=min(2500, len(cand)), replace=False)
        mejor, mejor_e = None, 1e18
        gh = np.stack([(g == k).astype(np.float32) for k in range(3)], 2)
        for (cy, cx) in cand[idx]:
            pat = src_f[cy:cy + bh, cx:cx + B]
            e = 0.0
            if kn.any():
                d = ((pat - reg) ** 2).sum(2)
                e += d[kn].mean() if kn.any() else 0
            lg = lab_onehot[cy:cy + bh, cx:cx + B]
            e += 4000.0 * np.abs(lg - gh).sum(2).mean()
            if e < mejor_e:
                mejor_e, mejor = e, (cy, cx)
        cy, cx = mejor
        pat = src[cy:cy + bh, cx:cx + B]
        # máscara con corte de mínimo error en los solapes conocidos
        usar = np.ones((bh, B), bool)
        err = ((pat.astype(np.float32) - reg) ** 2).sum(2)
        if kn[:, :O].all():           # solape a la izquierda
            c = corte_vertical(err[:, :O])
            for i in range(bh):
                usar[i, :c[i]] = False
        if kn[:, -O:].all():   # solape a la derecha (pasillo)
            c = corte_vertical(err[:, -O:])
            for i in range(bh):
                usar[i, B - O + c[i]:] = False
        if kn[-O:, :].all() and bh == B:   # solape abajo
            c = corte_vertical(err[-O:, :].T)
            for j in range(B):
                usar[B - O + c[j]:, j] = False
        usar |= ~kn
        tgt = canvas[y0:y0 + bh, x0:x0 + B]
        tgt[usar] = pat[usar]
        conocido[y0:y0 + bh, x0:x0 + B] = True
    print("fila", fy, flush=True)
cv2.imwrite("extension_arriba.png", canvas)
cv2.imwrite("z_ext.jpg", cv2.resize(canvas, (W0 // 2, Hc // 2)))
np.save("guia_arriba.npy", guia)
