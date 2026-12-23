"""Собирает fonts/{text,bold,italic,title}.ttf из Vollkorn (OFL 1.1, без зарезервированного имени).

python tools/build_fonts.py ПАПКА   — в папке Vollkorn[wght].ttf и Vollkorn-Italic[wght].ttf
(github.com/google/fonts, ofl/vollkorn). Нужны fonttools, freetype-py, numpy, opencv-python.
text, bold, italic — тот же рисунок: рост строчных, цифры в рост заглавных, высота строки, знаки.
title — край букв неровный, как оттиск с доски. Запускать, только если меняется сам шрифт.
"""
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont as inst
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
import numpy as np,cv2,os,sys,math
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','fonts','')
XH=0.495  # рост строчных как у PT Serif, под который делана вёрстка (0,51), чуть меньше: Vollkorn шире
def lnum(t):
    if 'GSUB' not in t: return
    g=t['GSUB'].table; m={}
    for tag in ('lnum',):
        for fr in g.FeatureList.FeatureRecord:
            if fr.FeatureTag==tag:
                for li in fr.Feature.LookupListIndex:
                    for st in g.LookupList.Lookup[li].SubTable:
                        st=getattr(st,'ExtSubTable',st)
                        if hasattr(st,'mapping'): m.update(st.mapping)
    for c in t['cmap'].tables:
        for d in range(48,58):
            if d in c.cmap and c.cmap[d] in m: c.cmap[d]=m[c.cmap[d]]
def build(src,out,xh=None,**ax):
    t=TTFont(src)
    if 'fvar' in t:
        for a in t['fvar'].axes: ax.setdefault(a.axisTag,a.defaultValue)
        t=inst(t,ax)
    lnum(t); u=t['head'].unitsPerEm; x=xh or t['OS/2'].sxHeight/u
    s=XH/x; t['head'].unitsPerEm=round(u/s)
    U=t['head'].unitsPerEm; h=t['hhea']; h.ascent=round(1.039*U); h.descent=-round(.286*U); h.lineGap=0; o=t['OS/2']; o.sTypoAscender=h.ascent; o.sTypoDescender=h.descent; o.sTypoLineGap=0; o.usWinAscent=max(o.usWinAscent,h.ascent)
    t.save(OUT+out); print(out,'scale %.2f'%s,'line %.2f'%((t['hhea'].ascent-t['hhea'].descent)/t['head'].unitsPerEm)); return t
def rough(src,out,amt=1.0,seed=7):
    """Оттиск: край буквы неровный, углы чуть залиты краской."""
    t=TTFont(src); gs=t.getGlyphSet(); u=t['head'].unitsPerEm; rng=np.random.default_rng(seed)
    cm=t.getBestCmap(); keep={cm[c] for c in cm if 32<=c<127 or 0x400<=c<0x460 or c in (0xab,0xbb,0x2014,0x2013,0x2026,0x2116,0xb7)}
    S=1000/u*1.0; pad=120; glyf=t['glyf']
    from fontTools.pens.freetypePen import FreeTypePen
    for g in sorted(keep):
        p=FreeTypePen(gs); gs[g].draw(p); w=t['hmtx'][g][0]
        W=int(w*S)+2*pad+200; H=1700
        from fontTools.misc.transform import Transform
        try: a=p.array(width=W,height=H,transform=Transform(S,0,0,S,pad+100,500),contain=False)
        except Exception: continue
        if a.max()<=0: continue
        a=a.astype(np.float32)
        a=cv2.GaussianBlur(a,(0,0),7*amt)
        n=0
        for sc,k in((9,.10),(24,.12),(60,.07)):
            q=cv2.resize(rng.standard_normal((H//sc+3,W//sc+3)).astype(np.float32),(W,H),interpolation=cv2.INTER_CUBIC); n=n+k*amt*q
        b=((a+n*(a>.03)*(a<.97))>.46).astype(np.uint8)
        b=cv2.morphologyEx(b,cv2.MORPH_OPEN,np.ones((5,5),np.uint8))
        cs,h=cv2.findContours(b[::-1].copy() if False else b,cv2.RETR_CCOMP,cv2.CHAIN_APPROX_NONE)
        pen=TTGlyphPen(None)
        for c,hh in zip(cs,h[0] if h is not None else []):
            if cv2.contourArea(c)<120: continue
            c=cv2.approxPolyDP(c,1.6,True)[:,0,:]
            if len(c)<3: continue
            pts=[(round((x-pad-100)/S),round(((H-1-y)-500)/S)) for x,y in c]
            ar=sum(pts[i-1][0]*pts[i][1]-pts[i][0]*pts[i-1][1] for i in range(len(pts)))
            hole=hh[3]!=-1
            if (ar>0)!=hole: pts=pts[::-1]
            pen.moveTo(pts[0]); [pen.lineTo(q) for q in pts[1:]]; pen.closePath()
        glyf[g]=pen.glyph(); glyf[g].recalcBounds(glyf); t['hmtx'][g]=(w,getattr(glyf[g],'xMin',0))
    for k in('fpgm','prep','cvt ','gasp'):
        if k in t: del t[k]
    t.save(OUT+out); print(out,os.path.getsize(OUT+out))

def add(p):
    t=TTFont(p);u=t['head'].unitsPerEm; cm=t.getBestCmap()
    def put(c,name,pts,w):
        if c in cm: return
        pen=TTGlyphPen(None);pen.moveTo(pts[0]);[pen.lineTo(q) for q in pts[1:]];pen.closePath()
        g=pen.glyph(); order=t.getGlyphOrder()+[name]; t.setGlyphOrder(order); t['glyf'].glyphs[name]=g; t['glyf'].glyphOrder=order; g.recalcBounds(t['glyf'])
        t['hmtx'][name]=(w,g.xMin)
        for s in t['cmap'].tables:
            if s.isUnicode() : s.cmap[c]=name
    y=.34*u
    r=.36*u; put(0x2726,'uni2726',[(round(.42*u+math.sin(i*math.pi/4)*(r if i%2==0 else r*.26)),round(y+math.cos(i*math.pi/4)*(r if i%2==0 else r*.26))) for i in range(8)],round(.84*u))
    r=.27*u; put(0x25CF,'uni25CF',[(round(.35*u+math.sin(i*math.pi/20)*r),round(y+math.cos(i*math.pi/20)*r)) for i in range(40)],round(.70*u))
    r=.05*u
    x0,x1=.08*u,.92*u; h=.045*u
    put(0x2192,'uni2192',[(round(a),round(b)) for a,b in [(x0,y-h),(x0,y+h),(x1-.24*u,y+h),(x1-.36*u,y+.22*u),(x1-.25*u,y+.22*u),(x1,y),(x1-.25*u,y-.22*u),(x1-.36*u,y-.22*u),(x1-.24*u,y-h)]],round(u))
    t['maxp'].numGlyphs=len(t.getGlyphOrder()); 
    t.save(p)

S=sys.argv[1]+'/'
build(S+'Vollkorn[wght].ttf','text.ttf',wght=430)
build(S+'Vollkorn[wght].ttf','bold.ttf',wght=850)
build(S+'Vollkorn-Italic[wght].ttf','italic.ttf',wght=430)
rough(OUT+'bold.ttf','title.ttf',0.8)
for n in ('text','bold','italic','title'): add(OUT+n+'.ttf')
