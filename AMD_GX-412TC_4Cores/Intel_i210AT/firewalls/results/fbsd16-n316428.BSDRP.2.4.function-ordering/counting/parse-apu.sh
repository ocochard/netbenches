#!/bin/sh
# Per forwarded packet: counters summed over the 4 CPUs and all pmcstat rows,
# divided by DUT igb2 Opkts delta (read idle, before and after the blast).
# Output: tag pkts inst/pkt cyc/pkt IPC ev1=x/pkt ev2=y/pkt
for f in "$@"; do
	awk -v f="$(basename $f)" '
	/^start/ {p0=$3; next}
	/^end/   {p1=$3; next}
	/^#/     {for (i=2;i<=NF;i++){split($i,a,"/"); ev[i-1]=a[3]} next}
	NF>0 && $1 ~ /^[0-9]+$/ {for (i=1;i<=NF;i++) sum[ev[i]]+=$i}
	END {
		pk=p1-p0; if (pk<=1000000) {print f, "BAD", pk; exit}
		ins=sum["FR_RETIRED_X86_INSTRUCTIONS"]; cyc=sum["BU_CPU_CLK_UNHALTED"]
		printf "%s %d %.0f %.0f %.3f", f, pk, ins/pk, cyc/pk, ins/cyc
		for (e in sum) if (e!="FR_RETIRED_X86_INSTRUCTIONS" && e!="BU_CPU_CLK_UNHALTED") printf " %s=%.2f", e, sum[e]/pk
		printf "\n"
	}' "$f"
done
