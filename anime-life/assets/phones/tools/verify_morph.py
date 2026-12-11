# Mid-value quality of the fold morphs: python3 verify_morph.py
# Max vertex error (mm) of the glTF blend (linear, and with the *_arc corrective) against an exact rotation by the same angle.
import sys; sys.argv=['x','/tmp']
import gen_phones as G
for i in (6,7,19):
    br,nm,ty,pr,scr,body,dim,form,ex,th=G.P[i-1]
    m=G.phone(dict(name=nm,screen=scr,body=body,dim=dim,form=form,**ex)); print(f"{i:02d} {nm}  (angle: linear max err mm -> with arc corrective)")
    row=[]
    for a in (22.5,45,67.5,90,112.5,135,157.5,180):
        if a<=90: t=a/90; w={'fold_half':t}; wa={'fold_half_arc':4*t*(1-t)}
        else: t=(a-90)/90; w={'fold_half':1,'fold_closed':t}; wa={'fold_closed_arc':4*t*(1-t)}
        lin=m.at(w); arc=m.at({**w,**wa}); ideal=m.posed([m.F(a)])
        def mx(x): return max(max(abs(p[k]-q[k]) for k in range(3)) for (t1,t2) in zip(x.t,ideal.t) for p,q in zip(t1[:3],t2[:3]))*1000
        row.append(f"{a:g}deg {mx(lin):.1f}->{mx(arc):.1f}")
    print('   '+' | '.join(row))
