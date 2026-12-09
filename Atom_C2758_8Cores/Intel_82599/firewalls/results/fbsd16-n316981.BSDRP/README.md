# Impact of firewalls on forwarding performance, FreeBSD n316981 (mp_ring removed)

FreeBSD 16-CURRENT n316981 includes the commit removing the iflib mp_ring tx
queuing mechanism; `net.iflib.prefer_mpring` no longer exists and the tx path
was reworked (new tunables `net.iflib.max_producers`, `drain_quota`,
`txbr_size`, `no_tx_batch`, ...). ix is an iflib driver, so this set measures
what that costs the 82599, which ran with mp_ring in the shipped 2.4 image
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md)).
The same image was benched on the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP/README.md)
and the [Chelsio T520](../../../../Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP/README.md).

The full upgrade image `BSDRP-n316981-upgrade-amd64.img` was flashed. Its
kernel is linked with the generic function order list, as in 425460b, so the
comparison with the 425460b image isolates the FreeBSD changes, mostly the tx
path. The config sets are the unchanged [`configs/`](../../configs/): they
replace the image's `/boot/loader.conf.local` and do not set `prefer_mpring`.
All new iflib tunables are at their default.

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    BSDRP-AMD64 kernel (`kern.build_id` 9410dbd882b2a9fc273b506a2abdeb78afd2f83a),
    no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded, before traffic, this build-id and
`net.iflib.max_producers: 8` (`RAW/*.before`).

# Results

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316981](graph.png)

Against 2.3, the stock 2.4 image and the 2.4 image with function ordering and
mp_ring, side by side (data in `compare-inet4.data` / `compare-inet6.data`,
plot with `gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 + mp_ring vs n316981](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 + mp_ring vs n316981](compare-inet6.png)

Median values (pps), against the 2.4 image with function ordering and mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md)),
the stock 2.4 image ([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | n316981 | 2.4 + mp_ring | delta  | 2.4     | delta  | 2.3     | delta | spread |
|----------------|-------|---------|---------------|--------|---------|--------|---------|-------|--------|
| forwarding     | inet4 | 4996253 | 5345788       | -6.5%  | 4833007 | +3.4%  | 4729216 | +5.6% | 2.3%   |
| forwarding     | inet6 | 3263970 | 3749039       | -12.9% | 3165858 | +3.1%  | 3067944 | +6.4% | 1.2%   |
| ipf-stateful   | inet4 | 658176  | 673479        | -2.3%  | 647240  | +1.7%  | 663534  | -0.8% | 3.4%   |
| ipf-stateful   | inet6 | 805295  | 868954        | -7.3%  | 750566  | +7.3%  | 809104  | -0.5% | 5.4%   |
| ipf-stateless  | inet4 | 1026707 | 1054289       | -2.6%  | 1017320 | +0.9%  | 1055472 | -2.7% | 0.7%   |
| ipf-stateless  | inet6 | 955763  | 1006226       | -5.0%  | 918516  | +4.1%  | 962342  | -0.7% | 1.0%   |
| ipfw-stateful  | inet4 | 2781149 | 2988744       | -6.9%  | 2563858 | +8.5%  | 2780069 | +0.0% | 1.2%   |
| ipfw-stateful  | inet6 | 1747740 | 1941865       | -10.0% | 1583631 | +10.4% | 1769754 | -1.2% | 7.9%   |
| ipfw-stateless | inet4 | 3388546 | 3788721       | -10.6% | 3260122 | +3.9%  | 3487345 | -2.8% | 1.8%   |
| ipfw-stateless | inet6 | 2437182 | 2640295       | -7.7%  | 2149666 | +13.4% | 2358686 | +3.3% | 1.6%   |
| pf-stateful    | inet4 | 1756213 | 1997348       | -12.1% | 1613034 | +8.9%  | 1804530 | -2.7% | 0.9%   |
| pf-stateful    | inet6 | 1238840 | 1409374       | -12.1% | 1113159 | +11.3% | 1220113 | +1.5% | 0.7%   |
| pf-stateless   | inet4 | 1493299 | 1735431       | -14.0% | 1293426 | +15.5% | 1548077 | -3.5% | 0.7%   |
| pf-stateless   | inet6 | 1032713 | 1165548       | -11.4% | 935291  | +10.4% | 1048978 | -1.6% | 0.6%   |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread
comes from the first iteration (1879085 pps); the other four are within 1.2%.

## Observations

The new tx path does not replace mp_ring on the 82599 either, but the loss is
smaller than on the APU2: every data point is below the 2.4 image with
mp_ring, by 2.3% to 14.0% (11.2% to 27.4% on the APU2). pf loses the most
(-11.4% to -14.0%), then forwarding inet6 (-12.9%) and ipfw (-6.9% to
-10.6%); ipf loses 2.3% to 7.3%.

It stays faster than the stock 2.4 image (simple_tx) on every data point
(+0.9% to +15.5%) and within 3.5% of 2.3 on every data point, above it for
forwarding (+5.6% inet4, +6.4% inet6).

Limits: n316981 is about 550 commits newer than n316428, and the new iflib
tunables were left at their default.

## CPU profiles

[`PMC/`](PMC/) holds hwpmc profiles of this kernel (event
`cpu_clk_unhalted.core_p`, folded call graphs and flamegraphs), taken below
saturation with [`PMC/profile10g.sh`](PMC/profile10g.sh): pkt-gen `-R` at the
offered rate below, pmcstat started 12 s into the blast for 30 s, output on a
tmpfs. The receiver got the offered rate on every capture. They feed the
generic call graph of
[`fbsd16-n316981.BSDRP.cdsort-generic`](../fbsd16-n316981.BSDRP.cdsort-generic/README.md).

| profile              | offered   | non-idle samples | in firewall | top leaf          | flamegraph |
|----------------------|-----------|------------------|-------------|-------------------|------------|
| forwarding           | 1900 Kpps | 5838947          | 0.0%        | `iflib_transmit`  | [svg](PMC/forwarding.svg) |
| forwarding inet6     | 1500 Kpps | 6787718          | 0.0%        | `iflib_transmit`  | [svg](PMC/forwarding.inet6.svg) |
| ipf-stateful         | 200 Kpps  | 3848843          | 75.1%       | `ipf_matchsrcdst` | [svg](PMC/ipf-stateful.svg) |
| ipf-stateless        | 420 Kpps  | 5304851          | 67.4%       | `lock_delay`      | [svg](PMC/ipf-stateless.svg) |
| ipfw-stateful        | 1100 Kpps | 5699565          | 28.2%       | `ipfw_chk`        | [svg](PMC/ipfw-stateful.svg) |
| ipfw-stateless       | 1400 Kpps | 6105806          | 18.7%       | `ipfw_chk`        | [svg](PMC/ipfw-stateless.svg) |
| ipfw-stateless inet6 | 1050 Kpps | 6348497          | 14.7%       | `ipfw_chk`        | [svg](PMC/ipfw-stateless.inet6.svg) |
| pf-stateful          | 720 Kpps  | 6564514          | 50.4%       | `pf_find_state`   | [svg](PMC/pf-stateful.svg) |
| pf-stateless         | 620 Kpps  | 6093051          | 50.5%       | `pf_test`         | [svg](PMC/pf-stateless.svg) |

"in firewall" is the share of non-idle samples whose stack passes through
`pfil_*`, `ipf_*`/`fr_check`, `ipfw_chk`/`ipfw_check_packet` or `pf_test`.
Profiles are inet4 unless marked inet6.

The bench log is [`../run-n316981.log`](../run-n316981.log).
