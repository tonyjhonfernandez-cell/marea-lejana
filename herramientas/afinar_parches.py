import numpy as np, json
from PIL import Image
info=json.load(open('salida/trozo.json'))
for n in info['parches']:
    im=np.array(Image.open('salida/parche_%s.png'%n)); h,w=im.shape[:2]; a=np.full((h,w),255,np.float32)
    for i in range(8):
        t=(i+1)/9*255; a[i,:]=np.minimum(a[i,:],t);a[-1-i,:]=np.minimum(a[-1-i,:],t);a[:,i]=np.minimum(a[:,i],t);a[:,-1-i]=np.minimum(a[:,-1-i],t)
    im[:,:,3]=a.astype(np.uint8); Image.fromarray(im).save('salida/parche_%s.png'%n)
