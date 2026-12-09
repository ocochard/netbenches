# Impact of firewalls on forwarding performance, FreeBSD n316981 with a generic call-graph (cdsort) function order

The n316981 image kernel relinked with a function order computed by lld
cdsort from a call graph merged from three platforms (APU2 / igb, this Atom
C2758 with an Intel 82599 / ix and with a Chelsio T520 / cxgbe). The kernel,
the call graph and how it was built are described in the APU2 set
[`fbsd16-n316981.BSDRP.cdsort-generic`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md).
The same kernel was benched on the [APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md) and the [Chelsio T520](../../../../Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md).

The kernel was copied over the image kernel on the n316981 partition; the
rest of the image and the config sets ([`configs/`](../../configs/)) are as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    kernel relinked with the generic call-graph order (`kern.build_id`
    cb205086545dc2f9d081c17cdfce21e595b30627), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded this build-id before traffic
(`RAW/*.before`).

# Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, generic cdsort call-graph order](graph.png)

Against the n316981 image, 2.3 and the 2.4 image with function ordering
(data in `compare-inet4.data` / `compare-inet6.data`, plot with
`gnuplot compare.plt`):

![inet4: n316981 generic cdsort vs n316981 image, BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 generic cdsort vs n316981 image, BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps), against the n316981 image
([`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md)), the 2.4 image
with function ordering and mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | this kernel | n316981 image | delta | 2.4 + mp_ring | delta | 2.3 | delta | spread |
|----------------|-------|-------------|---------------|-------|---------------|-------|-----|-------|--------|
| forwarding     | inet4 | 4970497 | 4996253 | -0.5% | 5345788 | -7.0% | 4729216 | +5.1% | 1.7% |
| forwarding     | inet6 | 3423256 | 3263970 | +4.9% | 3749039 | -8.7% | 3067944 | +11.6% | 1.9% |
| ipf-stateful   | inet4 | 665119 | 658176 | +1.1% | 673479 | -1.2% | 663534 | +0.2% | 1.3% |
| ipf-stateful   | inet6 | 824362 | 805295 | +2.4% | 868954 | -5.1% | 809104 | +1.9% | 5.5% |
| ipf-stateless  | inet4 | 1036464 | 1026707 | +1.0% | 1054289 | -1.7% | 1055472 | -1.8% | 3.3% |
| ipf-stateless  | inet6 | 966430 | 955763 | +1.1% | 1006226 | -4.0% | 962342 | +0.4% | 2.5% |
| ipfw-stateful  | inet4 | 2723288 | 2781149 | -2.1% | 2988744 | -8.9% | 2780069 | -2.0% | 2.2% |
| ipfw-stateful  | inet6 | 1851424 | 1747740 | +5.9% | 1941865 | -4.7% | 1769754 | +4.6% | 8.6% |
| ipfw-stateless | inet4 | 3515110 | 3388546 | +3.7% | 3788721 | -7.2% | 3487345 | +0.8% | 2.2% |
| ipfw-stateless | inet6 | 2504346 | 2437182 | +2.8% | 2640295 | -5.1% | 2358686 | +6.2% | 2.2% |
| pf-stateful    | inet4 | 1749592 | 1756213 | -0.4% | 1997348 | -12.4% | 1804530 | -3.0% | 1.6% |
| pf-stateful    | inet6 | 1293849 | 1238840 | +4.4% | 1409374 | -8.2% | 1220113 | +6.0% | 1.2% |
| pf-stateless   | inet4 | 1531912 | 1493299 | +2.6% | 1735431 | -11.7% | 1548077 | -1.0% | 1.0% |
| pf-stateless   | inet6 | 1060202 | 1032713 | +2.7% | 1165548 | -9.0% | 1048978 | +1.1% | 0.4% |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread comes from the first iteration (1977910 pps); the other four are within 1.9%.

## Observations

The generic order helps the 82599 a little. Against the image kernel with the
old order list it is faster on 11 of 14 data points (+1.0% to +5.9%, inet6
the most: forwarding +4.9%, ipfw-stateful +5.9%, pf-stateful +4.4%); the three
others are -0.4% to -2.1% (forwarding inet4, ipfw-stateful inet4, pf-stateful
inet4).

It recovers only part of the mp_ring loss: every data point stays below the
2.4 image with mp_ring (-1.2% to -12.4%). Against 2.3 it is within 3.0% or
above on every data point (forwarding inet6 +11.6%).

The bench log is [`../run-n316981-cdsort-generic.log`](../run-n316981-cdsort-generic.log).
