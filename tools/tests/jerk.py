import sys,collections,math,statistics as st
for f in sys.argv[1:]:
    T=collections.defaultdict(list)
    for l in open(f):
        t,n,s,i,x,z,gx,gz=map(float,l.split(',')); T[(s,i)].append((t,n,x,z,gx,gz))
    back=stop=mv=jump=0; lag=[]; ch=[]; ratio=[]; frames=[]
    for k,v in T.items():
        L=None; lastd=None; lastg=None
        for a,b in zip(v,v[1:]):
            if b[1]!=a[1]+1: continue
            dt=(b[0]-a[0])/1000 or .001; d=(b[2]-a[2],b[3]-a[3]); s=math.hypot(*d)
            frames.append(dt)
            if (b[4],b[5])!=(a[4],a[5]):
                if lastg: ch.append(b[0]-lastg)
                lastg=b[0]
            if s/dt>.15:
                mv+=1; lag.append(math.hypot(b[4]-b[2],b[5]-b[3]))
                if s>3: jump+=1
                if lastd:
                    c=(d[0]*lastd[0]+d[1]*lastd[1])/(s*math.hypot(*lastd))
                    back+= c<-.5
                    ratio.append(s/dt/(math.hypot(*lastd)/lastdt))
                lastd=d; lastdt=dt
            else: lastd=None
    r=sorted(abs(math.log(max(x,1e-6))) for x in ratio)
    print(f,'people',len(T),'frame ms',round(1000*st.mean(frames)),'moving frames',mv,'backwards',back,'jumps>3m',jump,'lag m median/max',round(st.median(lag),2),round(max(lag),2),'goal changes every ms median/p90',st.median(ch),sorted(ch)[int(.9*len(ch))],'speed change frame to frame median x',round(math.exp(st.median(r)),2),'p90 x',round(math.exp(r[int(.9*len(r))]),2))
