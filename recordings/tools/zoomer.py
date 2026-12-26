"""Zooms and pans on the finished picture: every art pixel keeps its shape and all are the same size.
Each screen pixel is the exact average of the art pixels it covers, so none drops out."""
import sys,glob,subprocess,numpy as np
from PIL import Image
from multiprocessing import Pool
TX=.09;W,H=1920,1080
def texels(f,q):
    a=np.asarray(Image.open(f).convert('RGB'));return a if q==1 else a
def phase(a,q):
    if q==1:return 0,0
    d=lambda ax:[np.abs(np.diff(a.astype(int),axis=ax)).sum(tuple(i for i in range(3) if i!=ax))[k::q].mean() for k in range(q)]
    y,x=d(0),d(1);return (int(np.argmax(y))+1)%q,(int(np.argmax(x))+1)%q # where a new art pixel begins
def cover(a,lo,step,n): # exact mean of `a` along its first axis over n steps from lo
    c=np.concatenate([np.zeros((1,)+a.shape[1:],np.float32),np.cumsum(a,0,dtype=np.float32)]);e=np.clip(lo+step*np.arange(n+1),0,len(a));k=np.minimum(e.astype(int),len(a)-1);f=(e-k).astype(np.float32).reshape((-1,)+(1,)*(a.ndim-1))
    v=c[k]+(c[k+1]-c[k])*f;return (v[1:]-v[:-1])/step
def job(p):
    f,q,oy,ox,z,cx,cy=p;a=np.asarray(Image.open(f).convert('RGB'))
    t=a[oy::q,ox::q].astype(np.float32) # one value for each art pixel
    h=z/TX;w=h*W/H;my=(a.shape[0]/2-oy)/q+cy/TX;mx=(a.shape[1]/2-ox)/q+cx/TX
    if q==1 or True:
        s=h/H # art pixels to a screen pixel; whole numbers land exactly on the screen's own
        if abs(1/s-round(1/s))<1e-6:mx=round(mx/s)*s;my=round(my/s)*s
    r=cover(t,my-h/2,s,H);r=cover(r.transpose(1,0,2),mx-w/2,s,W).transpose(1,0,2)
    return np.clip(r+.5,0,255).astype(np.uint8).tobytes()
def make(files,q,fps,secs,view,out,wav=None,wavat=0.):
    a=np.asarray(Image.open(files[0]).convert('RGB'));oy,ox=phase(a,q);print(out,'phase',oy,ox,'frames',len(files))
    J=[]
    for k in range(int(secs*fps)):
        t=k/fps;i=min(int(t*30+1e-6),len(files)-1);J.append((files[i],q,oy,ox)+tuple(view(t)))
    c=['ffmpeg','-nostdin','-y','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(fps),'-i','-']
    c=[x for x in c if x!='-nostdin']
    if wav:c+=['-ss',f'{wavat:.4f}','-i',wav]
    c+=['-vf','scale=out_color_matrix=bt709:out_range=tv,format=yuv420p','-c:v','libx264','-preset','fast','-crf','13','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-color_range','tv']+(['-c:a','aac','-b:a','256k','-shortest'] if wav else [])+[out]
    p=subprocess.Popen(c,stdin=subprocess.PIPE)
    with Pool(5) as P:
        for b in P.imap(job,J,2):p.stdin.write(b)
    p.stdin.close();p.wait()
