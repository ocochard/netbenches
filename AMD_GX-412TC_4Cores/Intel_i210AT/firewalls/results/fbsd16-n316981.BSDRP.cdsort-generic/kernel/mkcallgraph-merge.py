# Merge pmcstat folded profiles into one lld --call-graph-ordering-file.
# usage: mkcallgraph-merge.py kern-text.txt GROUP... > callgraph.txt
#   GROUP = weight:folded1,folded2,...   (weights are relative)
# Arc weights follow hfsort (sample -> arc from the leaf's nearest kernel
# caller to the leaf), normalised per profile, averaged within a group, then
# combined across groups by weight. Arcs under 100 (0.01%) are dropped.
import sys
kt=set(open(sys.argv[1]).read().split())
IDLE=("cpu_idle","sched_ule_idletd","acpi_cpu_c1","cpu_idle_acpi","cpu_idle_hlt","cpu_idle_mwait")
def profile(f):
    w={};tot=0
    for l in open(f):
        st,n=l.rsplit(None,1);n=int(n);fr=st.split(";")
        if any(x in IDLE for x in fr): continue
        tot+=n
        leaf=fr[-1]
        if leaf not in kt or len(fr)<2: continue
        for a in reversed(fr[:-1]):
            if a in kt and a!=leaf: w[(a,leaf)]=w.get((a,leaf),0)+n; break
    return {k:v/tot for k,v in w.items()}
groups=[(float(g.split(":",1)[0]),g.split(":",1)[1].split(",")) for g in sys.argv[2:]]
W=sum(w for w,_ in groups); e={}
for w,files in groups:
    for f in files:
        for k,v in profile(f).items(): e[k]=e.get(k,0)+v*w/W/len(files)
for (a,b),v in sorted(e.items(),key=lambda x:-x[1]):
    iv=int(v*1e6)
    if iv>=100: print(a,b,iv)
