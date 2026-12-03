#!/usr/local/bin/bash
# Counting-mode hwpmc A/B on apu2-2 (AMD GX-412TC, i210) at line rate.
# Generator/receiver: sm1 igb1 -> DUT igb1 ... DUT igb2 -> sm1 igb2.
# Per run: upload config set, reboot; per AF two full-rate blasts (event sets A
# and B), each counted whole by pmcstat (cycles + instructions + 2 events).
set -u
REPO=/home/olivier/netbenches
CFGDIR=$REPO/AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/configs
LABEL=${LABEL:?}; OUT=${OUT:?}
CONFIGS=${CONFIGS:-"forwarding ipfw-stateless pf-stateless"}
ITER=${ITER:-5}; AFS=${AFS:-"4 6"}
DUT=192.168.100.42; GEN=192.168.100.4
NPKT=80000000   # ~54 s at 1.488 Mpps
mkdir -p "$OUT"
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$OUT/driver.log"; }
wait_dut() {
	local n=0; sleep 40
	until ssh -o BatchMode=yes -o ConnectTimeout=4 $DUT 'ifconfig igb1 | grep -q "status: active" && ifconfig igb2 | grep -q "status: active"' 2>/dev/null; do
		n=$((n+1)); [ $n -gt 60 ] && { log "DUT not back"; return 1; }; sleep 5
	done
}
# Runs on the DUT, detached, BEFORE the blast: at line rate the 4 cores are
# saturated and userland starves, so counting must start while idle and span
# the whole blast. Opkts is read before and after, both while idle.
DUTSCRIPT='
cd /data || exit 1
opk() { netstat -idn -I igb2 | awk "/Link#/{print \$8; exit}"; }
n=__N__; e=__E__
echo "start $(date +%s.%N) $(opk)" > cnt.$n
pmcstat -s FR_RETIRED_X86_INSTRUCTIONS -s BU_CPU_CLK_UNHALTED -s ${e%%,*} -s ${e#*,} sleep 75 >> cnt.$n 2>&1
echo "end $(date +%s.%N) $(opk)" >> cnt.$n
touch cnt.done
'
for it in $(seq 1 $ITER); do
for CFG in $CONFIGS; do
	log "== $LABEL.$CFG.$it: upload + reboot"
	ssh $DUT 'mount -uw /' || { log "mount rw failed"; exit 1; }
	scp -q -r "$CFGDIR/$CFG"/* $DUT:/ ; rc=$?
	ssh $DUT 'mount -ur /'
	[ $rc -eq 0 ] || { log "scp failed"; exit 1; }
	ssh $DUT 'config save >/dev/null 2>&1; shutdown -r +1s >/dev/null 2>&1'
	wait_dut || exit 1
	for AF in $AFS; do
	TAG="$LABEL.$CFG.inet$AF.$it"
	if [ $AF = 6 ]; then
		TXARGS="-6 -d \"[2001:2:0:8010::1]-[2001:2:0:8010::64]\" -D 00:0d:b9:41:ca:3d -s \"[2001:2:0:10::1]-[2001:2:0:10::14]\" -S 0c:c4:7a:ab:29:35 -l 62"
	else
		TXARGS="-4 -d 198.19.10.1:2000-198.19.10.100 -D 00:0d:b9:41:ca:3d -s 198.18.10.1:2000-198.18.10.20 -S 0c:c4:7a:ab:29:35 -l 60"
	fi
	ssh $DUT 'kldstat -q -m hwpmc || kldload hwpmc; mount | grep -q " /data " || mount /data; rm -f /data/cnt.*'
	ssh $DUT "cat /etc/version; sysctl -n kern.build_id; sysctl net.iflib.prefer_mpring dev.igb.1.iflib.simple_tx; kldstat | grep -E 'pf|ipfw|ipl'" > "$OUT/$TAG.dut-state" 2>&1
	for set in A:IC_MISS,IC_INSTRUCTION_FETCH_STALL B:IC_L1_ITLB_MISS_AND_L2_ITLB_HIT,IC_L1_ITLB_MISS_AND_L2_ITLB_MISS; do
		w=${set%%:*}; ds=${DUTSCRIPT/__N__/$w}; ds=${ds/__E__/${set#*:}}
		ssh $DUT 'rm -f /data/cnt.done'
		printf "%s" "$ds" | ssh $DUT 'cat > /data/cnt.sh; daemon -f sh /data/cnt.sh'
		sleep 2
		ssh $GEN "ifconfig igb1 up; ifconfig igb2 up"
		ssh $GEN "pkt-gen -N -f rx -i igb2 -w 2 -W" > "$OUT/$TAG.$w.receiver" 2>&1 &
		RXPID=$!
		sleep 5
		ssh $GEN "pkt-gen -N -f tx -w 2 -i igb1 -n $NPKT $TXARGS" > "$OUT/$TAG.$w.sender" 2>&1
		sleep 3
		ssh $GEN "pkill pkt-gen" 2>/dev/null; wait $RXPID 2>/dev/null
		n=0; until ssh $DUT 'test -f /data/cnt.done'; do n=$((n+1)); [ $n -gt 24 ] && { log "$TAG: counting not done"; break; }; sleep 5; done
		scp -q $DUT:/data/cnt.$w "$OUT/$TAG.cnt.$w" || log "$TAG: no cnt.$w"
		grep -q "events were discarded\|ERROR\|rror" "$OUT/$TAG.cnt.$w" && log "$TAG: pmcstat warning in cnt.$w"
	done
	log "$TAG done"
	done
done
done
log "ALL DONE"
