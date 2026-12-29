# Redesenha a logomarca PMESP (vetorial, sem serrilhado) e a bandeira paulista.
from PIL import Image,ImageDraw,ImageFont
import math,sys
out=sys.argv[1]; S=4
def star(c,r,k,rot=-90):
  return [(c[0]+(r if i%2==0 else r*k)*math.cos(math.radians(rot+36*i)),c[1]+(r if i%2==0 else r*k)*math.sin(math.radians(rot+36*i))) for i in range(10)]
def arctext(im,t,c,r,mid,font,fill,flip=False,sp=1.0):
  d=ImageDraw.Draw(im);w=[font.getlength(x)*sp for x in t];tot=sum(w);a=-tot/2
  for ch,cw in zip(t,w):
    ang=(a+cw/2)/r;a+=cw
    g=Image.new('RGBA',(int(font.size*2),)*2);ImageDraw.Draw(g).text((font.size,font.size),ch,font=font,fill=fill,anchor='mm')
    if not flip: th=math.radians(mid)+ang; x,y=c[0]+r*math.cos(th),c[1]+r*math.sin(th); g=g.rotate(-math.degrees(ang),resample=Image.BICUBIC)
    else: th=math.radians(mid)-ang; x,y=c[0]+r*math.cos(th),c[1]+r*math.sin(th); g=g.rotate(math.degrees(ang),resample=Image.BICUBIC)
    im.alpha_composite(g,(int(x-font.size),int(y-font.size)))
def logo(px=512):
  N=px*S;u=N/681;im=Image.new('RGBA',(N,N),(0,0,0,0));d=ImageDraw.Draw(im)
  K=(24,20,20,255);W=(250,250,250,255);c=(340*u,(330+45)*u)
  P=lambda x,y:(x*u,(y+45)*u)
  R=240*u
  # disco branco com contorno preto
  d.ellipse([c[0]-R,c[1]-R,c[0]+R,c[1]+R],fill=W,outline=K,width=int(9*u))
  # asas de listras (esquerda em cima, direita em baixo)
  for sgn in (1,-1):
    def Q(x,y): return (c[0]+sgn*x*u,c[1]+sgn*y*u)
    d.polygon([Q(-150,-172),Q(30,-172),Q(0,8),Q(-312,8)],fill=W)
    for i in range(6):
      y=-166+i*30; xl=-138-(y+166)*1.12
      d.polygon([Q(xl,y),Q(20,y),Q(20,y+15),Q(xl-17,y+15)],fill=K)
  # faixa superior em arco
  a0,a1=218,322
  def ring(r0,r1,a,b,col):
    p=[(c[0]+r1*u*math.cos(math.radians(t/4)),c[1]+r1*u*math.sin(math.radians(t/4))) for t in range(int(a*4),int(b*4)+1)]
    p+=[(c[0]+r0*u*math.cos(math.radians(t/4)),c[1]+r0*u*math.sin(math.radians(t/4))) for t in range(int(b*4),int(a*4)-1,-1)]
    d.polygon(p,fill=col)
  ring(214,352,a0-2,a1+2,K);ring(224,342,a0,a1,W)
  # miolo
  for r,col in((140,W),(134,K),(129,(16,46,92,255)),(97,W),(93,(214,38,30,255))):
    d.ellipse([c[0]-r*u,c[1]-r*u,c[0]+r*u,c[1]+r*u],fill=col)
  for i in range(27):
    t=2*math.pi*i/27-math.pi/2;d.polygon(star((c[0]+113*u*math.cos(t),c[1]+113*u*math.sin(t)),10*u,.42),fill=W)
  s=star(c,80*u,.45)
  for i in range(10):
    d.polygon([c,s[i],s[(i+1)%10]],fill=(255,222,20,255) if i%2 else (176,146,14,255))
  f=ImageFont.truetype('C:/Windows/Fonts/bahnschrift.ttf',int(80*u));f.set_variation_by_axes([700,75])
  arctext(im,'POLÍCIA MILITAR',c,280*u,-90,f,K,sp=1.02)
  f=ImageFont.truetype('C:/Windows/Fonts/bahnschrift.ttf',int(34*u));f.set_variation_by_axes([700,90])
  arctext(im,'SÃO PAULO',c,207*u,90,f,K,flip=True,sp=1.1)
  return im.resize((px,px),Image.LANCZOS)
BR=[(-60.2,5.2),(-59.8,3.6),(-59.9,2),(-58.5,1.4),(-56.5,2),(-54.6,2.3),(-52.9,2.2),(-51.6,4.1),(-50,1.8),(-50,0),(-48,-.7),(-44.5,-2.2),(-41.5,-2.9),(-38.5,-3.7),(-35.4,-5.2),(-34.8,-7.5),(-37,-10.8),(-39,-13.3),(-39.2,-17.8),(-40.9,-21.9),(-42,-23),(-44.6,-23.3),(-48.2,-25.5),(-48.6,-28),(-50.2,-30),(-52.3,-32.4),(-53.4,-33.7),(-53.6,-32),(-57.6,-30.2),(-55.8,-28.2),(-53.7,-26.8),(-54.5,-25.5),(-54.3,-24.1),(-55.4,-23.9),(-55.9,-22.2),(-57.9,-22),(-58,-20),(-57.6,-18),(-58.4,-16.3),(-60.2,-16.2),(-60.4,-13.8),(-62.8,-13),(-65.2,-11.7),(-65.4,-9.8),(-68.5,-11.1),(-70.6,-9.6),(-73.2,-9.4),(-73.9,-7.4),(-72.9,-5.2),(-69.9,-4.3),(-69.4,-1.2),(-70,.6),(-69.8,1.7),(-67.2,2.2),(-66.3,.8),(-64.2,1.6),(-63.4,2.3),(-64.6,4.1),(-62.8,3.7)]
def flag(w=512,cinza=False):
  h=int(w*46/70);W,H=w*S,h*S;im=Image.new('RGB',(W,H));d=ImageDraw.Draw(im)
  K,B,R,A,Y=((22,22,24),(150,155,160),(70,73,77),(40,42,46),(150,155,160)) if cinza else ((14,14,15),(240,240,238),(200,16,46),(20,68,150),(247,199,30))
  for i in range(13): d.rectangle([0,H*i/13,W,H*(i+1)/13],fill=K if i%2==0 else B)
  cw,ch=W*.385,H*5/13;d.rectangle([0,0,cw,ch],fill=R)
  cx,cy,r=cw/2,ch/2,ch*.40;d.ellipse([cx-r,cy-r,cx+r,cy+r],fill=B)
  k=r*1.5/39;d.polygon([(cx+(x+54.3)*k,cy-(y+14.2)*k) for x,y in BR],fill=A)
  for sx in(.09,.91):
    for sy in(.14,.86): d.polygon(star((cw*sx,ch*sy),ch*.085,.4),fill=Y)
  return im.resize((w,h),Image.LANCZOS)
logo(512).save(out+'/logomarca_pmesp.png');flag().save(out+'/bandeira_sp.png');flag(cinza=True).save(out+'/bandeira_sp_cinza.png')
W=Image.new('RGB',(1600,540),(120,130,140));W.paste(logo(512),(5,10),logo(512));W.paste(flag(),(530,10));W.paste(flag(cinza=True),(1060,10));W.save(out+'/_folha.png')
