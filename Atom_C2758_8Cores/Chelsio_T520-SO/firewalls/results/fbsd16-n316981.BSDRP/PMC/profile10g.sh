#!/usr/local/bin/bash
# Sub-saturation hwpmc profile of each firewall config set on an Atom C2758
# 10G DUT (inet4), generator bigone (ix0 -> DUT -> ix1).
# Usage: CFGDIR=... DUT=... DMAC=... profile10g.sh <outdir> "<cfg>:<rate> ..."
set -u
OUT=$1; LIST=$2
CFGDIR=${CFGDIR:?}; DUT=${DUT:?}; DMAC=${DMAC:?}
GEN=bigone.cochard.me; PD=${PMCDIR:-/data}; EVENT=${EVENT:-cpu_clk_unhalted.core_p}; DUR=${DUR:-30}
SMAC="00:25:90:91:14:0a"
mkdir -p "$OUT"
waitdut() {
	sleep 60
	for i in $(seq 1 60); do
		ssh -o ConnectTimeout=5 -o BatchMode=yes $DUT 'ping -c2 -t3 198.19.0.2 >/dev/null && ping -c2 -t3 198.18.0.2 >/dev/null' 2>/dev/null && return 0
		sleep 5
	done
	return 1
}
for item in $LIST; do
	IFS=: read c RATE AF <<< "$item"; AF=${AF:-4}
	if [ "$AF" = 6 ]; then
		NETS="-6 -d [2001:2:0:8010::1]-[2001:2:0:8010::64] -s [2001:2:0:10::1]-[2001:2:0:10::14] -l 62"; TAG=$c.inet6
	else
		NETS="-4 -d 198.19.10.1:2000-198.19.10.100 -s 198.18.10.1:2000-198.18.10.20 -l 60"; TAG=$c
	fi
	echo "== $TAG at $RATE pps"
	ssh $DUT 'mount -uw /' || { echo "$c: mount rw failed"; continue; }
	scp -q -r $CFGDIR/$c/* root@$DUT:/ ; rc=$?
	ssh $DUT 'mount -ur /'
	[ $rc -eq 0 ] || { echo "$c: scp failed"; continue; }
	ssh $DUT 'config save' >/dev/null 2>&1
	ssh $DUT 'shutdown -r now' >/dev/null 2>&1
	waitdut || { echo "$c: DUT not back"; continue; }
	sleep 10
	if [ "$PD" = /mnt ]; then
		ssh $DUT 'kldstat -qm hwpmc || kldload hwpmc; mount | grep -q " /mnt " || mount -t tmpfs -o size=1g tmpfs /mnt; sysctl -n kern.build_id' > "$OUT/$TAG.build-id"
	else
		ssh $DUT 'kldstat -qm hwpmc || kldload hwpmc; mount | grep -q " /data " || mount /data; rm -f /data/pmc.out /data/pmc.graph; sysctl -n kern.build_id' > "$OUT/$TAG.build-id"
	fi
	ssh $GEN "sudo pkt-gen -N -f rx -i ix1 -w 2 -W" > "$OUT/$TAG.receiver" 2>&1 &
	sleep 5
	ssh $GEN "sudo pkt-gen -N -f tx -w 2 -i ix0 -n $((RATE * 60)) -R $RATE -D $DMAC -S $SMAC $NETS" > "$OUT/$TAG.sender" 2>&1 &
	sleep 12
	ssh -o ConnectTimeout=20 $DUT "pmcstat -z 50 -n ${PMCN:-65536} -S $EVENT -l $DUR -O $PD/pmc.out" > "$OUT/$TAG.pmc.log" 2>&1
	ssh -o ConnectTimeout=20 $DUT "pmcstat -R $PD/pmc.out -z16 -G $PD/pmc.graph" >> "$OUT/$TAG.pmc.log" 2>&1
	scp -q root@$DUT:$PD/pmc.graph "$OUT/$TAG.pmc.graph" || echo "$TAG: no pmc.graph"
	sleep 20
	ssh $GEN 'sudo pkill pkt-gen' 2>/dev/null
	wait
	stackcollapse-pmc.pl "$OUT/$TAG.pmc.graph" > "$OUT/$TAG.folded.txt" 2>/dev/null
	echo "$TAG done"
done
echo ALLDONE
