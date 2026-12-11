# Screen-fit UI renders (round 4): every phone gets UI images at its real screen aspect.
# Landscape (gaming, business qwerty), small flip halves + flip cover screens, LCD keypads and the unfolded foldable
# get their own layouts; portrait phones reuse ui2 layouts at the exact aspect ratio.
import ui2
from ui2 import C, tile, glyph, status, NAMES, deco, frame, softkeys

def _prep(T,W,H,seed=1):
    ui2.set_size(W,H); c=C(T['bg1'],T['bg2']); deco(c,T,seed); return c

def land_home(T,path,W,H,cols,rows,ts,left=210,label=14,dock_tiles=True):
    c=_prep(T,W,H); tx=T['text']; status(c,T,T['carrier'])
    big=max(40,min(78,int(left*0.34)))
    c.text((24,H*0.12),"9:41",big,tx+(255,)); c.text((26,H*0.12+big*1.3),"Tue, Dec 1",max(14,int(big*0.28)),tx+(220,))
    py=H*0.12+big*1.3+34
    c.shape((24,py,24+112,py+32),'rr',fill=T['bar']+(170,),outline=T['border']+(220,),w=1.2,r=16); c.shape((31,py+7,45,py+25),'el',fill=T['accent']+(255,)); c.text((52,py+8),"22°C",15,tx+(255,))
    ax0,ay0,ax1,ay1=left,H*0.16 if H>300 else 40,W-18,H-(14 if H>300 else 10)
    pw=(ax1-ax0)/cols; ph=(ay1-ay0)/rows
    for k in range(cols*rows):
        x=ax0+(k%cols)*pw+(pw-ts)/2; y=ay0+(k//cols)*ph+(ph-ts-label-4)/2
        tile(c,x,y,ts,T['icon'],T,NAMES[k]); c.text((x+ts/2,y+ts+5),NAMES[k],label,tx+(235,),anchor='ma')
    if T.get('frame'): frame(c,T)
    c.save(path)

def land_lock(T,path,W,H,nn=3,hint="Press any button to unlock"):
    c=_prep(T,W,H,7); tx=T['text']; status(c,T,T['carrier'])
    big=min(150,int(H*0.27)); c.text((W*0.05,H*0.14),"9:41",big,tx+(255,))
    c.text((W*0.055,H*0.14+big*1.25),"Tuesday, December 1",max(14,int(H*0.04)),tx+(230,))
    c.shape((W*0.055,H*0.14+big*1.25+int(H*0.07),W*0.055+90,H*0.14+big*1.25+int(H*0.07)+5),'rr',fill=T['border']+(255,),r=2)
    nh=min(84,(H*0.78)/nn-14); x0=W*0.5; ys=H*0.14
    items=[("Msgs","Akari","See you at the shop at 6!"),("Bank","Balance alert","Your account was credited"),("Train","Line 4","On time, platform 2")]
    for i,(g,t,m) in enumerate(items[:nn]):
        y=ys+i*(nh+14); c.shape((x0,y,W-24,y+nh),'rr',fill=T['bar']+(215,),outline=T['border']+(200,),w=1.2,r=18 if T['icon'] not in('square','pixel') else 4)
        ts=nh*0.62; tile(c,x0+12,y+(nh-ts)/2,ts,T['icon'],T,g,glow=False,shadow=False)
        c.text((x0+12+ts+14,y+nh*0.16),t,max(13,int(nh*0.24)),tx+(255,)); c.text((x0+12+ts+14,y+nh*0.54),m,max(11,int(nh*0.19)),tx+(190,))
    c.text((W*0.05,H-34),hint,max(13,int(H*0.035)),tx+(210,))
    if T.get('frame'): frame(c,T)
    c.save(path)

def lcd_home(T,path,W,H):
    c=_prep(T,W,H); tx=T['text']; status(c,T,T['carrier']); c.text((W-18,40),"Tue, Dec 1",15,tx+(220,),anchor='ra')
    top=70; bar=54; n=int((H-top-bar-6)/50)
    for i in range(n):
        y=top+i*50; sel=(i==0)
        c.shape((10,y,W-10,y+46),'rr',fill=(tx+(255,)) if sel else T['bar']+(150,),outline=T['border']+(200,),w=1.2,r=3)
        col=T['bg1'] if sel else tx
        tile(c,16,y+4,38,T['icon'],T,NAMES[i],glow=False,shadow=False); c.text((66,y+9),NAMES[i],22,col+(255,)); c.line([(W-30,y+15),(W-22,y+23),(W-30,y+31)],col+(255,),2.5)
    softkeys(c,T,"Menu","Back"); c.save(path)

def lcd_lock(T,path,W,H):
    c=_prep(T,W,H,7); tx=T['text']; status(c,T,T['carrier'])
    c.text((W/2,52),"9:41",84,tx+(255,),anchor='ma'); c.text((W/2,160),"Tuesday, December 1",17,tx+(230,),anchor='ma')
    y=200; c.shape((12,y,W-12,y+62),'rr',fill=T['bar']+(215,),outline=T['border']+(220,),w=1.4,r=3)
    tile(c,20,y+8,46,T['icon'],T,"Msgs",glow=False,shadow=False); c.text((78,y+8),"Akari",20,tx+(255,)); c.text((78,y+34),"See you at 6!",15,tx+(200,))
    c.text((W/2,H-110),"Press any key",16,tx+(220,),anchor='ma'); softkeys(c,T,"Unlock","SOS"); c.save(path)

def cover(T,path,W=290,H=270):
    c=_prep(T,W,H,3); tx=T['text']
    c.text((W/2,18),"9:41",78,tx+(255,),anchor='ma'); c.text((W/2,112),"Tue, Dec 1",20,tx+(225,),anchor='ma')
    for i,g in enumerate(("Msgs","Mail","Music")):
        tile(c,34+i*82,150,60,T['icon'],T,g,glow=False,shadow=False)
    c.shape((W-52,148,W-28,172),'el',fill=T['accent']+(255,)); c.text((W-40,150),"2",16,T['bg1']+(255,),anchor='ma')
    c.shape((6,6,W-6,H-6),'rr',outline=T['border']+(200,),w=1.4,r=16); c.save(path)

def portrait(T,path_home,path_lock,W,H,n=None,nn=None):
    T=dict(T)
    if n: T['n']=n
    if nn: T['nn']=nn
    ui2.set_size(W,H); ui2.home({},T,path_home); ui2.set_size(W,H); ui2.lock({},T,path_lock)

def render(p,T,out,pid,scr):
    """p: phone dict, T: theme, scr: list from gen_phones.screens(p). Writes images, returns screen metadata list."""
    import os
    kind=p['form']; meta=[]
    def px(sid,w_mm,h_mm,W=None,H=None):
        if W is None: W=540
        if H is None: H=round(W*h_mm/w_mm)
        return W,H
    base=f"{out}/{pid}"
    for s in scr:
        sid=s['id']; w,h=s['w'],s['h']; m=dict(id=sid,part=s['part'],size_mm=[round(w*1000,1),round(h*1000,1)],aspect=round(w/h,3))
        if kind=='book':
            W,H=830,round(830*h/w)
            T2=dict(T); ui2.set_size(W,H); ui2.home(p,T2,base+"_ui.png"); ui2.set_size(W,H); ui2.lock(p,T2,base+"_lock.png")
            m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png",note="UI spans both panes of the unfolded screen (fold crease in the middle); split it at the centre for the two panes")
        elif kind=='flip' and sid=='cover':
            cover(T,base+"_cover.png",290,round(290*h/w)); m.update(ui_px=[290,round(290*h/w)],ui_home=f"res://assets/phones/ui/{pid}_cover.png",note="small back screen, shown when the phone is closed")
        elif kind=='flip':
            W,H=560,round(560*h/w)
            if sid=='lower':
                land_home(T,base+"_ui.png",W,H,3,2,62,left=190,label=12); land_lock(T,base+"_lock.png",W,H,nn=2,hint="Open the phone to unlock")
                m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png")
            else:
                land_lock(T,base+"_upper.png",W,H,nn=2,hint=""); m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_upper.png",note="upper (info) screen, only on models with two live screens")
        elif kind=='gaming':
            W=889; H=round(W*h/w); land_home(T,base+"_ui.png",W,H,4,3,92,left=250,label=15); land_lock(T,base+"_lock.png",W,H,nn=3)
            m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png")
        elif kind=='qwerty':
            W=600; H=round(W*h/w); land_home(T,base+"_ui.png",W,H,3,2,74,left=196,label=14); land_lock(T,base+"_lock.png",W,H,nn=2,hint="Press any key to unlock")
            m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png")
        elif kind=='keypad':
            W=440 if w/h<1.18 else 480; H=round(W*h/w); lcd_home(T,base+"_ui.png",W,H); lcd_lock(T,base+"_lock.png",W,H)
            m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png")
        else:
            W=540; H=round(W*h/w)
            sl=(kind=='slider')
            portrait(T,base+"_ui.png",base+"_lock.png",W,H,n=4 if sl else None,nn=2 if sl else None)
            m.update(ui_px=[W,H],ui_home=f"res://assets/phones/ui/{pid}_ui.png",ui_lock=f"res://assets/phones/ui/{pid}_lock.png")
        meta.append(m)
    return meta
