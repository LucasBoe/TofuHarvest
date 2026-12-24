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
if __name__=='__main__':
    n=sys.argv[1]
    if n=='axe':a=area(lambda t:.09*ss(1.,2.6,t));make(fr('worm/pa',108),2,60,5.55,lambda t:(12.15*exp(a(t)),0,0),D+'exports/last_axeman_fog_zoom_clean.mp4',S+'worm/pa/f.wav',108/30)
    if n=='arm':make(fr('pro/pg',int(sys.argv[2])),2,60,5.0,lambda t:(12.15*exp(.09*t),0,0),D+'promo/prologue/clips/4_globe_still_zoom_clean.mp4')
    if n=='dash':
        a=area(lambda t:.09*(1-ss(.4,2.6,t)));p=area(lambda t:4.6*ss(0,2.4,t))
        make(fr('worm/ps',63),2,30,4.5,lambda t:(12.15*exp(a(t)),-8.6+1.7+p(t),0),D+'exports/badgehorns_fog_clean.mp4',S+'worm/ps/f.wav',63/30)
    if n=='worm':make(fr('worm/pw',67),2,60,4.8,lambda t:(12.15*exp(.045*max(t-1.85,0)),0,0),D+'exports/mireworm_fog_clean.mp4',S+'worm/pw/f.wav',67/30)
    if n=='grow':
        e=lambda t:(lambda u:u-sin(2*pi*u)/(2*pi)*.55)(min(t/8.4,1))
        make(sorted(glob.glob(S+'boats/clip/seasonsfix/*.png')),1,60,8.4,lambda t:(24.3*(46/24.3)**e(t),9*(1-e(t)),0),D+'promo/aremol/clips/5_village_three_seasons_clean.mp4')
    if n=='wake':
        e=area(lambda t:ss(.3,1.8,t)*(1-ss(6.6,9.4,t)));E=e(9.6)
        make(fr('worm/wk3',95),1,60,9.8,lambda t:(20.4*(27.5/20.4)**(e(min(t,9.6))/E),0,3.2-.9*e(min(t,9.6))/E),D+'exports/rune_circle_wakes.mp4',S+'worm/wk3/f.wav',95/30)
    if n=='fast':
        e=area(lambda t:ss(0,.7,t));E=e(4.8)
        make(fr('worm/wk4',116),1,60,5.2,lambda t:(20.4*(27./20.4)**(e(t)/E),0,3.2-.9*e(t)/E),D+'exports/rune_circle_wakes_fast.mp4',S+'worm/wk4/f.wav',116/30)
