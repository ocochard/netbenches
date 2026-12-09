# Impact of firewalls on forwarding performance, FreeBSD n316981 with the APU2 call-graph (cdsort) function order

The n316981 image kernel relinked with the function order computed by lld
cdsort from APU2 profiles only. It is the kernel of the APU2 set
[`fbsd16-n316981.BSDRP.cdsort`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md),
which describes the call graph and the link. This set tests what that kernel
costs a machine whose driver was not profiled, against the
[generic kernel](../fbsd16-n316981.BSDRP.cdsort-generic/README.md) ordered from
a call graph merged from the three platforms. The same kernel was benched on
the [Chelsio T520](../../../../Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md).

In this layout the ix per-packet functions are far from the start of
`.text` (`ixgbe_isc_txd_encap` at +0x36d930, `ixgbe_isc_rxd_pkt_get` at +0x36dd60), while the igb path fits in the first 28 KB.

The kernel was copied over the image kernel on the n316981 partition; the
rest of the image and the config sets ([`configs/`](../../configs/)) are as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    kernel relinked with the APU2 call-graph order (`kern.build_id`
    297cb0966b40e4af0667fc5ef375fdf2f61d4fca), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded this build-id before traffic
(`RAW/*.before`).

# Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, APU2 cdsort call-graph order](graph.png)

Against the n316981 image, the generic cdsort kernel, 2.3 and the 2.4 image
with function ordering (data in `compare-inet4.data` /
`compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: n316981 APU2 and generic cdsort vs n316981 image, BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 APU2 and generic cdsort vs n316981 image, BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps), against the n316981 image
([`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md)), the generic
cdsort kernel
([`fbsd16-n316981.BSDRP.cdsort-generic`](../fbsd16-n316981.BSDRP.cdsort-generic/README.md)),
the 2.4 image with function ordering and mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | this kernel | n316981 image | delta | cdsort generic | delta | 2.4 + mp_ring | delta | 2.3 | delta | spread |
|----------------|-------|-------------|---------------|-------|----------------|-------|---------------|-------|-----|-------|--------|
| forwarding     | inet4 | 4885048 | 4996253 | -2.2% | 4970497 | -1.7% | 5345788 | -8.6% | 4729216 | +3.3% | 1.8% |
| forwarding     | inet6 | 3264760 | 3263970 | +0.0% | 3423256 | -4.6% | 3749039 | -12.9% | 3067944 | +6.4% | 0.6% |
| ipf-stateful   | inet4 | 663275 | 658176 | +0.8% | 665119 | -0.3% | 673479 | -1.5% | 663534 | -0.0% | 1.9% |
| ipf-stateful   | inet6 | 808442 | 805295 | +0.4% | 824362 | -1.9% | 868954 | -7.0% | 809104 | -0.1% | 3.8% |
| ipf-stateless  | inet4 | 1024069 | 1026707 | -0.3% | 1036464 | -1.2% | 1054289 | -2.9% | 1055472 | -3.0% | 1.2% |
| ipf-stateless  | inet6 | 950668 | 955763 | -0.5% | 966430 | -1.6% | 1006226 | -5.5% | 962342 | -1.2% | 2.0% |
| ipfw-stateful  | inet4 | 2752237 | 2781149 | -1.0% | 2723288 | +1.1% | 2988744 | -7.9% | 2780069 | -1.0% | 1.2% |
| ipfw-stateful  | inet6 | 1652145 | 1747740 | -5.5% | 1851424 | -10.8% | 1941865 | -14.9% | 1769754 | -6.6% | 8.1% |
| ipfw-stateless | inet4 | 3543719 | 3388546 | +4.6% | 3515110 | +0.8% | 3788721 | -6.5% | 3487345 | +1.6% | 2.1% |
| ipfw-stateless | inet6 | 2276823 | 2437182 | -6.6% | 2504346 | -9.1% | 2640295 | -13.8% | 2358686 | -3.5% | 1.1% |
| pf-stateful    | inet4 | 1817270 | 1756213 | +3.5% | 1749592 | +3.9% | 1997348 | -9.0% | 1804530 | +0.7% | 2.6% |
| pf-stateful    | inet6 | 1262250 | 1238840 | +1.9% | 1293849 | -2.4% | 1409374 | -10.4% | 1220113 | +3.5% | 1.0% |
| pf-stateless   | inet4 | 1534174 | 1493299 | +2.7% | 1531912 | +0.1% | 1735431 | -11.6% | 1548077 | -0.9% | 1.0% |
| pf-stateless   | inet6 | 1029691 | 1032713 | -0.3% | 1060202 | -2.9% | 1165548 | -11.7% | 1048978 | -1.8% | 0.6% |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread
comes from the first iteration (1781168 pps); the other four are within 0.7%,
as with the image and the generic kernel.

## Observations

The APU2 order costs the 82599 little against the image kernel with the old
order list: 9 of 14 data points are within 2.2%, three are faster
(ipfw-stateless inet4 +4.6%, pf-stateful inet4 +3.5%, pf-stateless inet4
+2.7%) and two are slower, both ipfw inet6 (ipfw-stateless -6.6% with a 1.1%
spread, ipfw-stateful -5.5%).

Against the generic kernel it is slower on 10 of 14 data points, mostly inet6
(ipfw-stateful -10.8%, ipfw-stateless -9.1%, forwarding -4.6%), and faster on
pf-stateful inet4 (+3.9%), ipfw-stateful inet4 (+1.1%), ipfw-stateless inet4
(+0.8%) and pf-stateless inet4 (+0.1%). The generic order gains on the 82599
come mostly from inet6, which the APU2 graph did not profile.

Every data point stays below the 2.4 image with mp_ring (-1.5% to -14.9%),
as with the image (-2.3% to -14.0%).

The bench log is [`../run-n316981-cdsort-apu.log`](../run-n316981-cdsort-apu.log).
