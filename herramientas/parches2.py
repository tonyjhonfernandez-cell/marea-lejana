"""Parches sin fantasma: el objeto se borra rellenando el hueco con trozos reales de arena (estilo Criminisi)
sobre la imagen original; el parche es la zona ya rellenada, idéntica al fondo fuera del hueco."""
import json, numpy as np, cv2
from PIL import Image
from rellenar_mod import rellenar
K = 1.35
src = cv2.imread('ref.jpg').astype(np.float32)
objetos = {  # caja (bbox del objeto con su sombra) en px de la imagen original
    "caja_barco": [1168, 598, 1287, 678],
    "baul": [1090, 686, 1228, 782],
    "caja_grande": [622, 750, 754, 852],
    "barriles": [466, 494, 626, 584],
    "barril_norte": [1612, 256, 1692, 334],
}
info = json.load(open('salida/trozo.json'))
for nombre, (x0, y0, x1, y1) in objetos.items():
    M = 60
    cx0, cy0, cx1, cy1 = max(0, x0 - M), max(0, y0 - M), x1 + M, y1 + M
    rec = src[cy0:cy1, cx0:cx1].copy()
    hueco = np.zeros(rec.shape[:2], np.uint8)
    cv2.rectangle(hueco, (x0 - cx0, y0 - cy0), (x1 - cx0, y1 - cy0), 1, -1)
    lleno, it = rellenar(rec, hueco, buscar=60)
    # parche en la escala del juego, con la zona del hueco más un margen (fuera del hueco es igual al fondo)
    m2 = 8
    px0, py0, px1, py1 = x0 - cx0 - m2, y0 - cy0 - m2, x1 - cx0 + m2, y1 - cy0 + m2
    trozo = lleno[py0:py1, px0:px1]
    big = cv2.resize(trozo, (int(round(trozo.shape[1] * K)), int(round(trozo.shape[0] * K))), interpolation=cv2.INTER_CUBIC)
    alfa = np.full(big.shape[:2], 255, np.uint8)
    rgba = np.dstack([big[:, :, ::-1].clip(0, 255).astype(np.uint8), alfa])
    Image.fromarray(rgba, 'RGBA').save('salida/parche_%s.png' % nombre)
    info["parches"][nombre] = [int(round((x0 - m2) * K)), int(round((y0 - m2) * K))]
    print(nombre, it)
json.dump(info, open('salida/trozo.json', 'w'), indent=1)
