import cv2, numpy as np
P = 7
def rellenar(img, hueco, buscar=110):
    H, W = img.shape[:2]
    hueco = hueco.copy() > 0
    conf = (~hueco).astype(np.float32)
    gx = cv2.Sobel(cv2.cvtColor(img.astype(np.uint8), cv2.COLOR_BGR2GRAY), cv2.CV_32F, 1, 0)
    gy = cv2.Sobel(cv2.cvtColor(img.astype(np.uint8), cv2.COLOR_BGR2GRAY), cv2.CV_32F, 0, 1)
    it = 0
    while hueco.any():
        it += 1
        frente = hueco & (cv2.dilate((~hueco).astype(np.uint8), np.ones((3,3),np.uint8)) > 0)
        ys, xs = np.nonzero(frente)
        # prioridad: confianza del vecindario + fuerza de borde
        c = cv2.blur(conf, (2*P+1, 2*P+1))
        g = cv2.blur(np.hypot(gx, gy) * (~hueco), (2*P+1, 2*P+1))
        pri = c[ys, xs] * (1.0 + g[ys, xs] / (g.max() + 1e-6))
        k = np.argmax(pri); cy, cx = int(ys[k]), int(xs[k])
        y0, y1 = max(cy-P, 0), min(cy+P+1, H); x0, x1 = max(cx-P, 0), min(cx+P+1, W)
        tpl = img[y0:y1, x0:x1]; conocido = (~hueco[y0:y1, x0:x1]).astype(np.float32)
        sy0, sy1 = max(y0-buscar, 0), min(y1+buscar, H); sx0, sx1 = max(x0-buscar, 0), min(x1+buscar, W)
        zona = img[sy0:sy1, sx0:sx1]
        m3 = np.repeat(conocido[:, :, None], 3, axis=2)
        res = cv2.matchTemplate(zona, tpl, cv2.TM_SQDIFF, mask=m3)
        # no usar como fuente parches que toquen el hueco
        h_zona = hueco[sy0:sy1, sx0:sx1].astype(np.uint8)
        malo = cv2.dilate(h_zona, np.ones((y1-y0, x1-x0), np.uint8), anchor=(0, 0))[:res.shape[0], :res.shape[1]]
        res[malo > 0] = np.inf
        res[~np.isfinite(res)] = np.inf
        by, bx = np.unravel_index(np.argmin(res), res.shape)
        fuente = zona[by:by+(y1-y0), bx:bx+(x1-x0)]
        llenar = hueco[y0:y1, x0:x1]
        img[y0:y1, x0:x1][llenar] = fuente[llenar]
        conf[y0:y1, x0:x1][llenar] = c[cy, cx]
        hueco[y0:y1, x0:x1][llenar] = False
    return img, it
