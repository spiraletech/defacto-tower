from PIL import Image,ImageDraw,ImageFont
import random,math,json,os
from pathlib import Path
random.seed(2077); A=Path(__file__).parent/'Assets'; A.mkdir(exist_ok=True)
W,H=1100,720; O=(550,155)
def iso(x,y,z=0):return (O[0]+(x-y)*44,O[1]+(x+y)*22-z)
def rgb(h):return tuple(bytes.fromhex(h.lstrip('#')))
def shift(c,n):return tuple(max(0,min(255,x+n)) for x in c)
def paint(im,pts,col,grain=13):
 col=rgb(col) if isinstance(col,str) else col; pts=[tuple(map(round,p)) for p in pts]; xs,ys=zip(*pts); x0,y0=max(0,min(xs)),max(0,min(ys)); x1,y1=min(im.width,max(xs)+1),min(im.height,max(ys)+1)
 if x1<=x0 or y1<=y0:return
 mask=Image.new('L',(x1-x0,y1-y0)); d=ImageDraw.Draw(mask); d.polygon([(x-x0,y-y0) for x,y in pts],fill=255)
 tex=Image.new('RGB',mask.size,col); d=ImageDraw.Draw(tex)
 for _ in range(max(5,int((x1-x0)*(y1-y0)/22))):
  x=random.randrange(tex.width);y=random.randrange(tex.height); l=random.randint(2,12); c=shift(col,random.randint(-grain,grain));d.line((x,y,x+l,y-random.randint(1,5)),fill=c,width=random.randint(1,3))
 im.paste(tex,(x0,y0),mask)
def tile(x,y):return [iso(x-.5,y-.5),iso(x+.5,y-.5),iso(x+.5,y+.5),iso(x-.5,y+.5)]
def line(im,p,q,c,w=2):ImageDraw.Draw(im).line((p,q),fill=c,width=w)
def font(n):
 for p in ['/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf','/System/Library/Fonts/Supplemental/Georgia Bold.ttf']:
  if os.path.exists(p):return ImageFont.truetype(p,n)
 return ImageFont.load_default()
ground=Image.new('RGBA',(W,H),(0,0,0,0));d=ImageDraw.Draw(ground)
for y in range(12):
 for x in range(12):
  if y in (5,6,7): c=random.choice(['34383b','3d4040','454344','383d40'])
  elif y in (4,8) or (x>=4 and y>=9 and x<=8): c=random.choice(['a08a6e','b19b79','92795e','b5a184'])
  else:c=random.choice(['666343','76724b','6c6c44','81744d'])
  p=tile(x,y);paint(ground,p,c,18)
  if y in (4,8) or (4<=x<=8 and y>=9):
   for k in range(1,4):
    line(ground,iso(x-.5+k/4,y-.5),iso(x-.5+k/4,y+.5),'#796a56',1)
    line(ground,iso(x-.5,y-.5+k/4),iso(x+.5,y-.5+k/4),'#82715a',1)
  if y==6 and x%2==0: paint(ground,[iso(x-.3,6-.04),iso(x+.32,6-.04),iso(x+.32,6+.04),iso(x-.3,6+.04)],'c7b99b',6)
for x in [2,9]:
 for i in range(8):
  yy=4.65+i*.34;paint(ground,[iso(x-.34,yy),iso(x+.34,yy),iso(x+.34,yy+.16),iso(x-.34,yy+.16)],'e2d0a5',13)
for y in (4.5,7.5):line(ground,iso(-.5,y),iso(11.5,y),'#e3c496',4)
for _ in range(500):
 x=random.uniform(-.35,11.35);y=random.choice([random.uniform(3.7,4.4),random.uniform(8,11.3)]);p=iso(x,y);r=random.randint(1,3);ImageDraw.Draw(ground).ellipse((p[0]-r,p[1]-1,p[0]+r,p[1]+1),fill=random.choice(['#b7562f','#d68c38','#b9a05b','#7f462f']))
ground.save(A/'ground.png'); manifest=[]; layers=[]
def save_obj(im,name,x,y):
 bb=im.getbbox();im.crop(bb).save(A/(name+'.png')); cx=(bb[0]+bb[2])/2;cy=(bb[1]+bb[3])/2; manifest.append(dict(name=name,x=cx-O[0],y=O[1]-cy,depth=x+y));layers.append((x+y,im))
def building(name,x0,x1,y0,y1,height,wall,side,roof,sign):
 im=Image.new('RGBA',(W,H)); p=[iso(x0-.48,y0-.48),iso(x1+.48,y0-.48),iso(x1+.48,y1+.48),iso(x0-.48,y1+.48)];t=[(x,y-height) for x,y in p]
 paint(im,[p[0],p[3],t[3],t[0]],side,24);paint(im,[p[3],p[2],t[2],t[3]],wall,28);paint(im,[p[2],p[1],t[1],t[2]],side,22);paint(im,t,roof,22)
 for h in range(13,height,15):line(im,iso(x0-.48,y1+.48,h),iso(x1+.48,y1+.48,h),'#7e6754',1)
 for x in range(x0,x1+1):
  for z in range(28,height-9,34):
   pts=[iso(x-.23,y1+.49,z),iso(x+.23,y1+.49,z),iso(x+.23,y1+.49,z+23),iso(x-.23,y1+.49,z+23)];paint(im,pts,'262f35',8);line(im,iso(x,y1+.5,z),iso(x,y1+.5,z+23),'#c2a77e',2);line(im,iso(x-.23,y1+.5,z+11),iso(x+.23,y1+.5,z+11),'#c2a77e',2)
 for y in range(y0,y1+1):
  for z in range(30,height-9,34):paint(im,[iso(x1+.49,y-.21,z),iso(x1+.49,y+.21,z),iso(x1+.49,y+.21,z+21),iso(x1+.49,y-.21,z+21)],'344853',10)
 x=(x0+x1)/2;paint(im,[iso(x-.38,y1+.49,0),iso(x+.38,y1+.49,0),iso(x+.38,y1+.49,30),iso(x-.38,y1+.49,30)],'463c2d',10)
 sx,sy=iso(x,y1+.5,40); d=ImageDraw.Draw(im); box=d.textbbox((0,0),sign,font=font(12));tw=box[2];d.rounded_rectangle((sx-tw/2-6,sy-10,sx+tw/2+6,sy+9),radius=2,fill='#3f493b',outline='#d6b978',width=2);d.text((sx,sy),sign,anchor='mm',font=font(12),fill='#f6dfac')
 for i in range(2):
  rx=x0+.6+i*1.3;ry=y0+.6;paint(im,[iso(rx-.22,ry-.2,height),iso(rx+.22,ry-.2,height),iso(rx+.22,ry+.2,height),iso(rx-.22,ry+.2,height)],'655b50',12)
 save_obj(im,name,(x0+x1)/2,y1+.48)
building('forge',1,4,1,3,116,'b28c62','80634e','6b4c3d','BUILD FORGE')
building('archive',7,10,1,3,142,'b7a27c','85735f','53625b','ARCHIVE SPIRE')
building('kiosk',1,2,9,10,62,'ba905b','8b684b','6b543c','ETHERTECH')
def tree(name,x,y):
 im=Image.new('RGBA',(W,H));px,py=iso(x,y);d=ImageDraw.Draw(im);d.ellipse((px-24,py-9,px+25,py+9),fill=(35,27,21,100));d.polygon([(px-5,py),(px+5,py),(px+3,py-66),(px-3,py-65)],fill='#62402a')
 for _ in range(310):
  ang=random.random()*math.tau;r=math.sqrt(random.random());xx=px+math.cos(ang)*r*37;yy=py-64+math.sin(ang)*r*29; rr=random.randint(3,8);c=random.choice(['#8d3928','#b64b28','#cc6428','#e18c35','#efad43','#ad572c','#e7a049']);d.ellipse((xx-rr,yy-rr*.66,xx+rr,yy+rr*.66),fill=c)
 save_obj(im,name,x,y)
for name,x,y in [('tree1',0,4),('tree2',11,8),('tree3',5,10),('tree4',10,10)]:tree(name,x,y)
im=Image.new('RGBA',(W,H));d=ImageDraw.Draw(im);px,py=iso(11,10);d.line((px,py,px,py-50),fill='#3e3d34',width=4);d.ellipse((px-7,py-61,px+7,py-47),fill='#f2d89b',outline='#504334',width=2);save_obj(im,'lamp',11,10)
spec={'director':('#e2b28d','#18343b','#297e9b','#141c25','#9ec94a'),'op':('#d4a17a','#e0d4b8','#28466a','#332a26','#dba550'),'saelis':('#ece9dd','#aeb7b9','#e3e5de','#35434d','#f34256'),'form':('#e8bc9d','#2a6e91','#278a91','#242c35','#63d2de')}
for name,(skin,hair,coat,pants,visor) in spec.items():
 im=Image.new('RGBA',(32,43));d=ImageDraw.Draw(im);d.ellipse((5,37,27,42),fill=(29,24,20,125));d.rectangle((9,32,14,38),fill=pants);d.rectangle((18,32,23,38),fill=pants);d.rectangle((7,37,14,40),fill='#302a28');d.rectangle((18,37,25,40),fill='#302a28');d.polygon([(8,20),(24,20),(28,31),(23,34),(9,34),(4,31)],fill=coat,outline='#302b29');d.rectangle((4,23,8,29),fill=coat);d.rectangle((24,23,28,29),fill=coat);d.rectangle((4,29,8,32),fill=skin);d.rectangle((24,29,28,32),fill=skin);d.line((16,23,16,33),fill='#d9b37d',width=1)
 d.rounded_rectangle((5,3,26,23),radius=5,fill=skin,outline='#3b3430',width=1);d.rectangle((8,5,23,7),fill=hair)
 if name=='saelis':d.rounded_rectangle((6,9,25,16),radius=2,fill='#3b3138');d.rectangle((8,11,23,14),fill=visor);d.rectangle((9,18,22,20),fill='#bdc6c8');d.line((16,4,16,8),fill='#909aa0')
 elif name=='op':d.polygon([(1,9),(15,0),(30,9),(25,12),(5,12)],fill='#c4a06b',outline='#594232');d.line((3,10,27,10),fill='#f4ca79',width=2);d.rectangle((8,14,11,16),fill='#292b30');d.rectangle((20,14,23,16),fill='#292b30');d.polygon([(8,18),(24,18),(21,25),(16,29),(11,25)],fill='#e6e0d4')
 else:d.polygon([(5,8),(8,2),(23,2),(27,7),(27,11),(23,8),(8,10)],fill=hair);d.rectangle((7,11,24,15),fill='#263039');d.rectangle((9,12,22,14),fill=visor);d.rectangle((14,18,18,19),fill='#925e4d')
 im.resize((64,86),Image.Resampling.NEAREST).save(A/(name+'.png'))
icon=Image.new('RGB',(1024,1024),'#314437');d=ImageDraw.Draw(icon);d.rounded_rectangle((90,90,934,934),radius=135,fill='#b99c6e',outline='#e8d4a1',width=18);ico=Image.open(A/'saelis.png').resize((576,774),Image.Resampling.NEAREST);icon.paste(ico,(224,125),ico);icon.save(A/'AppIcon.png')
(A/'scenery.json').write_text(json.dumps(manifest,indent=2))
for name,x,y in [('director',5,8),('op',3,4),('saelis',7,8),('form',10,4)]:
 im=Image.new('RGBA',(W,H));a=Image.open(A/(name+'.png'));px,py=iso(x,y);im.alpha_composite(a,(round(px-a.width/2),round(py-a.height+4)));layers.append((x+y,im))
base=Image.new('RGBA',(W,H),'#302e29');base.alpha_composite(ground)
for _,im in sorted(layers,key=lambda x:x[0]):base.alpha_composite(im)
base.crop((125,45,975,690)).convert('RGB').save(A/'preview.jpg',quality=94)
