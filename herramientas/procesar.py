"""Convierte la imagen pintada de la playa en un trozo jugable del mundo:
fondo (agrandado a la escala de Inés), máscara de agua, capas lógicas (arena, marea), cubierta y rampa del barco,
sprites que tapan a Inés (barco, palmera) y parches para los objetos que se recogen."""
import json, os
import numpy as np
import cv2
from PIL import Image

K = 1.35                     # la imagen se agranda para que Inés (92 px) tenga la escala de los acantilados
OUT = "salida"
os.makedirs(OUT, exist_ok=True)
src = cv2.imread("ref.jpg")
H0, W0 = src.shape[:2]
W, H = int(round(W0 * K)), int(round(H0 * K))
big = cv2.resize(src, (W, H), interpolation=cv2.INTER_CUBIC)


def P(pts):
    return (np.array(pts, np.float32) * K).astype(np.int32)


def poly_mask(pts, shape=(H, W)):
    m = np.zeros(shape, np.uint8)
    cv2.fillPoly(m, [P(pts)], 1)
    return m.astype(bool)


hsv = cv2.cvtColor(big, cv2.COLOR_BGR2HSV)
h, s, v = [hsv[:, :, i].astype(int) for i in range(3)]
arena = (h >= 8) & (h <= 30) & (v > 140) & (s > 30) & (s < 140)
mar = (h >= 85) & (h <= 118) & (s > 35)
k9 = np.ones((int(9 * K), int(9 * K)), np.uint8)
a = cv2.morphologyEx(arena.astype(np.uint8), cv2.MORPH_CLOSE, k9)
a = cv2.morphologyEx(a, cv2.MORPH_OPEN, k9).astype(bool)

# ---------------------------------------------------------------- Barco
casco = [(1105, 180), (1125, 195), (1215, 330), (1300, 325), (1400, 345), (1490, 370), (1560, 400), (1640, 465), (1780, 515),
         (1900, 555), (2050, 568), (2140, 598), (2240, 638), (2345, 660), (2340, 705), (2320, 780), (2255, 835), (2245, 945),
         (2150, 925), (2000, 905), (1850, 885), (1700, 862), (1600, 835), (1520, 805), (1440, 765), (1380, 705), (1330, 645),
         (1290, 565), (1240, 465), (1205, 380), (1140, 250)]
mastiles = [
    [(1480, 240), (1520, 240), (1520, 430), (1480, 430)],          # trinquete roto
    [(1985, 0), (2030, 0), (2030, 650), (1985, 650)],              # palo mayor
    [(1760, 395), (2150, 230), (2160, 260), (1770, 420)],          # verga baja con vela
    [(1880, 165), (2100, 70), (2110, 100), (1890, 190)],           # verga alta
    [(1700, 380), (1820, 360), (1830, 480), (1720, 480)],          # vela rota
    [(1880, 380), (1960, 380), (1960, 640), (1880, 640)],          # obenques
    [(2030, 250), (2120, 280), (2130, 600), (2040, 600)],
]
sprite_m = poly_mask(casco)
# El bauprés va en alto: debajo de él se puede caminar (la huella del casco empieza en la proa)
huella_barco = poly_mask(casco[2:])
for m in mastiles:
    sprite_m |= poly_mask(m)
# Rampa: el palo caído desde la arena hasta la cubierta
rampa_m = np.zeros((H, W), np.uint8)
A = np.array([1235, 862.0]) * K
B = np.array([1640, 588.0]) * K
v_ = (B - A); n_ = np.array([-v_[1], v_[0]]) / np.linalg.norm(v_)
cv2.fillPoly(rampa_m, [np.array([A + n_ * 26, B + n_ * 26, B - n_ * 26, A - n_ * 26], np.int32)], 1)
rampa_m = rampa_m.astype(bool)
# Cubierta principal pisable (nivel 1)
cub_m = poly_mask([(1500, 492), (1620, 492), (1720, 522), (1820, 556), (1960, 606), (1992, 648), (1900, 662), (1780, 652),
                   (1660, 618), (1540, 582), (1468, 545)])
cub_m &= ~poly_mask([(1598, 528), (1664, 528), (1664, 572), (1598, 572)])          # escotilla abierta
cub_m &= ~poly_mask([(1898, 620), (1935, 620), (1935, 662), (1898, 662)])          # palo mayor
# ---------------------------------------------------------------- Palmera de la izquierda (tapa a Inés si pasa detrás)
palmera_m = poly_mask([(385, 215), (560, 215), (560, 330), (470, 330), (450, 505), (415, 505), (420, 330), (385, 330)])

# ---------------------------------------------------------------- Objetos pintados que se recogen (parche de arena encima)
objetos = {
    "caja_barco": [1185, 600, 1285, 670],
    "baul": [1115, 688, 1225, 775],
    "caja_grande": [648, 755, 750, 842],
    "barriles": [478, 495, 625, 578],
    "barril_norte": [1625, 258, 1690, 330],
}
parches = {}
for nombre, (x0, y0, x1, y1) in objetos.items():
    X0, Y0, X1, Y1 = [int(round(c * K)) for c in (x0, y0, x1, y1)]
    w, hh = X1 - X0, Y1 - Y0
    # Arena de muestra: el mismo tamaño, desplazada a un lado donde haya arena limpia
    mejor = None
    for dx, dy in ((0, -hh - 6), (-w - 6, 0), (w + 6, 0), (0, hh + 6), (-w - 6, -hh - 6), (w + 6, hh + 6)):
        sx, sy = X0 + dx, Y0 + dy
        if sx < 0 or sy < 0 or sx + w > W or sy + hh > H:
            continue
        frac = a[sy:sy + hh, sx:sx + w].mean()
        if mejor is None or frac > mejor[0]:
            mejor = (frac, sx, sy)
    _, sx, sy = mejor
    muestra = big[sy:sy + hh, sx:sx + w].astype(np.float32)
    # Borde suave para fundir con el entorno
    alpha = np.ones((hh, w), np.float32)
    borde = max(4, int(min(w, hh) * 0.18))
    for i in range(borde):
        t = (i + 1) / borde
        alpha[i, :] = np.minimum(alpha[i, :], t); alpha[-1 - i, :] = np.minimum(alpha[-1 - i, :], t)
        alpha[:, i] = np.minimum(alpha[:, i], t); alpha[:, -1 - i] = np.minimum(alpha[:, -1 - i], t)
    rgba = np.dstack([muestra[:, :, ::-1], alpha * 255]).astype(np.uint8)
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "parche_%s.png" % nombre))
    parches[nombre] = [X0, Y0]

# ---------------------------------------------------------------- Agua y marea
# Franja de marea: de la arena seca hasta el mar abierto, por la orilla de abajo y la del este
mar_m = mar & ~huella_barco
mar_m = cv2.morphologyEx(mar_m.astype(np.uint8), cv2.MORPH_OPEN, np.ones((7, 7), np.uint8)).astype(bool)
# Solo el agua conectada al borde de la imagen es mar (el baúl azul y la pintura del casco no lo son)
n_, etiquetas = cv2.connectedComponents(mar_m.astype(np.uint8))
borde_ids = set(np.unique(np.concatenate([etiquetas[-1, :], etiquetas[:, -1], etiquetas[:, 0]]))) - {0}
mar_m = np.isin(etiquetas, list(borde_ids))
dist_mar = cv2.distanceTransform((~mar_m).astype(np.uint8), cv2.DIST_L2, 5)
BANDA = 120 * K
marea = np.clip(1.0 - dist_mar / BANDA, 0, 1)
marea[mar_m] = 1.0
zona_costa = (np.mgrid[0:H, 0:W][0] > 560 * K)            # solo la costa de abajo y la del este
marea = np.where(zona_costa, marea, 0)
# Pozas de la izquierda (verde = agua que se vadea; azul pozas en la máscara)
pozas = poly_mask([(440, 760), (470, 748), (560, 752), (590, 778), (560, 805), (480, 802), (440, 785)]) | \
        poly_mask([(190, 820), (260, 800), (330, 805), (390, 840), (350, 870), (250, 865), (195, 850)])

# ---------------------------------------------------------------- Capas lógicas
pisable = a.copy()
pisable |= poly_mask([(560, 480), (620, 400), (760, 335), (1100, 325), (1200, 300), (1240, 230), (1700, 235), (1780, 300),
                      (1960, 350), (1990, 420), (1960, 480), (1640, 440), (1500, 380), (1220, 340), (900, 390), (640, 470)]) & ~poly_mask(casco)
# Orilla mojada: se pisa con marea baja (la capa azul decide si la cubre)
pisable |= (marea > 0) & (marea < 0.98) & ~huella_barco
# Sendero del este hacia los acantilados (piedras y escalones)
pisable |= poly_mask([(2215, 445), (2260, 345), (2330, 270), (2420, 170), (2500, 90), (2576, 40), (2576, 120), (2480, 190),
                      (2380, 290), (2310, 370), (2290, 450)])
pisable |= poly_mask([(1960, 430), (2215, 440), (2300, 470), (2380, 520), (2400, 560), (2300, 600), (2100, 590), (1990, 560)]) & ~huella_barco
pisable |= poly_mask([(430, 720), (620, 700), (640, 860), (600, 900), (430, 860)])  # repisa de las pozas
# Sendero que entra a la selva del norte (pintado con quilting.py)
if os.path.exists("camino_canvas.npy"):
    cam = np.load("camino_canvas.npy")
    alto_ext = cam.shape[0] - 280
    franja = cv2.resize(cam[alto_ext:alto_ext + 280].astype(np.uint8), (W, int(round(280 * K))), interpolation=cv2.INTER_NEAREST).astype(bool)
    pisable[:franja.shape[0]] |= franja
pisable &= ~huella_barco
pisable &= ~poly_mask([(415, 470), (460, 470), (460, 510), (415, 510)])          # tronco de la palmera
# Las velas y la jarcia son claras como la arena: arriba a la derecha solo hay roca y selva (salvo el sendero)
sendero = poly_mask([(2215, 445), (2260, 345), (2330, 270), (2420, 170), (2500, 90), (2576, 40), (2576, 120), (2480, 190),
                     (2380, 290), (2310, 370), (2290, 450)])
pisable &= ~(poly_mask([(1700, 0), (2576, 0), (2576, 40), (2420, 170), (2300, 300), (2215, 440), (1995, 425), (1960, 345), (1790, 290), (1700, 230)]) & ~sendero)
# Bajo las velas, la arena solo se pisa donde no hay tela ni cuerdas (el recorte del barco)
pisable &= ~(sprite_m & poly_mask([(1690, 230), (2160, 230), (2160, 520), (1690, 520)]))
for nombre, (x0, y0, x1, y1) in objetos.items():
    pisable &= ~poly_mask([(x0 + 8, (y0 + y1) / 2), (x1 - 8, (y0 + y1) / 2), (x1 - 8, y1 - 4), (x0 + 8, y1 - 4)])
pisable &= ~(mar_m & (marea >= 0.98))
pisable = cv2.morphologyEx(pisable.astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8)).astype(bool)

capas = np.zeros((H, W, 3), np.uint8)
capas[:, :, 0] = pisable * 255
capas[:, :, 1] = pozas * 255
capas[:, :, 2] = (marea * 255).astype(np.uint8)
Image.fromarray(capas).save(os.path.join(OUT, "capas.png"))
masc = np.zeros((H, W, 3), np.uint8)
masc[:, :, 0] = mar_m * 255
masc[:, :, 1] = pozas * 255
masc[:, :, 2] = np.where(mar_m, 0, marea * 255).astype(np.uint8)
masc = cv2.GaussianBlur(masc, (5, 5), 0)
Image.fromarray(masc).save(os.path.join(OUT, "mascara_agua.png"))
cub = np.zeros((H, W, 3), np.uint8)
cub[:, :, 0] = cub_m * 255
cub[:, :, 1] = rampa_m * 255
Image.fromarray(cub).save(os.path.join(OUT, "cubierta.png"))

# ---------------------------------------------------------------- Fondo y sprites recortados
rgb = big[:, :, ::-1]
Image.fromarray(rgb).save(os.path.join(OUT, "fondo.png"))


def recorte(mask, nombre):
    ys, xs = np.where(mask)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    rgba = np.dstack([rgb[y0:y1, x0:x1], (mask[y0:y1, x0:x1] * 255).astype(np.uint8)])
    Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, nombre + ".png"))
    return [int(x0), int(y0)]


# El barco va en tiras verticales, cada una ordenada por la altura del casco en esa tira:
# así Inés queda delante o detrás correctamente aunque el casco esté en diagonal.
ys_b, xs_b = np.where(sprite_m)
bx0, bx1 = xs_b.min(), xs_b.max() + 1
tiras = []
ANCHO_TIRA = int(110 * K)
for tx in range(bx0, bx1, ANCHO_TIRA):
    sub = np.zeros_like(sprite_m)
    sub[:, tx:tx + ANCHO_TIRA] = sprite_m[:, tx:tx + ANCHO_TIRA]
    if not sub.any():
        continue
    col_h = huella_barco[:, tx:tx + ANCHO_TIRA]
    filas = np.where(col_h.any(axis=1))[0]
    centro = min(W - 1, tx + ANCHO_TIRA // 2)
    fil_c = np.where(huella_barco[:, centro])[0]
    fondo_y = int(fil_c.max()) if len(fil_c) else (int(filas.max()) if len(filas) else int(np.where(sub.any(axis=1))[0].max()))
    nombre = "barco_%02d" % len(tiras)
    pos = recorte(sub, nombre)
    tiras.append({"archivo": nombre, "pos": pos, "orden_y": fondo_y})
pos_barco = [int(bx0), 0]
pos_palmera = recorte(palmera_m, "palmera")

info = {
    "tam": [W, H], "escala": K,
    "barco": {"tiras": tiras},
    "palmera": {"pos": pos_palmera, "orden_y": int(505 * K)},
    "parches": parches,
}
json.dump(info, open(os.path.join(OUT, "trozo.json"), "w"), indent=1)

# Vista de control
ctrl = big.copy()
ctrl[pisable] = (ctrl[pisable] * 0.5 + np.array([0, 0, 255]) * 0.5).astype(np.uint8)
ctrl[cub_m] = (ctrl[cub_m] * 0.5 + np.array([0, 255, 0]) * 0.5).astype(np.uint8)
ctrl[rampa_m] = (ctrl[rampa_m] * 0.5 + np.array([255, 255, 0]) * 0.5).astype(np.uint8)
ctrl[(marea > 0.02) & ~pisable] = (ctrl[(marea > 0.02) & ~pisable] * 0.6 + np.array([255, 0, 0]) * 0.4).astype(np.uint8)
cv2.imwrite("z_control.jpg", cv2.resize(ctrl, (W // 3, H // 3)))
print(info)
