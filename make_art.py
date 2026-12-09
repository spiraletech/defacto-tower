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
  p=tile(x,y);paint(ground,p,c,10)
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
ACTOR_HEIGHT=86
DOOR_CLEAR_HEIGHT=110
DOOR_HALF_WIDTH=.80
assert DOOR_CLEAR_HEIGHT >= ACTOR_HEIGHT*1.25
assert DOOR_HALF_WIDTH*2*44 >= 64
entrances=[]
def save_obj(im,name,x,y):
 bb=im.getbbox();im.crop(bb).save(A/(name+'.png')); cx=(bb[0]+bb[2])/2;cy=(bb[1]+bb[3])/2; manifest.append(dict(name=name,x=cx-O[0],y=O[1]-cy,depth=x+y));layers.append((x+y,im))
def building(name,x0,x1,y0,y1,height,wall,side,roof,sign):
 im=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(im)
 a,b,c,e=x0-.48,x1+.48,y0-.48,y1+.48
 def plane(x,y,z=0):return iso(x,y,z)
 def face(pts,col,g=7):paint(im,pts,col,g)
 def front(l,r,z,h,col,g=6):face([plane(l,e,z),plane(r,e,z),plane(r,e,z+h),plane(l,e,z+h)],col,g)
 def flank(l,r,z,h,col,g=6):face([plane(b,l,z),plane(b,r,z),plane(b,r,z+h),plane(b,l,z+h)],col,g)
 front(a,b,0,height,wall,11);flank(c,e,0,height,side,10)
 front(a,b,0,9,'74604e');flank(c,e,0,9,'5c5146')
 # Quoins and stone belt courses anchor the facade.
 for z in range(16,height-5,12):
  line(im,plane(a,e,z),plane(b,e,z),'#90785e',1)
  line(im,plane(b,c,z),plane(b,e,z),'#69594b',1)
  for j in range(int((b-a)*2)+1):
   x=a+j*.5+(z//12%2)*.25
   if x<b:line(im,plane(x,e,z-9),plane(x,e,z),'#a58b70',1)
 for x in (a,b-.12):
  front(x,x+.12,9,height-9,'c6a77c')
 mid=(a+b)/2
 # Tall ground-floor glazing, separated from the central doorway.
 for x in range(x0,x1+1):
  if abs(x-mid) >= DOOR_HALF_WIDTH+.35:
   front(x-.32,x+.32,35,65,'645749')
   front(x-.25,x+.25,39,57,'394c50')
   front(x-.21,x+.21,41,13,'af8c5d')
   line(im,plane(x,e,39),plane(x,e,96),'#c9b089',2)
   line(im,plane(x-.25,e,68),plane(x+.25,e,68),'#c9b089',1)
   front(x-.36,x+.36,32,3,'dec49a')
 for y in range(y0,y1+1):
  flank(y-.30,y+.30,35,65,'544b43')
  flank(y-.23,y+.23,39,57,'36545c')
  line(im,plane(b,y,39),plane(b,y,96),'#ad9775',2)
  line(im,plane(b,y-.23,68),plane(b,y+.23,68),'#ad9775',1)
  flank(y-.34,y+.34,32,3,'b19a7c')
 # Upper story begins above the human-scale entry.
 for z in range(143,height-24,34):
  front(a,b,z-5,3,'d4b995');flank(c,e,z-5,3,'98816a')
  for x in range(x0,x1+1):
   front(x-.32,x+.32,z,23,'645749')
   front(x-.25,x+.25,z+3,17,'394c50')
   front(x-.21,x+.21,z+4,5,'af8c5d' if (x+z//34)%3==0 else '5b7777')
   line(im,plane(x,e,z+3),plane(x,e,z+20),'#c9b089',2)
   line(im,plane(x-.25,e,z+11),plane(x+.25,e,z+11),'#c9b089',1)
   front(x-.37,x+.37,z-2,3,'dec49a')
  for y in range(y0,y1+1):
   flank(y-.28,y+.28,z,23,'544b43')
   flank(y-.21,y+.21,z+3,17,'36545c')
   line(im,plane(b,y,z+3),plane(b,y,z+20),'#ad9775',1)
   flank(y-.32,y+.32,z-2,3,'b19a7c')
 # Each building has a distinctive silhouette and street-level identity.
 if name=='forge':
  rise=32; ridge=(c+e)/2
  face([plane(a,c,height),plane(b,c,height),plane(b,ridge,height+rise),plane(a,ridge,height+rise)],'745043',9)
  face([plane(a,ridge,height+rise),plane(b,ridge,height+rise),plane(b,e,height),plane(a,e,height)],'a66d4b',10)
  face([plane(b,c,height),plane(b,e,height),plane(b,ridge,height+rise)],'8e6a50',7)
  for j in range(1,9):
   y=ridge+(e-ridge)*j/9;z=height+rise*(1-j/9)
   line(im,plane(a,y,z),plane(b,y,z),'#754a3b',2)
   for k in range(1,10):
    x=a+(b-a)*(k+(j%2)*.5)/11
    line(im,plane(x,y,z),plane(x,y+(e-ridge)/10,z-rise/10),'#bb8058',1)
  rx=b-.7;ry=c+.65;z=height+19
  face([plane(rx-.24,ry-.22,z),plane(rx+.24,ry-.22,z),plane(rx+.24,ry+.22,z),plane(rx-.24,ry+.22,z)],'543f36')
  face([plane(rx-.24,ry+.22,z),plane(rx+.24,ry+.22,z),plane(rx+.24,ry+.22,z+27),plane(rx-.24,ry+.22,z+27)],'9e7359')
  face([plane(rx+.24,ry-.22,z),plane(rx+.24,ry+.22,z),plane(rx+.24,ry+.22,z+27),plane(rx+.24,ry-.22,z+27)],'735248')
  face([plane(rx-.29,ry-.27,z+27),plane(rx+.29,ry-.27,z+27),plane(rx+.29,ry+.27,z+27),plane(rx-.29,ry+.27,z+27)],'55483e')
 elif name=='archive':
  face([plane(a,c,height),plane(b,c,height),plane(b,e,height),plane(a,e,height)],'597b72',7)
  front(a,b,height-5,7,'bba77f');flank(c,e,height-5,7,'857b62')
  for x in range(x0,x1+1):
   front(x-.25,x+.25,height+2,6,'d0bc93')
  # Raised reading-room lantern, inside the existing footprint.
  l,r=mid-.85,mid+.85;u,v=(c+e)/2-.6,(c+e)/2+.6
  face([plane(l,v,height),plane(r,v,height),plane(r,v,height+19),plane(l,v,height+19)],'c8b58c')
  face([plane(r,u,height),plane(r,v,height),plane(r,v,height+19),plane(r,u,height+19)],'9e9173')
  for x in [mid-.52,mid,mid+.52]:
   face([plane(x-.15,v,height+3),plane(x+.15,v,height+3),plane(x+.15,v,height+15),plane(x-.15,v,height+15)],'466e70')
  peak=plane(mid,(u+v)/2,height+39)
  face([plane(l,u,height+19),plane(r,u,height+19),peak],'4d6763')
  face([plane(r,u,height+19),plane(r,v,height+19),peak],'3d5855')
  face([plane(r,v,height+19),plane(l,v,height+19),peak],'668c79')
  px,py=peak;d.line((px,py,px,py-10),fill='#dcc08b',width=2)
 else:
  ridge=(c+e)/2;rise=20
  face([plane(a,c,height),plane(b,c,height),plane(b,ridge,height+rise),plane(a,ridge,height+rise)],'735145')
  face([plane(a,ridge,height+rise),plane(b,ridge,height+rise),plane(b,e,height),plane(a,e,height)],'b57b53')
  face([plane(b,c,height),plane(b,e,height),plane(b,ridge,height+rise)],'987150')
  for j in range(1,7):
   y=ridge+(e-ridge)*j/7
   line(im,plane(a,y,height+rise*(1-j/7)),plane(b,y,height+rise*(1-j/7)),'#87583d',2)
 # Measured entrance: a clear 110px opening, 70.4px projected width.
 assert height >= DOOR_CLEAR_HEIGHT+32
 assert mid-DOOR_HALF_WIDTH-.07 >= a and mid+DOOR_HALF_WIDTH+.07 <= b
 front(mid-.88,mid+.88,0,115,'55443a')
 front(mid-DOOR_HALF_WIDTH,mid+DOOR_HALF_WIDTH,1,DOOR_CLEAR_HEIGHT,'79523d')
 front(mid-.70,mid+.70,48,55,'425f65')
 front(mid-.67,mid+.67,51,49,'506f72')
 for x in [mid-.36,mid,mid+.36]:
  line(im,plane(x,e,48),plane(x,e,103),'#bba07a',2)
 line(im,plane(mid-.70,e,77),plane(mid+.70,e,77),'#bba07a',2)
 line(im,plane(mid,e,3),plane(mid,e,110),'#c4a376',2)
 for x in [mid-.10,mid+.10]:
  px,py=plane(x,e,42);d.rectangle((px-1,py-2,px+1,py+2),fill='#e8c980')
 front(mid-.88,mid+.88,111,5,'dcc199')
 front(mid-.86,mid+.86,0,2,'b6a186')
 if name!='kiosk':
  for x in [mid-1.12,mid+1.12]:
   px,py=plane(x,e,72);d.rectangle((px-3,py-5,px+3,py+4),fill='#56473a');d.rectangle((px-2,py-3,px+2,py+2),fill='#efcf82')
 else:
  # Awning stays above the door opening, never crosses the walkable clearance.
  for j in range(8):
   l=a+(b-a)*j/8;r=a+(b-a)*(j+1)/8
   face([plane(l,e,126),plane(r,e,126),plane(r,e+.18,118),plane(l,e+.18,118)],'b16f45' if j%2 else 'e7c693',3)
 bottom=plane(mid,e,1);top=plane(mid,e,1+DOOR_CLEAR_HEIGHT)
 assert abs(bottom[1]-top[1])==DOOR_CLEAR_HEIGHT
 assert 0<=top[1]<bottom[1]<H
 entrances.append((name,DOOR_CLEAR_HEIGHT,DOOR_HALF_WIDTH*2*44))
 sx,sy=plane(mid,e,134 if name!='kiosk' else 145)
 box=d.textbbox((0,0),sign,font=font(12));tw=box[2]-box[0]
 d.rounded_rectangle((sx-tw/2-6,sy-9,sx+tw/2+6,sy+9),radius=3,fill='#34483e',outline='#dec18a',width=2)
 d.text((sx,sy),sign,anchor='mm',font=font(12),fill='#fae5bd')
 save_obj(im,name,mid,e)
building('forge',1,4,1,3,174,'ba9872','90735c','6b4c3d','BUILD FORGE')
building('archive',7,10,1,3,204,'c3b08c','91806a','53625b','ARCHIVE SPIRE')
building('kiosk',1,2,9,10,156,'c29a69','947458','6b543c','ETHERTECH')
def tree(name,x,y):
 im=Image.new('RGBA',(W,H));px,py=iso(x,y);d=ImageDraw.Draw(im);d.ellipse((px-24,py-9,px+25,py+9),fill=(35,27,21,100));d.polygon([(px-5,py),(px+5,py),(px+3,py-66),(px-3,py-65)],fill='#62402a')
 for _ in range(480):
  ang=random.random()*math.tau;r=math.sqrt(random.random());xx=px+math.cos(ang)*r*37;yy=py-64+math.sin(ang)*r*29; rr=random.randint(2,6);c=random.choice(['#8d3928','#b64b28','#cc6428','#e18c35','#efad43','#ad572c','#e7a049']);d.polygon([(xx-rr,yy),(xx-rr/2,yy-rr*.65),(xx+rr/2,yy-rr*.65),(xx+rr,yy),(xx+rr/2,yy+rr*.65),(xx-rr/2,yy+rr*.65)],fill=c)
 save_obj(im,name,x,y)
for name,x,y in [('tree1',0,4),('tree2',11,8),('tree3',5,10),('tree4',10,10)]:tree(name,x,y)
im=Image.new('RGBA',(W,H));d=ImageDraw.Draw(im);px,py=iso(11,10);d.line((px,py,px,py-50),fill='#3e3d34',width=4);d.ellipse((px-7,py-61,px+7,py-47),fill='#f2d89b',outline='#504334',width=2);save_obj(im,'lamp',11,10)
spec={'director':('#dfb38c','#28434b','#337b92','#28323c','#a6c95b'),'op':('#d7a781','#e4dbc7','#354d76','#403a37','#dba550'),'saelis':('#efede3','#b3c0be','#e3e8de','#35434d','#f34256'),'form':('#e5b99b','#2b6d8e','#3d8985','#333c43','#63d2de')}
# True 64 x 86 pixel canvases: no 2x nearest-neighbor block enlargement.
for name,(skin,hair,coat,pants,visor) in spec.items():
 im=Image.new('RGBA',(64,86));d=ImageDraw.Draw(im)
 def poly(p,c,o=None):d.polygon(p,fill=c,outline=o)
 def rect(b,c):d.rectangle(b,fill=c)
 def ln(p,c,w=1):d.line(p,fill=c,width=w)
 def shade(c,n):return shift(rgb(c),n)
 outline='#353331'
 d.ellipse((10,75,54,84),fill=(25,24,20,95))
 # Compact articulated body with individual jacket construction.
 poly([(19,56),(30,56),(29,75),(18,77),(16,73)],pants,outline)
 poly([(34,56),(45,56),(47,73),(45,77),(34,75)],pants,outline)
 rect((20,61,23,72),shade(pants,18));rect((36,61,39,72),shade(pants,18))
 poly([(15,74),(28,74),(30,79),(29,81),(13,81),(12,78)],'#39332f',outline)
 poly([(35,74),(47,74),(51,78),(50,81),(34,81),(33,79)],'#39332f',outline)
 ln([(15,79),(28,79)],'#766252');ln([(36,79),(49,79)],'#766252')
 poly([(19,39),(45,39),(52,45),(48,62),(43,67),(21,67),(16,62),(12,45)],coat,outline)
 poly([(18,44),(26,43),(25,62),(20,64),(17,59)],shade(coat,16))
 poly([(42,44),(48,46),(46,62),(40,64)],shade(coat,-17))
 for x in [10,46]:
  poly([(x,45),(x+8,43),(x+10,53),(x+9,59),(x+2,59),(x,55)],coat,outline)
  rect((x+2,57,x+8,59),shade(coat,-20))
  d.rounded_rectangle((x+1,60,x+8,66),radius=2,fill=skin,outline=outline)
  ln([(x+3,62),(x+3,64)],shade(skin,17))
 if name=='saelis':
  poly([(20,43),(44,43),(45,59),(39,64),(25,64),(19,59)],'#d6ded7','#8a9b96')
  rect((27,47,37,57),'#b2bfba');rect((29,49,35,54),'#e4eae2');rect((30,50,33,52),'#e24659')
  ln([(32,60),(32,65)],'#9ca8a2')
 elif name=='op':
  poly([(22,41),(32,48),(42,41),(38,54),(32,58),(26,54)],'#e6d6b6')
  ln([(32,49),(32,66)],'#c6a26b',2);rect((20,55,25,58),'#6e86a0')
 else:
  poly([(22,40),(32,48),(42,40),(40,50),(32,54),(24,50)],shade(coat,-26))
  ln([(32,49),(32,66)],'#d2b286',1)
  rect((20,54,25,57),shade(coat,27))
  if name=='form':rect((40,54,44,59),'#d8b982');rect((41,55,43,56),'#af7354')
 # Head: pixel clusters, silhouette highlights and distinct accessories.
 if name=='op':
  # Face geometry begins below the brim; no scalp exists behind the cone.
  poly([(14,23),(50,23),(51,31),(47,41),(39,46),(25,46),(17,41),(13,32)],skin,outline)
  poly([(15,26),(18,27),(18,35),(24,41),(39,44),(25,44),(17,39),(15,32)],shade(skin,-24))
 else:
  poly([(16,7),(25,3),(39,3),(48,8),(53,16),(53,32),(49,41),(40,46),(24,46),(15,40),(11,32),(11,17)],skin,outline)
  poly([(13,22),(17,24),(17,35),(23,41),(39,44),(25,44),(16,39),(13,32)],shade(skin,-24))
  ln([(19,12),(24,8),(38,8)],shade(skin,22),2)
 if name=='saelis':
  poly([(16,7),(25,3),(40,3),(49,9),(52,17),(12,17),(13,12)],'#c5ceca',outline)
  rect((24,6,38,9),'#f4f4eb');rect((17,13,46,15),'#9fada8')
  poly([(13,19),(17,16),(47,16),(51,20),(51,30),(47,34),(17,34),(13,30)],'#303238','#6b7779')
  rect((19,21,45,28),'#a42c43');rect((20,22,44,26),visor);rect((21,22,43,23),'#ff8792')
  rect((10,22,12,30),'#adbab5');rect((52,22,54,30),'#adbab5')
  poly([(19,36),(45,36),(43,41),(21,41)],'#b8c5bf')
  rect((25,37,38,38),'#e5eae2');ln([(32,41),(32,45)],'#a0ada8')
 elif name=='op':
  poly([(4,19),(13,11),(23,6),(31,0),(40,6),(52,13),(60,20),(51,24),(13,24)],'#bd965f','#60452f')
  poly([(8,18),(30,3),(25,13),(13,20)],'#e6c284')
  poly([(32,4),(53,17),(55,21),(40,18)],'#977044')
  ln([(8,21),(28,23),(52,21)],'#f3d28c',2)
  ln([(17,27),(24,26)],'#b7a58d',2);ln([(39,26),(46,27)],'#b7a58d',2)
  rect((20,29,23,33),'#35333a');rect((40,29,43,33),'#35333a')
  rect((21,29,21,30),'#f0e5cd');rect((41,29,41,30),'#f0e5cd')
  poly([(15,34),(23,32),(32,36),(41,32),(49,35),(44,43),(38,49),(32,53),(25,49),(19,42)],'#e7dfcb','#a99983')
  ln([(19,37),(25,39),(31,37)],'#fff2d6',2);ln([(29,43),(32,48),(35,44)],'#b9aa92')
 else:
  poly([(12,20),(13,12),(19,6),(26,4),(37,2),(47,6),(53,13),(53,21),(46,18),(39,12),(32,17),(26,12),(19,20)],hair,outline)
  ln([(17,13),(24,7),(31,7)],shade(hair,25),2)
  ln([(36,5),(44,8),(49,13)],shade(hair,19),2)
  poly([(14,21),(18,18),(46,18),(50,21),(50,30),(46,33),(18,33),(14,30)],'#29363d','#506065')
  rect((19,22,45,28),shade(visor,-40));rect((20,22,44,26),visor);ln([(21,22),(42,22)],shade(visor,45))
  rect((17,35,22,36),'#c68c79');rect((42,35,47,36),'#c68c79')
  ln([(28,38),(35,38)],'#8c5f50',2)
 if name=='op':
  # Every opaque pixel above the face must belong to the hat palette.
  hat_colors={rgb(c) for c in ['#bd965f','#60452f','#e6c284','#977044','#f3d28c']}
  for yy in range(23):
   for xx in range(im.width):
    p=im.getpixel((xx,yy));assert p[3]==0 or p[:3] in hat_colors, (xx,yy,p)
 im.save(A/(name+'.png'))
icon=Image.new('RGB',(1024,1024),'#314437');d=ImageDraw.Draw(icon);d.rounded_rectangle((90,90,934,934),radius=135,fill='#b99c6e',outline='#e8d4a1',width=18);ico=Image.open(A/'saelis.png').resize((576,774),Image.Resampling.NEAREST);icon.paste(ico,(224,125),ico);icon.save(A/'AppIcon.png')
(A/'scenery.json').write_text(json.dumps(manifest,indent=2))
for name,x,y in [('director',5,8),('op',3,4),('saelis',7,8),('form',10,4)]:
 im=Image.new('RGBA',(W,H));a=Image.open(A/(name+'.png'));px,py=iso(x,y);im.alpha_composite(a,(round(px-a.width/2),round(py-a.height+4)));layers.append((x+y,im))
base=Image.new('RGBA',(W,H),'#302e29');base.alpha_composite(ground)
for _,im in sorted(layers,key=lambda x:x[0]):base.alpha_composite(im)
base.crop((125,0,975,690)).convert('RGB').save(A/'preview.jpg',quality=94)

# Art contract: names and actor dimensions remain compatible with native scene.
for name in spec:
 with Image.open(A/(name+'.png')) as actor:
  assert actor.size == (64,86) and actor.mode == 'RGBA' and actor.getbbox()
assert {m['name'] for m in manifest} == {'forge','archive','kiosk','tree1','tree2','tree3','tree4','lamp'}
assert all(Image.open(A/(m['name']+'.png')).getbbox() for m in manifest)
print('PASS: actor dimensions, scenery manifest, nonempty original artwork')

assert len(entrances)==3
for name,h,w in entrances:print(f'PASS: {name} clear opening {h}px x {w:.1f}px vs 86px actor')
print('PASS: OP hat-only silhouette above face')
