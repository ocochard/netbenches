#!/bin/sh
# Summarise counting-mode windows. Counters are summed over the 8 CPUs for the
# 12 s pmcstat window; the forwarded rate is cxl1 Opkts over the nanosecond
# start/end stamps around it, so per-packet = count / (rate * 12).
# Silvermont cpu_clk_unhalted.ref ticks at 100 MHz.
# Output: tag pps inst/pkt cyc/pkt IPC GHz busy% extra-event/pkt
for f in "$@"; do
	awk -v f="$(basename $f)" '
	/^start/ {t0=$2; p0=$3; next}
	/^end/   {t1=$2; p1=$3; next}
	/^#/     {for (i=2;i<=NF;i++){split($i,a,"/"); ev[i-1]=a[3]} next}
	NF>0 && $1 ~ /^[0-9]+$/ {for (i=1;i<=NF;i++) sum[ev[i]]+=$i}
	END {
		pk=p1-p0; dt=t1-t0; if (pk<=0||dt<=0) {print f, "BAD"; exit}
		r=pk/dt; n=r*12
		ins=sum["inst_retired.any"]; cyc=sum["cpu_clk_unhalted.core"]; ref=sum["cpu_clk_unhalted.ref"]
		for (e in sum) if (e!="inst_retired.any" && e!="cpu_clk_unhalted.core" && e!="cpu_clk_unhalted.ref") x=e
		printf "%s %.0f %.0f %.0f %.3f %.2f %.1f %s=%.3f\n", f, r, ins/n, cyc/n, ins/cyc, 0.1*cyc/ref, 100*ref/(1e8*12*8), x, sum[x]/n
	}' "$f"
done
