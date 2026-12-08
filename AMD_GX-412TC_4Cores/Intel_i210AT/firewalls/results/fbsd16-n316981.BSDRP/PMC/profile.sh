#!/usr/local/bin/bash
# Sub-saturation hwpmc profile of each firewall config set on the APU2 (inet4).
# Usage: profile.sh <outdir> "<cfg>:<rate> ..."
set -u
OUT=$1; shift
LIST=$1
CFGDIR=~/netbenches/AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/configs
DUT=192.168.100.42; GEN=192.168.100.4
EVENT=BU_CPU_CLK_UNHALTED; DUR=30
SRC="198.18.10.1:2000-198.18.10.20"; DST="198.19.10.1:2000-198.19.10.100"
DMAC="00:0d:b9:41:ca:3d"; SMAC="0c:c4:7a:ab:29:35"
mkdir -p "$OUT"
waitdut() {
	sleep 30
	for i in $(seq 1 60); do
		ssh -o ConnectTimeout=5 -o BatchMode=yes $DUT 'ifconfig igb1 | grep -q "status: active" && ifconfig igb2 | grep -q "status: active"' 2>/dev/null && return 0
		sleep 5
	done
	return 1
}
for item in $LIST; do
	c=${item%%:*}; RATE=${item##*:}
	echo "== $c at $RATE pps"
	ssh $DUT 'mount -uw /' || { echo "$c: mount rw failed"; continue; }
	scp -q -r $CFGDIR/$c/* root@$DUT:/ ; rc=$?
	ssh $DUT 'mount -ur /'
	[ $rc -eq 0 ] || { echo "$c: scp failed"; continue; }
	ssh $DUT 'config save' >/dev/null 2>&1
	ssh $DUT 'shutdown -r now' >/dev/null 2>&1
	waitdut || { echo "$c: DUT not back"; continue; }
	sleep 10
	ssh $DUT 'kldstat -qm hwpmc || kldload hwpmc; mount | grep -q " /data " || mount /data; rm -f /data/pmc.out /data/pmc.graph; sysctl -n kern.build_id' > "$OUT/$c.build-id"
	ssh $GEN "pkt-gen -N -f rx -i igb2 -w 2 -W" > "$OUT/$c.receiver" 2>&1 &
	sleep 5
	ssh $GEN "pkt-gen -f tx -N -i igb1 -n $((RATE * 60)) -l 60 -4 -R $RATE -d $DST -D $DMAC -s $SRC -S $SMAC -w 2" > "$OUT/$c.sender" 2>&1 &
	sleep 12
	ssh -o ConnectTimeout=20 $DUT "pmcstat -z 50 -S $EVENT -l $DUR -O /data/pmc.out" > "$OUT/$c.pmc.log" 2>&1
	ssh -o ConnectTimeout=20 $DUT "pmcstat -R /data/pmc.out -z16 -G /data/pmc.graph" >> "$OUT/$c.pmc.log" 2>&1
	scp -q root@$DUT:/data/pmc.graph "$OUT/$c.pmc.graph" || echo "$c: no pmc.graph"
	sleep 20
	ssh $GEN 'pkill pkt-gen' 2>/dev/null
	wait
	echo "$c done: $(wc -l < "$OUT/$c.pmc.graph" 2>/dev/null) graph lines"
done
echo ALLDONE
