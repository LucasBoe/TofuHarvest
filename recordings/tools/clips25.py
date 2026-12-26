import sys,glob
from math import exp,sin,pi
from zoomer import make
S='/private/tmp/claude-501/s/372309076144/scratchpad/';D='/Users/lucasbodeker/TofuHarvest/recordings/'
def ss(a,b,t):u=min(max((t-a)/(b-a),0),1);return u*u*(3-2*u)
def area(f): # running sum of f over time
    A=[0.]
    for k in range(1200):A.append(A[-1]+f((k+.5)/120)/120)
    return lambda t:A[int(t*120)]+(A[int(t*120)+1]-A[int(t*120)])*(t*120-int(t*120))
def fr(d,mark):return sorted(glob.glob(S+d+'/f0*.png'))[mark:]
H=D+'exports/new_hits/'
if __name__=='__main__': # the fights again, with the new look of a hit
    n=sys.argv[1]
    if n=='axe':a=area(lambda t:.09*ss(1.,2.6,t));make(fr('worm/n_axe2',108),2,60,5.55,lambda t:(12.15*exp(a(t)),0,0),H+'last_axeman.mp4',S+'worm/n_axe2/f.wav',108/30)
    if n=='worm':make(fr('worm/n_fog3',67),2,60,4.8,lambda t:(12.15*exp(.045*max(t-1.85,0)),0,0),H+'mireworm_fog.mp4',S+'worm/n_fog3/f.wav',67/30)
    if n=='wake':
        e=area(lambda t:ss(0,.7,t));E=e(4.8)
        make(fr('worm/n_wake2',116),1,60,5.2,lambda t:(20.4*(27./20.4)**(e(t)/E),0,3.2-.9*e(t)/E),H+'rune_circle_wakes.mp4',S+'worm/n_wake2/f.wav',116/30)
    if n=='dash':
        a=area(lambda t:.09*(1-ss(.4,2.6,t)));p=area(lambda t:4.6*ss(0,2.4,t))
        make(fr('worm/ps',63),2,30,4.7,lambda t:(12.15*exp(a(t)),-8.6+1.7+p(t),0),D+'exports/badgehorns_fog_clean_longer.mp4',S+'worm/ps/f.wav',63/30)
    if n=='stair':make(fr('pro/rain',107),2,30,7.,lambda t:(24.3,0,0),D+'promo/prologue/clips/5_misty_stair_rain.mp4')
