# Render preview sheets (software renderer, not Godot): python3 make_sheets.py OUT_DIR
import sys, os, math
from PIL import Image, ImageDraw, ImageFont
import gen_phones as G
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
F=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",17)
BG=(236,232,246)
def build(i,row):
    br,nm,ty,pr,scr,body,dim,form,ex,th=row
    p=dict(name=nm,screen=scr,body=body,dim=dim,form=form,**ex); return G.phone(p)
phones=[build(i,r) for i,r in enumerate(G.P,1)]
def cell(m,label,yaw,pitch,fns=(),size=370,tmp='/tmp/_c.png'):
    mm=m.posed(list(fns)) if fns else m
    mm.render(tmp,yaw=yaw,pitch=pitch,size=size); im=Image.open(tmp).convert('RGB')
    c=Image.new('RGB',(400,400),BG); c.paste(im,(15,0)); d=ImageDraw.Draw(c)
    d.text((200,380),label,font=F,fill=(60,50,80),anchor='mm'); return c
def sheet(path,items,cols=5):
    rows=(len(items)+cols-1)//cols; S=Image.new('RGB',(400*cols,400*rows),BG)
    for k,c in enumerate(items): S.paste(c,((k%cols)*400,(k//cols)*400))
    S.save(path)
for name,yaw in(('models_front',32),('models_back',155)):
    sheet(f"{OUT}/{name}.png",[cell(m,f"{i:02d} {G.P[i-1][1]} ({m.tris()})",yaw,16) for i,m in enumerate(phones,1)])
# fold/slide poses (morph fns are absolute poses from the base mesh: morph[0] = 90deg / slid closed, morph[1] = 180deg)
cells=[]
for i in (6,7,19,17):
    m=phones[i-1]; nm=G.P[i-1][1]
    poses=[('open',[]),('closed',[m.morph[0][2]])] if i==17 else [('open',[]),('half',[m.morph[0][2]]),('closed',[m.morph[1][2]])]
    for lab,fns in poses: cells.append(cell(m,f"{i:02d} {nm}: {lab}",32,16,fns))
sheet(f"{OUT}/models_poses.png",cells,cols=3)
# camera phone detail
m=phones[12]
sheet(f"{OUT}/model_13_camera_detail.png",[cell(m,"front",32,16,size=370),cell(m,"back",155,14),cell(m,"back low angle",200,-10),cell(m,"side/grip",90,8)],cols=2)
print('ok',[m.tris() for m in phones])
