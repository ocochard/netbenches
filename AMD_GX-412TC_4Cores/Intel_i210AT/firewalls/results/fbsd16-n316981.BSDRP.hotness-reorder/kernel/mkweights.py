# Mean leaf self-share (percent) of each kernel function over folded profiles.
# usage: [MINW=0.02] mkweights.py kern-text.txt [--nonidle] folded...
import os,sys
args=sys.argv[1:]; kt=set(open(args.pop(0)).read().split())
nonidle = args[0]=="--nonidle" and args.pop(0)
MINW=float(os.environ.get("MINW","0.02"))
IDLE=("cpu_idle","sched_ule_idletd","acpi_cpu_c1","cpu_idle_acpi","cpu_idle_hlt","cpu_idle_mwait")
acc={}
for f in args:
    self={}; tot=0
    for l in open(f):
        st,n=l.rsplit(None,1); n=int(n); fr=st.split(";")
        if nonidle and any(x in IDLE for x in fr): continue
        tot+=n; leaf=fr[-1]; self[leaf]=self.get(leaf,0)+n
    for k,v in self.items(): acc[k]=acc.get(k,0)+100*v/tot
for k,v in sorted(acc.items(),key=lambda x:-x[1]):
    w=v/len(args)
    if k in kt and w>=MINW: print("%.4f %s"%(w,k))
