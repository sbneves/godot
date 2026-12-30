"""From where can the knight shoot the enemies of a block with nothing that can get him back?
    python3 tools/scenery/safe_spots.py tools/scenery/moonlight_blocks.py [block ...] [-v] [-f] [-r<tiles>]
Prints, for each difficulty (0 to 3), how many enemies die for free. An estimate from the map: it takes away the enemies
that have a safe spot, again and again until none is left. -v draws the block and lists the spots. -f: Bones and wraiths
reach as far as the screen shows. -r: the range of the fire, in tiles. The reach of each enemy is in threat()."""
import sys, math, importlib.util
from pathlib import Path
sys.dont_write_bytecode=True; sys.path.insert(0,str(Path(__file__).parent))
spec=importlib.util.spec_from_file_location('bl',sys.argv[1]); M=importlib.util.module_from_spec(spec); spec.loader.exec_module(M); B=M.BLOCKS
args=[a for a in sys.argv[2:] if a[0]!='-']; V='-v' in sys.argv
FUT='-f' in sys.argv
RANGE=float([a for a in sys.argv if a.startswith('-r')][0][2:]) if any(a.startswith('-r') for a in sys.argv) else 206/16
PAD=8
def solid(b):
    g=list(b.ground); r=g[-1][2]; w=b.width
    g=[(-PAD,0,0)]+g+[(w,w+PAD,r)]
    def f(x,y): # tile coords, y height
        for a,c,h in g:
            if a<=x<c: 
                if y<h: return True
                break
        for a,c,h,t in b.slabs:
            if a<=x<c and h-t<=y<h: return True
        return False
    return f
def led(b):
    return [(x,x+n*1.875,h) for x,h,n in b.ledges]
def analyse(b,foes):
    s=solid(b); L=led(b); w=b.width
    def on_ledge_cross(x0,y0,x1,y1):
        for a,c,h in L:
            if (y0-h)*(y1-h)<0:
                x=x0+(x1-x0)*(h-y0)/(y1-y0)
                if a<=x<=c: return True
        return False
    def los(p,q,ledges=True):
        x0,y0,x1,y1=p[0],p[1]+.55,q[0],q[1]+.55
        n=max(int(math.dist((x0,y0),(x1,y1))*5),1)
        for i in range(n+1):
            t=i/n
            if s(x0+(x1-x0)*t,y0+(y1-y0)*t): return False
        return not(ledges and on_ledge_cross(x0,y0,x1,y1))
    # surfaces: segments (x0,x1,h)
    segs=[]; hs={h for _,_,h in b.ground}|{h for _,_,h,_ in b.slabs}|{0,b.ground[-1][2]}
    for h in hs:
        run=None
        for i in range(-PAD*2,(w+PAD)*2+1):
            x=i/2+.25
            ok=-PAD<=x<w+PAD and s(x,h-.5) and not s(x,h+.5) and not s(x,h+1)
            if ok and run is None: run=x-.25
            if not ok and run is not None: segs.append((run,x-.25,h)); run=None
    segs+=L
    def seg(x,h): 
        for a,c,k in segs:
            if abs(k-h)<.1 and a-.01<=x<=c+.01: return (a,c,k)
        raise Exception((b.name,x,h))
    P=[(x,h) for a,c,h in segs for x in [a+.3+i*.5 for i in range(int((c-a-.6)/.5)+1)]]
    F=[]
    for k,x,h,*_ in foes:
        g=seg(x,h); 
        span=[max(g[0]+.6,x-5),min(g[1]-.6,x+5)]
        if k=='w': qs=[(x,h+1.5),(x+2,h+1.5),(x-2,h+1.5)]; qs=[q for q in qs if not s(*q)]
        else: qs=[(span[0]+(span[1]-span[0])*i/6,h) for i in range(7)]
        F.append((k,x,h,g,qs))
    def threat(f,p):
        k,x,h,g,qs=f; px,ph=p; same=abs(ph-h)<.1 and g[0]<=px<=g[1]
        if k=='s': return same and abs(px-x)<=6
        if k=='m': return same and abs(px-x)<=(14 if FUT else 9)
        if k=='t':
            for q in qs:
                if abs(q[0]-px)<=7.2 and -5<=ph-h<=3.1 and los(q,p,False): return True
            return False
        if k=='b': return any(abs(q[0]-px)<=(14 if FUT else 8.75) and abs(ph-h)<=(7 if FUT else 5.6) and los(q,p) for q in qs)
        if k=='w': return any(abs(q[0]-px)<=(14 if FUT else 9.3) and abs(ph-q[1])<=(8 if FUT else 6.8) and los(q,p,False) for q in qs)
    alive=list(range(len(F))); free=[]
    TH=[[threat(f,p) for f in F] for p in P]
    SH=[[sum(math.dist(p,q)<=RANGE and los(p,q) for q in f[4])>=max(1,.4*len(f[4])) for f in F] for p in P]
    log=[]
    while True:
        got=[]
        for e in alive:
            for i,p in enumerate(P):
                if SH[i][e] and not any(TH[i][o] for o in alive): got.append(e); log.append((F[e][:3],p)); break
        if not got: break
        free+=got; alive=[a for a in alive if a not in got]
    return len(free),len(F),log
def show(b,foes):
    s=solid(b);L=led(b); top=max([h for *_,h in b.ground]+[h for _,_,h,_ in b.slabs]+[0])+3; bot=min(h for *_,h in b.ground)-1
    if b.thorns: bot-=0
    rows=[]
    for y in range(top,bot-1,-1):
        r=''
        for x in range(0,b.width):
            c='#' if s(x+.5,y+.5) else '.'
            if c=='.':
                if any(a<=x+.5<=q and h==y+1 for a,q,h in L): c='='
                for k,fx,fh,*_ in foes:
                    if int(fx)==x and fh==y: c=k
                for fx,fh in list(b.coins)+list(b.extra)+([b.treasure] if b.treasure else []):
                    if int(fx)==x and fh==y: c='o'
                for a,n,h in b.thorns:
                    if a<=x<a+n and h==y: c='^'
            r+=c
        rows.append(f'{y:4d} {r}')
    print('\n'.join(rows)); print('     '+''.join(str(i//10) if i%10==0 else ' ' for i in range(b.width)))
if __name__=='__main__':
    tot={}
    for id,b in B.items():
        if id in('start','doors') or args and id not in args: continue
        if id=='patio': continue
        out=[]
        for d in range(4):
            fs=[f for f in b.foes if f[3]<=d]; n,m,log=analyse(b,fs); out.append(f'{n}/{m}'); t=tot.setdefault(d,[0,0]); t[0]+=n;t[1]+=m
        print(f'{id:11s} w{b.width:3d} rise {b.ground[-1][2]:3d}  free: '+'  '.join(out))
        if V: show(b,b.foes); print([(l[0],round(l[1][0],1),l[1][1]) for l in log])
    print('TOTAL',{d:f'{a}/{c} {100*a//c}%' for d,(a,c) in tot.items()})
