# UI fit sheet: python3 make_ui_sheet.py OUT.png NEW_UI_DIR OLD_UI_DIR [CATALOG.json]
# BEFORE = the old 540x1170 image stretched onto the real screen aspect (what a UV-mapped screen shows), AFTER = the round 4 image.
import sys, json
from PIL import Image, ImageDraw, ImageFont
out,new,old=sys.argv[1:4]; cat=json.load(open(sys.argv[4] if len(sys.argv)>4 else '../../../data/phones_catalog.json'))['phones']
F=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",15); FS=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",22)
BG=(236,232,246); BOX=(330,360)
def fit(im):
    s=min(BOX[0]/im.width,BOX[1]/im.height); return im.resize((max(1,int(im.width*s)),max(1,int(im.height*s))),Image.LANCZOS)
cells=[]
ids=[c['id'] for c in cat]
for c in cat:
    pid=c['id']; sc=c['screens'][0]; w,h=sc['size_mm']
    o=Image.open(f"{old}/{pid}_ui.png").convert('RGB'); o=o.resize((540,round(540*h/w)),Image.LANCZOS)   # stretched to the real screen aspect
    n=Image.open(f"{new}/{pid}_ui.png").convert('RGB')
    cell=Image.new('RGB',(BOX[0]*2+30,BOX[1]+50),BG); d=ImageDraw.Draw(cell)
    for k,(im,lab) in enumerate(((o,'BEFORE (stretched to screen)'),(n,'AFTER round 4'))):
        f=fit(im); cell.paste(f,(10+k*(BOX[0]+10)+(BOX[0]-f.width)//2,26+(BOX[1]-f.height)//2)); d.text((10+k*(BOX[0]+10)+BOX[0]//2,12),lab,font=F,fill=(170,40,60) if k==0 else (30,110,60),anchor='mm')
    d.text((cell.width//2,BOX[1]+38),f"{pid[-2:]} {c['name']}  screen {w}x{h} mm  ui {n.width}x{n.height}",font=F,fill=(60,50,80),anchor='mm')
    cells.append(cell)
def save(path,cs,cols=3,title=''):
    cw,ch=cs[0].size; rows=(len(cs)+cols-1)//cols; S=Image.new('RGB',(cw*cols,ch*rows+40),BG); ImageDraw.Draw(S).text((12,20),title,font=FS,fill=(40,30,70),anchor='lm')
    for k,c in enumerate(cs): S.paste(c,((k%cols)*cw,40+(k//cols)*ch))
    S.save(path)
save(out.replace('.png','_01-10.png'),cells[:10],title='UI vs real screen aspect, round 4 (phones 01-10)')
save(out.replace('.png','_11-20.png'),cells[10:],title='UI vs real screen aspect, round 4 (phones 11-20)')
# contact sheets of all home / lock screens at their real aspect
import os
def contact(name,suffix,title):
    cs=[]
    for c in cat:
        pid=c['id']; sc=c['screens'][0]
        im=Image.open(f"{new}/{pid}_{suffix}.png").convert('RGB'); f=fit(im)
        cell=Image.new('RGB',(BOX[0]+10,BOX[1]+34),BG); cell.paste(f,((cell.width-f.width)//2,2+(BOX[1]-f.height)//2))
        ImageDraw.Draw(cell).text((cell.width//2,BOX[1]+20),f"{pid[-2:]} {c['name']} {im.width}x{im.height}",font=F,fill=(60,50,80),anchor='mm'); cs.append(cell)
    save(os.path.join(os.path.dirname(out),name),cs,cols=5,title=title)
contact('ui_home_sheet.png','ui','Home screens, round 4 (each at its real screen aspect)')
contact('ui_lock_sheet.png','lock','Lock screens, round 4 (each at its real screen aspect)')
