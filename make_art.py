from PIL import Image,ImageDraw,ImageFont
import random,math,json,os,re
from pathlib import Path
random.seed(2077); A=Path(__file__).parent/'Assets'; A.mkdir(exist_ok=True)
W,H=1100,840; O=(550,275)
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
  if y in (5,6,7): c=random.choice(['2e3036','36353a','3c3738','33333a'])
  elif y in (4,8) or (x>=4 and y>=9 and x<=8): c=random.choice(['ab8a69','bd9b76','987b60','bfa481'])
  else:c=random.choice(['645c3d','776744','69613e','80724a'])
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
def building(name,x0,x1,y0,y1,height,wall,side,roof,sign,depth=1.0):
 im=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(im)
 a,b,c,e=x0-.48,x1+.48,y0-.48,y1+.48
 def plane(x,y,z=0):return iso(x,y if depth==1.0 else e+(y-e)*depth,z)
 side_rows=range(y0,y1+1) if depth==1.0 or name=='kiosk' else [(c+e)/2]
 def face(pts,col,g=7):paint(im,pts,col,g)
 def front(l,r,z,h,col,g=6):face([plane(l,e,z),plane(r,e,z),plane(r,e,z+h),plane(l,e,z+h)],col,g)
 def flank(l,r,z,h,col,g=6):face([plane(b,l,z),plane(b,r,z),plane(b,r,z+h),plane(b,l,z+h)],col,g)
 front(a,b,0,height,wall,9);flank(c,e,0,height,side,9)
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
   front(x-.25,x+.25,39,57,'3d3535')
   front(x-.21,x+.21,41,13,'cf8b46')
   line(im,plane(x,e,39),plane(x,e,96),'#c9b089',2)
   line(im,plane(x-.25,e,68),plane(x+.25,e,68),'#c9b089',1)
   front(x-.36,x+.36,32,3,'dec49a')
 for y in side_rows:
  flank(y-.30,y+.30,35,65,'544b43')
  flank(y-.23,y+.23,39,57,'4c3d35')
  flank(y-.19,y+.19,41,13,'d28b48')
  line(im,plane(b,y,39),plane(b,y,96),'#ad9775',2)
  line(im,plane(b,y-.23,68),plane(b,y+.23,68),'#ad9775',1)
  flank(y-.34,y+.34,32,3,'b19a7c')
 # Upper story begins above the human-scale entry.
 for z in range(143,height-24,34):
  front(a,b,z-5,3,'d4b995');flank(c,e,z-5,3,'98816a')
  for x in range(x0,x1+1):
   front(x-.32,x+.32,z,23,'645749')
   front(x-.25,x+.25,z+3,17,'34383c')
   front(x-.21,x+.21,z+4,5,'af8c5d' if (x+z//34)%3==0 else '5b7777')
   line(im,plane(x,e,z+3),plane(x,e,z+20),'#c9b089',2)
   line(im,plane(x-.25,e,z+11),plane(x+.25,e,z+11),'#c9b089',1)
   front(x-.37,x+.37,z-2,3,'dec49a')
  for y in side_rows:
   flank(y-.28,y+.28,z,23,'544b43')
   flank(y-.21,y+.21,z+3,17,'3e3a37')
   flank(y-.18,y+.18,z+4,5,'bb783f')
   line(im,plane(b,y,z+3),plane(b,y,z+20),'#ad9775',1)
   flank(y-.32,y+.32,z-2,3,'b19a7c')
 # Each building has a distinctive silhouette and street-level identity.
 if name=='forge':
  rise=32 if depth==1.0 else 23; ridge=(c+e)/2
  face([plane(a,c,height),plane(b,c,height),plane(b,ridge,height+rise),plane(a,ridge,height+rise)],'745043',9)
  face([plane(a,ridge,height+rise),plane(b,ridge,height+rise),plane(b,e,height),plane(a,e,height)],'a25c40',10)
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
  face([plane(a,c,height),plane(b,c,height),plane(b,e,height),plane(a,e,height)],'385c61',7)
  front(a,b,height-5,7,'bba77f');flank(c,e,height-5,7,'857b62')
  for x in range(x0,x1+1):
   front(x-.25,x+.25,height+2,6,'d0bc93')
  # Raised reading-room lantern, inside the existing footprint.
  l,r=mid-.85,mid+.85;u,v=(c+e)/2-.6,(c+e)/2+.6
  face([plane(l,v,height),plane(r,v,height),plane(r,v,height+19),plane(l,v,height+19)],'c8b58c')
  face([plane(r,u,height),plane(r,v,height),plane(r,v,height+19),plane(r,u,height+19)],'9e9173')
  for x in [mid-.52,mid,mid+.52]:
   face([plane(x-.15,v,height+3),plane(x+.15,v,height+3),plane(x+.15,v,height+15),plane(x-.15,v,height+15)],'c98849')
  peak=plane(mid,(u+v)/2,height+(39 if depth==1.0 else 31))
  face([plane(l,u,height+19),plane(r,u,height+19),peak],'4d6763')
  face([plane(r,u,height+19),plane(r,v,height+19),peak],'3d5855')
  face([plane(r,v,height+19),plane(l,v,height+19),peak],'668c79')
  px,py=peak;d.line((px,py,px,py-10),fill='#dcc08b',width=2)
 else:
  ridge=(c+e)/2;rise=20 if depth==1.0 else 11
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
 front(mid-DOOR_HALF_WIDTH,mid+DOOR_HALF_WIDTH,1,DOOR_CLEAR_HEIGHT,'403332')
 front(mid-.70,mid+.70,48,55,'554039')
 front(mid-.67,mid+.67,51,49,'3a3437')
 for x in [mid-.36,mid,mid+.36]:
  line(im,plane(x,e,48),plane(x,e,103),'#bba07a',2)
 line(im,plane(mid-.70,e,77),plane(mid+.70,e,77),'#bba07a',2)
 line(im,plane(mid,e,3),plane(mid,e,110),'#c4a376',2)
 for x in [mid-.10,mid+.10]:
  px,py=plane(x,e,42);d.rectangle((px-1,py-2,px+1,py+2),fill='#e8c980')
 front(mid-.88,mid+.88,111,5,'dcc199')
 front(mid-.56,mid+.56,113,2,'ffce87')
 front(mid-.86,mid+.86,0,2,'b6a186')
 if name!='kiosk':
  for x in [mid-1.12,mid+1.12]:
   px,py=plane(x,e,72)
   d.rectangle((px-4,py-10,px+4,py+9),fill='#483128')
   d.rectangle((px-2,py-7,px+2,py+6),fill='#f1bc69')
   d.rectangle((px-1,py-5,px+1,py+4),fill='#ffe2a6')
  # Restrained, original four-point emblems.
  for x in [mid-1.48,mid+1.48]:
   px,py=plane(x,e,72)
   d.polygon([(px,py-10),(px+2,py-2),(px+8,py),(px+2,py+2),(px,py+10),(px-2,py+2),(px-8,py),(px-2,py-2)],fill='#dfad63')
  bottom=plane(mid,e,1);top=plane(mid,e,1+DOOR_CLEAR_HEIGHT)
  assert abs(bottom[1]-top[1])==DOOR_CLEAR_HEIGHT
  assert 0<=top[1]<bottom[1]<H
  entrances.append((name,DOOR_CLEAR_HEIGHT,DOOR_HALF_WIDTH*2*44))
  sx,sy=plane(mid,e,134)
  box=d.textbbox((0,0),sign,font=font(14));tw=box[2]-box[0]
  d.rounded_rectangle((sx-tw/2-7,sy-11,sx+tw/2+7,sy+11),radius=2,fill='#322b2c',outline='#b48c60',width=2)
  d.text((sx,sy),sign,anchor='mm',font=font(14),fill='#f8d8a3')
  px,py=plane(mid,e,157)
  d.polygon([(px,py-10),(px+2,py-2),(px+8,py),(px+2,py+2),(px,py+10),(px-2,py+2),(px-8,py),(px-2,py-2)],fill='#f3c277')
 else:
  # Preserve the original random stream so all later scenery is unchanged.
  original=im.copy()
  previous_random=random.getstate()
  # Stand is open to the street: no merchandise behind a building window.
  # Paint over the generic facade with a recessed-looking dark shop backing.
  front(a+.06,b-.06,2,124,'44322b',5)
  front(a+.14,mid+.13,5,94,'2c2929',4)
  front(mid+.18,b-.10,5,94,'2c3536',4)
  front(a+.11,b-.09,5,5,'765239')
  for j in range(8):
   l=a+(b-a)*j/8;r=a+(b-a)*(j+1)/8
   face([plane(l,e,126),plane(r,e,126),plane(r,e+.18,118),plane(l,e+.18,118)],'ad5238' if j%2 else 'e8bb82',3)
  front(a+.13,b-.13,108,3,'f5bb6d')
  # Two sloping chip display shelves, each with four original colorful packets.
  bags=['c24c31','d68a36','e1b34e','4e8992','bc6039','d1a43c','db7936','668d9d']
  for row,z in enumerate([23,62]):
   for j in range(4):
    l=a+.20+j*.235;r=l+.20
    front(l,r,z,24,bags[row*4+j],3)
    front(l+.025,r-.025,z+3,2,'efd49a',2)
    front(l+.04,r-.04,z+10,7,'f1d59b',2)
    front(l+.07,r-.07,z+12,3,'a96338',1)
   front(a+.10,mid+.13,z-4,4,'ad7b4c')
  # Separate chilled soda display: two rows of bottles/cans, clearly visible.
  for row,z in enumerate([20,59]):
   for j,col in enumerate(['4e9da5','b84b38','8aab75']):
    l=mid+.23+j*.205;r=l+.15
    front(l,r,z,23,col,3)
    front(l+.035,r-.035,z+23,3,'d8c9ac',1)
    front(l+.015,r-.015,z+8,7,'e7cfab',2)
    front(l+.02,r-.02,z+2,2,'61777a',1)
   front(mid+.17,b-.08,z-4,3,'b28c60')
  poster=Image.new('RGBA',(70,100),'#552b2b');q=ImageDraw.Draw(poster)
  q.rectangle((1,1,68,98),outline='#d5a568',width=2)
  for k in range(12):
   angle=k*math.tau/12
   q.polygon([(35,60),(35+math.cos(angle)*100,60+math.sin(angle)*100),(35+math.cos(angle+.14)*100,60+math.sin(angle+.14)*100)],fill='#7f3e32')
  q.rectangle((2,2,67,97),outline='#d5a568',width=2)
  q.text((35,17),'YUM!',font=font(18),anchor='mm',fill='#ffe0a2',stroke_width=1,stroke_fill='#57302a')
  for j in range(5):
   q.ellipse((12+j*4,40-(j%2)*5,23+j*4,54-(j%2)*5),fill='#e7a443',outline='#a96230')
  q.polygon([(12,49),(38,49),(34,80),(16,80)],fill='#bd4b37',outline='#edbb76')
  for x in [19,27,34]:q.line((x,52,x-1,77),fill='#f1c278',width=2)
  q.rounded_rectangle((43,46,59,81),radius=4,fill='#bd513b',outline='#ebc395',width=2)
  q.ellipse((43,45,59,51),fill='#ded2b8',outline='#6f5440')
  q.polygon([(45,66),(57,58),(57,67),(45,75)],fill='#f5d295')
  for j in range(6):q.rectangle((8+j*10,88,12+j*10,91),fill='#d9a56a')
  # Side-wall y advances leftward and downward, so use reversed world y.
  py0,py1=c+.19,e-.19
  left=plane(b,py1,105);right=plane(b,py0,105)
  # Rasterize the poster with nearest-neighbor columns, no perspective drift.
  for j in range(poster.width):
   t=j/(poster.width-1); yy=py1+(py0-py1)*t
   px,py=plane(b,yy,105)
   col=poster.crop((j,0,j+1,100)).resize((2,86),Image.Resampling.NEAREST)
   im.alpha_composite(col,(round(px),round(py)))
  px,py=plane(b,(py0+py1)/2,110)
  d.line((px-13,py+6,px+13,py-6),fill='#ffce83',width=3)
  after_legacy=random.getstate()
  im=original;d=ImageDraw.Draw(im);random.setstate(previous_random)
  # Front (screen-left) is the advertisement. Side (screen-right) is the shop.
  front(a+.06,b-.06,2,124,'44322b',5)
  front(a+.12,b-.12,8,111,'322c2b',4)
  flank(c+.06,e-.06,2,124,'44322b',5)
  flank(c+.12,e-.12,6,102,'302a29',4)
  # Poster is attached to the LEFT face, correctly sheared along increasing x.
  lo,hi=a+.18,b-.18
  for j in range(poster.width):
   xx=lo+(hi-lo)*j/(poster.width-1)
   px,py=plane(xx,e,112)
   col=poster.crop((j,0,j+1,100)).resize((2,100),Image.Resampling.NEAREST)
   im.alpha_composite(col,(round(px),round(py)))
  px,py=plane(mid,e,118)
  line(im,plane(mid-.30,e,118),plane(mid+.30,e,118),'#ffce83',3)
  # A projecting awning on the RIGHT face only.
  for j in range(8):
   l=c+(e-c)*j/8;r=c+(e-c)*(j+1)/8
   face([plane(b,l,126),plane(b,r,126),plane(b+.18,r,118),plane(b+.18,l,118)],'ad5238' if j%2 else 'e8bb82',3)
  flank(c+.13,e-.13,109,3,'f5bb6d')
  # Open, projecting shelves; upper chips and lower chilled sodas.
  bags=['c24c31','d68a36','e1b34e','4e8992','bc6039','d1a43c','db7936','668d9d']
  def rack(l,r,z,h,col,g=4):
   face([plane(b+.10,l,z),plane(b+.10,r,z),plane(b+.10,r,z+h),plane(b+.10,l,z+h)],col,g)
  for row,z in enumerate([62,88]):
   for j in range(4):
    l=c+.22+j*.40;r=l+.28
    rack(l,r,z,17,bags[row*4+j],3)
    rack(l+.025,r-.025,z+2,2,'efd49a',2)
    rack(l+.055,r-.055,z+7,5,'f1d59b',2)
   face([plane(b,c+.13,z-3),plane(b,e-.13,z-3),plane(b+.13,e-.13,z-3),plane(b+.13,c+.13,z-3)],'c09060',4)
   rack(c+.13,e-.13,z-5,3,'91633d')
  for row,z in enumerate([10,34]):
   for j,col in enumerate(['4e9da5','b84b38','8aab75','c16e36']):
    l=c+.24+j*.40;r=l+.20
    rack(l,r,z,16,col,3)
    rack(l+.04,r-.04,z+16,2,'d8c9ac',1)
    rack(l+.02,r-.02,z+6,5,'e7cfab',2)
   face([plane(b,c+.13,z-2),plane(b,e-.13,z-2),plane(b+.13,e-.13,z-2),plane(b+.13,c+.13,z-2)],'b28c60',3)
  rack(c+.12,e-.12,2,5,'765239')
  # Screen coordinates, not ambiguous world directions.
  poster_x=plane(mid,e,112)[0]
  rack_x=plane(b+.10,(c+e)/2,70)[0]
  assert poster_x < rack_x, (poster_x,rack_x)
  assert c+.22+3*.40+.28 < e
  random.setstate(after_legacy)
  print('PASS: YUM poster screen-left, open chips/soda rack screen-right')
 # Small ivy clusters are part of the building sprite, not new colliders.
 if name!='kiosk':
  for j in range(25):
   z=15+j*5.2;yy=e-.07-(j%3)*.075
   px,py=plane(b,yy,z)
   cc=['#743a2c','#a74e32','#c46c39','#935136'][j%4]
   d.polygon([(px-4,py),(px,py-4),(px+5,py-1),(px+1,py+4)],fill=cc)
 save_obj(im,name,mid,e)
# Cartridge landmarks: original front-gabled HQ and low hipped archive.
# Keep the exact door anchor and opening dimensions used by THRESHOLD.
def landmark(name,x0,x1,y0,y1,depth):
 im=Image.new('RGBA',(W,H));d=ImageDraw.Draw(im)
 a,b,c,e=x0-.48,x1+.48,y0-.48,y1+.48
 c=e-(e-c)*depth;mid=(a+b)/2
 # 6x6 room, exit at x=2 on a floor spanning -0.5..5.5.
 door=a+(b-a)*2.5/6
 assert abs((b-a)-(e-c))<1e-6,('non-square shell',name)
 assert abs((door-a)/(b-a)-2.5/6)<1e-6
 forge=name=='forge'; h=150 if forge else 156
 wall='cfb087' if forge else 'c8c9ac'
 side='a88766' if forge else '8eaa98'
 shadow='6c5341' if forge else '526a60'
 edge='76533d' if forge else '4f645a'
 roof='a95037' if forge else '407773'
 light='d78353' if forge else '69a397'
 dark='783c31' if forge else '2e5557'
 def p(x,y,z=0):return iso(x,y,z)
 def face(pts,col,g=3):paint(im,pts,col,g)
 def front(l,r,z,hh,col,g=3):face([p(l,e,z),p(r,e,z),p(r,e,z+hh),p(l,e,z+hh)],col,g)
 def flank(l,r,z,hh,col,g=3):face([p(b,l,z),p(b,r,z),p(b,r,z+hh),p(b,l,z+hh)],col,g)
 # Large areas of clean pixel color, with broad trim rather than tiny brick noise.
 front(a,b,0,h,wall);flank(c,e,0,h,side)
 front(a,b,0,9,shadow);flank(c,e,0,9,shadow)
 for x in (a,b-.13):front(x,x+.13,9,h-9,'e3c99c' if forge else 'dfdcc0',2)
 front(a,b,h-9,9,edge);flank(c,e,h-9,9,shadow)
 # One compact facade window beside the asymmetric room-aligned doorway.
 l=door+.94;r=b-.17
 assert r>l
 x=(l+r)/2
 front(l,r,32,71,edge)
 front(l+.05,r-.05,38,59,'344b51' if forge else '344e4b',2)
 front(l+.08,r-.08,39,18,'e6ae63',2)
 line(im,p(x,e,38),p(x,e,97),'#dcc399',2)
 line(im,p(l+.05,e,68),p(r-.05,e,68),'#dcc399',2)
 front(l-.04,r+.04,28,5,'e5cca0',2)
 # One discreet flank window, no upper-floor window repetition.
 y=(c+e)/2
 flank(y-.34,y+.34,36,66,shadow)
 flank(y-.26,y+.26,42,54,'384c48',2)
 flank(y-.22,y+.22,43,16,'c88e52',2)
 line(im,p(b,y,42),p(b,y,96),'#c5b795',2)
 flank(y-.39,y+.39,31,4,'b7a88a')
 # Door opening, aligned to the interior floorplan.
 front(door-.88,door+.88,0,115,edge)
 front(door-DOOR_HALF_WIDTH,door+DOOR_HALF_WIDTH,1,DOOR_CLEAR_HEIGHT,'3b3233')
 front(door-.68,door+.68,49,53,'4a5050',2)
 line(im,p(door,e,3),p(door,e,110),'#d3b78d',2)
 line(im,p(door-.68,e,76),p(door+.68,e,76),'#d3b78d',2)
 front(door-.90,door+.90,111,5,'e8cba1')
 front(door-.87,door+.87,0,3,'c7ae87')
 for x in (door-.10,door+.10):
  px,py=p(x,e,42);d.rectangle((px-1,py-2,px+1,py+2),fill='#f2d28e')
 # Roof silhouettes: front-facing gable versus low hipped archive cap.
 if forge:
  rise=36
  face([p(a,c,h),p(mid,c,h+rise),p(mid,e,h+rise),p(a,e,h)],light,3)
  face([p(mid,c,h+rise),p(b,c,h),p(b,e,h),p(mid,e,h+rise)],roof,4)
  face([p(a,e,h),p(mid,e,h+rise),p(b,e,h)],wall,2)
  line(im,p(a,e,h),p(mid,e,h+rise),'#713c31',7)
  line(im,p(mid,e,h+rise),p(b,e,h),'#713c31',7)
  line(im,p(a,e,h+2),p(mid,e,h+rise+2),'#e3a469',3)
  line(im,p(mid,e,h+rise+2),p(b,e,h+2),'#e3a469',3)
  for t in (.25,.5,.75):
   x=mid+(b-mid)*t;z=h+rise*(1-t)
   line(im,p(x,c,z),p(x,e,z),'#8b4938',2)
  # A single gable emblem gives the HQ a recognizable cartridge silhouette.
  px,py=p(mid,e,h+15)
  d.polygon([(px,py-8),(px+2,py-2),(px+7,py),(px+2,py+2),(px,py+8),(px-2,py+2),(px-7,py),(px-2,py-2)],fill='#c58d47')
 else:
  rise=23;u,v=c+.29,e-.29;l,r=a+.64,b-.64
  face([p(a,c,h),p(b,c,h),p(r,u,h+rise),p(l,u,h+rise)],dark)
  face([p(b,c,h),p(b,e,h),p(r,v,h+rise),p(r,u,h+rise)],roof)
  face([p(a,e,h),p(b,e,h),p(r,v,h+rise),p(l,v,h+rise)],light)
  face([p(a,c,h),p(a,e,h),p(l,v,h+rise),p(l,u,h+rise)],roof)
  face([p(l,u,h+rise),p(r,u,h+rise),p(r,v,h+rise),p(l,v,h+rise)],'568783',3)
  line(im,p(a,e,h),p(b,e,h),'#344f4c',5)
  line(im,p(b,e,h),p(b,c,h),'#344f4c',5)
  # Low, simple central skylight rather than a second-storey tower.
  l,r=mid-.48,mid+.48;u,v=(c+e)/2-.22,(c+e)/2+.22;z=h+rise
  face([p(l,v,z),p(r,v,z),p(r,v,z+10),p(l,v,z+10)],'e1c58d',2)
  face([p(r,u,z),p(r,v,z),p(r,v,z+10),p(r,u,z+10)],'9b926d',2)
  face([p(l,u,z+10),p(r,u,z+10),p(r,v,z+10),p(l,v,z+10)],'8ab3a1',2)
 # A mounted, perspective-correct lintel plaque, drawn after roof geometry.
 # The full label sits on the wall plane, not across the roof or corner.
 sign='ETHERTECH' if forge else 'SAFEHOUSE'
 pw,ph=96,20
 left,right=door-pw/88,door+pw/88
 top,bottom=139,139-ph
 assert a+.12 <= left < door < right <= b-.12,('plaque outside facade',name)
 assert 116+2 <= bottom < top <= h-9-2,('plaque overlaps lintel/eaves',name)
 plaque=Image.new('RGBA',(pw,ph),(0,0,0,0));pd=ImageDraw.Draw(plaque)
 pd.rectangle((0,0,pw-1,ph-1),fill='#55412e')
 pd.rectangle((1,1,pw-2,ph-3),fill='#342d29',outline='#d4b17a',width=1)
 pd.line((2,2,pw-3,2),fill='#f0cc91',width=1)
 pd.line((2,ph-2,pw-3,ph-2),fill='#846341',width=1)
 for fs in range(14,7,-1):
  pf=font(fs);bb=pd.textbbox((0,0),sign,font=pf)
  if bb[2]-bb[0]<=pw-10 and bb[3]-bb[1]<=ph-7:break
 assert bb[2]-bb[0]<=pw-10 and bb[3]-bb[1]<=ph-7
 pd.text(((pw-(bb[2]-bb[0]))/2-bb[0],(ph-2-(bb[3]-bb[1]))/2-bb[1]),sign,font=pf,fill='#ffe2b0')
 # x increases down-right along this facade at slope 1/2.
 mounted=plaque.transform((pw,ph+pw//2),Image.Transform.AFFINE,(1,0,0,-.5,1,0),resample=Image.Resampling.NEAREST)
 px,py=p(left,e,top)
 im.alpha_composite(mounted,(round(px),round(py)))
 print(f'PASS: {name} plaque follows facade, clear of door trim and roof; text fits at {fs}px')
 assert abs(p(door,e,1)[1]-p(door,e,111)[1])==DOOR_CLEAR_HEIGHT
 assert a<=door-DOOR_HALF_WIDTH and door+DOOR_HALF_WIDTH<=b
 assert abs(door-round(door))<=.5
 print(f'PASS: {name} square 6x6 scaled shell, door fraction 5/12, exterior door x={door:.4f}')
 assert h>=DOOR_CLEAR_HEIGHT+32
 entrances.append((name,DOOR_CLEAR_HEIGHT,DOOR_HALF_WIDTH*2*44))
 save_obj(im,name,mid,e)

# One geometry contract feeds both this renderer and the C++ collision grid.
layout={}
for row in (Path(__file__).parent/'Sources'/'WorldLayout.def').read_text().splitlines():
 if row.startswith('//') or not row.strip():continue
 m=re.fullmatch(r'LAYOUT\((\w+),(\d+),(\d+),(\d+),(\d+),(\d+)\)',row)
 assert m,row
 name=m[1]; assert name not in layout
 layout[name]=tuple(map(int,m.groups()[1:]))
assert set(layout)=={'forge','archive','kiosk'}
def cartridge_building(name,height,wall,side,roof,sign):
 x0,x1,y0,y1,pct=layout[name]
 assert 0<pct<=100
 # Preserve the R03.1 random stream for all non-building sprites.
 before=random.getstate()
 building(name,x0,x1+(name!='kiosk'),y0,y1,height,wall,side,roof,sign)
 after=random.getstate()
 manifest.pop();layers.pop()
 if name!='kiosk':entrances.pop()
 random.setstate(before)
 if name=='kiosk':building(name,x0,x1,y0,y1,144,wall,side,roof,sign,pct/100)
 else:landmark(name,x0,x1,y0,y1,pct/100)
 random.setstate(after)
 # Tile centres must agree with the fixed-point collision test.
 for y in range(12):
  visual=(y1+.48-(y1-y0+.96)*pct/100)<=y<=y1+.48
  grid=y<=y1 and (y1*100+48-y*100)*100 <= ((y1-y0)*100+96)*pct
  assert visual==grid,(name,y)
  if name!='kiosk':assert grid==(y0<=y<=y1),('square shell grid',name,y)
 print(f'PASS: {name} depth {pct}% with front anchor and matching tile centres')
cartridge_building('forge',174,'ba9872','90735c','6b4c3d','ETHERTECH')
cartridge_building('archive',204,'c3b08c','91806a','53625b','SAFEHOUSE')
cartridge_building('kiosk',156,'b48a65','9a7359','6b543c','')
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
base=Image.new('RGBA',(W,H),'#201b23');base.alpha_composite(ground)
for _,im in sorted(layers,key=lambda x:x[0]):base.alpha_composite(im)
base.crop((0,0,W,H)).convert('RGB').save(A/'preview.jpg',quality=94)

# Art contract: names and actor dimensions remain compatible with native scene.
for name in spec:
 with Image.open(A/(name+'.png')) as actor:
  assert actor.size == (64,86) and actor.mode == 'RGBA' and actor.getbbox()
assert {m['name'] for m in manifest} == {'forge','archive','kiosk','tree1','tree2','tree3','tree4','lamp'}
assert all(Image.open(A/(m['name']+'.png')).getbbox() for m in manifest)
print('PASS: actor dimensions, scenery manifest, nonempty original artwork')

assert len(entrances)==2
for name,h,w in entrances:print(f'PASS: {name} clear opening {h}px x {w:.1f}px vs 86px actor')
print('PASS: OP hat-only silhouette above face')

print('PASS: EtherTech, SafeHouse, open vending stand and YUM poster asset generation')
