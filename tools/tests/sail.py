import sys,math,collections,bisect,statistics as st
d=sys.argv[1]
def rd(f,k):
    T=collections.defaultdict(list)
    for l in open(f):
        t,w,i,x,z=l.split(',')
        if w==k: T[i].append((int(t),float(x),float(z)))
    return T
for x in ('x1','x8'):
    o=rd(f'{d}/sail_Bo_{x}.csv','own').get('0',[]); a=rd(f'{d}/sail_Ada_{x}.csv','theirs').get('0',[])
    if o and a:
        ts=[p[0] for p in o]; off=[]
        for t,X,Z in a:
            i=bisect.bisect(ts,t)
            if 0<i<len(o): off.append(math.hypot(o[i][1]-X,o[i][2]-Z))
        sp=lambda v:[math.hypot(q[1]-p[1],q[2]-p[2])/max((q[0]-p[0])/1000,.001) for p,q in zip(v,v[6:])]
        step=lambda v:max([math.hypot(q[1]-p[1],q[2]-p[2]) for p,q in zip(v,v[1:])] or [0])
        print(d[-1],x,'way m own',round(math.hypot(o[-1][1]-o[0][1],o[-1][2]-o[0][2]),1),'seen',round(math.hypot(a[-1][1]-a[0][1],a[-1][2]-a[0][2]),1),'behind m median/max',off and (round(st.median(off),2),round(max(off),2)),'largest step own/seen',round(step(o),2),round(step(a),2))
    for who in ('Ada','Bo'):
        T=rd(f'{d}/sail_{who}_{x}.csv','folk'); n=j=0; fr=[]
        for v in T.values():
            for p,q in zip(v,v[1:]):
                s=math.hypot(q[1]-p[1],q[2]-p[2]); fr.append(q[0]-p[0])
                if s>.003: n+=1; j+=s>3
        print('   ',who,x,'moving pictures',n,'jumps>3m',j,'ms a picture',fr and round(st.mean(fr)))
