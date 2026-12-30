"""Junta fotos lado a lado: folha.py saida.png colunas a.png b.png ..."""
import sys
from PIL import Image
s,c,*f=sys.argv[1:];c=int(c);im=[Image.open(x).convert('RGB') for x in f];w,h=im[0].size
o=Image.new('RGB',(w*c,h*(-(-len(im)//c))))
for i,x in enumerate(im):o.paste(x,(i%c*w,i//c*h))
o.save(s)
