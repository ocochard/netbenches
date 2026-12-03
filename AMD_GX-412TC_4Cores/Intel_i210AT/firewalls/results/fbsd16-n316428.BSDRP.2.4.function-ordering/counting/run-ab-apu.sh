#!/usr/local/bin/bash
# Install each kernel on apu2-2, verify its build-id, run the counting driver.
set -u
# S: work dir holding kernel.release (stock kernel copy), ord/build-ids.txt
# ("<KERNCONF> <build-id>" lines) and apu/pmc-count-apu.sh; K: kernel obj dir.
S=${S:?}
K=${K:?}
DUT=192.168.100.42
OUTD=${OUTD:-apu/count}
kpath() { [ $1 = STOCK ] && echo $S/kernel.release || echo $K/$1/kernel; }
kid() { [ $1 = STOCK ] && echo 869e89650eb36c936fe25d7fb7779e4a512d5787 || awk -v k=$1 '$1==k{print $2}' $S/ord/build-ids.txt; }
install_kernel() {
	local k=$1 id; id=$(kid $k)
	ssh $DUT 'mount -uw / && { test -f /boot/kernel/kernel.release || cp -p /boot/kernel/kernel /boot/kernel/kernel.release; }' || return 1
	scp -q $(kpath $k) $DUT:/boot/kernel/kernel.new && ssh $DUT 'mv /boot/kernel/kernel.new /boot/kernel/kernel'; rc=$?
	ssh $DUT 'mount -ur /'
	[ $rc -eq 0 ] || return 1
	ssh $DUT 'shutdown -r +1s' >/dev/null 2>&1; sleep 70
	for i in $(seq 60); do
		[ "$(ssh -o BatchMode=yes -o ConnectTimeout=4 $DUT 'sysctl -n kern.build_id' 2>/dev/null)" = "$id" ] && { echo "$k booted ($id)"; return 0; }
		sleep 5
	done
	echo "$k did not boot"; return 1
}
mkdir -p $S/$OUTD
for k in ${KERNELS:-STOCK GEN}; do
	install_kernel $k || exit 1
	LABEL=$k OUT=$S/$OUTD bash $S/apu/pmc-count-apu.sh > $S/$OUTD-$k.run.log 2>&1 || exit 1
	ssh $DUT 'sysctl -n kern.build_id' > $S/$OUTD/$k.build-id-after
done
echo ALL_OK
