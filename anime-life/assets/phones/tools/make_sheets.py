# Render preview sheets (software renderer, not Godot): python3 make_sheets.py OUT_DIR [BEFORE_TOOLS_DIR]
# With BEFORE_TOOLS_DIR (a folder holding the previous gen_phones.py + ui2.py) it also writes before/after sheets.
import sys, os, math, importlib.util
from PIL import Image, ImageDraw, ImageFont
import gen_phones as G
OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True)
ROUND="round 4"
F=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",17)
FS=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",24)
BG=(236,232,246)
def build(mod,i,row):
    br,nm,ty,pr,scr,body,dim,form,ex,th=row
    return mod.phone(dict(name=nm,screen=scr,body=body,dim=dim,form=form,**ex))
phones=[build(G,i,r) for i,r in enumerate(G.P,1)]
def cell(m,label,yaw,pitch,size=370,tmp='/tmp/_c.png',tag=None):
    m.render(tmp,yaw=yaw,pitch=pitch,size=size); im=Image.open(tmp).convert('RGB')
    c=Image.new('RGB',(size+30,size+30),BG); c.paste(im,(15,0)); d=ImageDraw.Draw(c)
    d.text(((size+30)//2,size+12),label,font=F,fill=(60,50,80),anchor='mm')
    if tag: d.text((8,8),tag,font=F,fill=(170,40,60))
    return c
def sheet(path,items,cols=5,title=None):
    cw,ch=items[0].size; rows=(len(items)+cols-1)//cols; top=44 if title else 0
    S=Image.new('RGB',(cw*cols,ch*rows+top),BG)
    for k,c in enumerate(items): S.paste(c,((k%cols)*cw,top+(k//cols)*ch))
    if title: ImageDraw.Draw(S).text((14,22),title,font=FS,fill=(40,30,70),anchor='lm')
    S.save(path)
for name,yaw in(('models_front',32),('models_back',155)):
    sheet(f"{OUT}/{name}.png",[cell(m,f"{i:02d} {G.P[i-1][1]} ({m.tris()})",yaw,16,size=370) for i,m in enumerate(phones,1)],title=f"Phones {ROUND}: {name.split('_')[1]} view (software render, tris in brackets)")
# fold / flip / slide poses. weights follow glTF blend shapes; X_arc = 4*t*(1-t)
def W(**k): return k
def foldw(a,arc=True):
    # a in degrees 0..180
    if a<=90: t=a/90; d={'fold_half':t}; 
    else: t=(a-90)/90; d={'fold_half':1,'fold_closed':t}
    if arc:
        if a<=90: d['fold_half_arc']=4*t*(1-t)
        else: d['fold_closed_arc']=4*t*(1-t)
    return d
cells=[]
for i in (6,7,19):
    m=phones[i-1]; nm=G.P[i-1][1]
    seq=[('open',0,True),('45 lin (old)',45,False),('45 arc',45,True),('90',90,True),('135 lin (old)',135,False),('135 arc',135,True),('closed',180,True)]
    for lab,a,arc in seq: cells.append(cell(m.at(foldw(a,arc)),f"{i:02d} {nm[:12]}: {lab}",32,16,size=300))
    cells.append(Image.new('RGB',cells[-1].size,BG))
m=phones[16]; nm=G.P[16][1]
for lab,t in(('open',0),('50%',0.5),('closed',1)): cells.append(cell(m.at({'slide_closed':t}),f"17 {nm}: {lab}",32,16,size=300))
sheet(f"{OUT}/models_poses.png",cells,cols=4,title=f"Fold / flip / slide poses {ROUND}: mid values with and without the arc corrective")
# close-ups round 4: camera phone, landscape gaming, flip back, keypad back
cl=[]
for i,views in((13,((32,16,'front'),(155,14,'back'),(200,-10,'back low'))),(9,((0,0,'front flat'),(32,16,'front'),(155,14,'back'))),(7,((155,14,'back'),(200,-10,'back low'))),(11,((155,14,'back'),(32,16,'front')))):
    for yaw,pit,lab in views: cl.append(cell(phones[i-1],f"{i:02d} {G.P[i-1][1]} {lab}",yaw,pit,size=330))
sheet(f"{OUT}/models_closeups.png",cl,cols=3,title=f"Close-ups {ROUND}")
# before / after
if len(sys.argv)>2:
    d=os.path.abspath(sys.argv[2]); sys.path.insert(0,d)
    spec=importlib.util.spec_from_file_location('gen_before',d+'/gen_phones.py'); B=importlib.util.module_from_spec(spec); spec.loader.exec_module(B)
    old=[build(B,i,r) for i,r in enumerate(B.P,1)]
    for view,yaw in(('front',32),('back',155)):
        for part,rng in(('01-10',range(0,10)),('11-20',range(10,20))):
            items=[]
            for k in rng:
                items.append(cell(old[k],f"{k+1:02d} {G.P[k][1]} BEFORE ({old[k].tris()})",yaw,16,size=300))
                items.append(cell(phones[k],f"{k+1:02d} AFTER {ROUND} ({phones[k].tris()})",yaw,16,size=300))
            sheet(f"{OUT}/before_after_{view}_{part}.png",items,cols=4,title=f"Phones {view}, {part}: before vs after {ROUND}")
print('ok',[m.tris() for m in phones])
