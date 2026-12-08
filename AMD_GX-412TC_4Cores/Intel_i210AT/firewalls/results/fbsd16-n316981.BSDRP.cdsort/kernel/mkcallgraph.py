# Build an lld --call-graph-ordering-file from pmcstat folded stacks.
# usage: mkcallgraph.py kern-text.txt folded... > callgraph.txt
#   kern-text.txt: kernel text symbol names (nm kernel | awk '$2~/^[tT]$/{print $3}')
# hfsort weighting: every non-idle sample adds to the arc from the leaf's
# nearest kernel caller to the leaf (module frames such as ipfw.ko are walked
# through). Weights are normalised per profile, so each profile counts the
# same, then scaled to integers; arcs under 100 (0.01%) are dropped.
import sys
kt=set(open(sys.argv[1]).read().split())
IDLE=("cpu_idle","sched_ule_idletd","acpi_cpu_c1","cpu_idle_acpi","cpu_idle_hlt","cpu_idle_mwait")
e={}
for f in sys.argv[2:]:
    w={};tot=0
    for l in open(f):
        st,n=l.rsplit(None,1);n=int(n);fr=st.split(";")
        if any(x in IDLE for x in fr): continue
        tot+=n
        leaf=fr[-1]
        if leaf not in kt or len(fr)<2: continue
        for a in reversed(fr[:-1]):
            if a in kt and a!=leaf: w[(a,leaf)]=w.get((a,leaf),0)+n; break
    for k,v in w.items(): e[k]=e.get(k,0)+v/tot
for (a,b),v in sorted(e.items(),key=lambda x:-x[1]):
    iv=int(v*1e6/len(sys.argv[2:]))
    if iv>=100: print(a,b,iv)
