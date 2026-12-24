import glob
from zoomer import make
S='/private/tmp/claude-501/s/372309076144/scratchpad/'
if __name__=='__main__': # night falls: drifts on at the speed of the two shots before it
    make(sorted(glob.glob(S+'boats/clip/ev3/*.png')),1,60,4.2,lambda t:(34.,-2.5+1.68*t,0.),'/Users/lucasbodeker/TofuHarvest/recordings/promo/aremol/clips/one_evening/3_nightfall.mp4')
