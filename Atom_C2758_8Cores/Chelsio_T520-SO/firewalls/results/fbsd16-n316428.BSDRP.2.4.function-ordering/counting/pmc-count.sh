#!/usr/local/bin/bash
# Counting-mode hwpmc A/B on the T520-SO DUT (sm1) at line rate.
# Per run: upload config set, reboot, start a detached counting script on the
# DUT, then a full-rate 60 s blast. The DUT script waits for steady state and
# runs three 12 s system-wide counting windows (fixed counters + one
# programmable event each), reading cxl1 Opkts before/after each window so
# per-packet figures use packets the DUT actually forwarded.
# Usage: LABEL=2.3 OUT=dir pmc-count.sh
set -u
REPO=/home/olivier/netbenches
CFGDIR=$REPO/Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/configs
LABEL=${LABEL:?}
OUT=${OUT:?}
CONFIGS=${CONFIGS:-"forwarding ipfw-stateless pf-stateless"}
ITER=${ITER:-3}
EVENTS=${EVENTS:-"A:longest_lat_cache.miss B:br_misp_retired.all_branches C:fetch_stall.icache_fill_pending_cycles"}
DUT=192.168.100.4
GEN=bigone.cochard.me
NPKT=900000000   # ~60 s at 14.88 Mpps
mkdir -p "$OUT"

log() { echo "$(date +%H:%M:%S) $*" | tee -a "$OUT/driver.log"; }

wait_dut() {
	local n=0
	sleep 30
	until ssh -o BatchMode=yes -o ConnectTimeout=4 $DUT 'ping -c1 -t2 198.18.0.2 >/dev/null && ping -c1 -t2 198.19.0.2 >/dev/null' 2>/dev/null; do
		n=$((n+1)); [ $n -gt 60 ] && { log "DUT not back"; return 1; }
		sleep 5
	done
}

# Runs on the DUT, detached. Starts 22 s after launch (about 12 s into the blast).
DUTSCRIPT='
cd /data || exit 1
opk() { netstat -idn -I cxl1 | awk "/Link#/{print \$8; exit}"; }
sleep 22
FIX="-s inst_retired.any -s cpu_clk_unhalted.core -s cpu_clk_unhalted.ref"
for p in __EVENTS__; do
	n=${p%%:*}; e=${p#*:}
	echo "start $(date +%s.%N) $(opk)" > cnt.$n
	pmcstat $FIX -s $e sleep 12 >> cnt.$n 2>&1
	echo "end $(date +%s.%N) $(opk)" >> cnt.$n
done
touch cnt.done
'

for it in $(seq 1 $ITER); do
for CFG in $CONFIGS; do
	TAG="$LABEL.$CFG.$it"
	log "== $TAG: upload + reboot"
	ssh $DUT 'mount -uw /' || { log "mount rw failed"; exit 1; }
	scp -q -r "$CFGDIR/$CFG"/* $DUT:/ ; rc=$?
	ssh $DUT 'mount -ur /'
	[ $rc -eq 0 ] || { log "scp failed"; exit 1; }
	ssh $DUT 'config save >/dev/null 2>&1; shutdown -r +1s >/dev/null 2>&1'
	wait_dut || exit 1
	ssh $DUT 'kldstat -q -m hwpmc || kldload hwpmc; mount | grep -q " /data " || mount /data; rm -f /data/cnt.*'
	ssh $DUT "cat /etc/version; uname -v; kldstat | grep -E 'pf|ipfw|ipl'" > "$OUT/$TAG.dut-state" 2>&1
	printf "%s" "${DUTSCRIPT/__EVENTS__/$EVENTS}" | ssh $DUT 'cat > /data/cnt.sh; daemon -f sh /data/cnt.sh'
	ssh $GEN "sudo pkt-gen -N -f rx -i ix1 -w 2 -W" > "$OUT/$TAG.receiver" 2>&1 &
	RXPID=$!
	sleep 5   # netmap link-bounce guard
	ssh $GEN "sudo pkt-gen -N -f tx -w 2 -i ix0 -n $NPKT -4 -d 198.19.10.1:2000-198.19.10.100 -D 00:07:43:3b:11:30 -s 198.18.10.1:2000-198.18.10.20 -S 00:25:90:91:14:0a -l 60" > "$OUT/$TAG.sender" 2>&1
	sleep 3
	ssh $GEN "sudo pkill pkt-gen" 2>/dev/null; wait $RXPID 2>/dev/null
	n=0; until ssh $DUT 'test -f /data/cnt.done'; do n=$((n+1)); [ $n -gt 24 ] && { log "$TAG: counting not done"; break; }; sleep 5; done
	for w in A B C; do scp -q $DUT:/data/cnt.$w "$OUT/$TAG.cnt.$w" || log "$TAG: no cnt.$w"; done
	log "$TAG done"
done
done
log "ALL DONE"
