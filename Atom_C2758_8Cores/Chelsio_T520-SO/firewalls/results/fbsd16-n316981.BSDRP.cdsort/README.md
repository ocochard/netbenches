# Impact of firewalls on forwarding performance, FreeBSD n316981 with the APU2 call-graph (cdsort) function order

The n316981 image kernel relinked with the function order computed by lld
cdsort from APU2 profiles only. It is the kernel of the APU2 set
[`fbsd16-n316981.BSDRP.cdsort`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md),
which describes the call graph and the link. This set tests what that kernel
costs a machine whose driver was not profiled, against the
[generic kernel](../fbsd16-n316981.BSDRP.cdsort-generic/README.md) ordered from
a call graph merged from the three platforms. The same kernel was benched on
the [Intel 82599](../../../../Intel_82599/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md).

In this layout the cxgbe per-packet functions are far from the start of
`.text` (`service_iq_fl` at +0x2858b0, `eth_tx` at +0x28a1e0), while the igb path fits in the first 28 KB.

The kernel was copied over the image kernel on the n316981 partition; the
rest of the image and the config sets ([`configs/`](../../configs/)) are as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Chelsio T520-SO (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    kernel relinked with the APU2 call-graph order (`kern.build_id`
    297cb0966b40e4af0667fc5ef375fdf2f61d4fca), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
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
| forwarding     | inet4 | 5823484 | 5856008 | -0.6% | 5705484 | +2.1% | 5950007 | -2.1% | 5555293 | +4.8% | 10.1% |
| forwarding     | inet6 | 5450286 | 5365212 | +1.6% | 5373882 | +1.4% | 5262030 | +3.6% | 5066834 | +7.6% | 7.6% |
| ipf-stateful   | inet4 | 647156 | 651085 | -0.6% | 654846 | -1.2% | 660388 | -2.0% | 644450 | +0.4% | 3.2% |
| ipf-stateful   | inet6 | 879009 | 930340 | -5.5% | 913378 | -3.8% | 905412 | -2.9% | 884726 | -0.6% | 3.5% |
| ipf-stateless  | inet4 | 1085004 | 1080592 | +0.4% | 1116112 | -2.8% | 1095519 | -1.0% | 1086712 | -0.2% | 2.4% |
| ipf-stateless  | inet6 | 1076566 | 1078436 | -0.2% | 1092820 | -1.5% | 1081268 | -0.4% | 1061925 | +1.4% | 1.7% |
| ipfw-stateful  | inet4 | 3266306 | 3268422 | -0.1% | 3384389 | -3.5% | 3371270 | -3.1% | 3195142 | +2.2% | 11.8% |
| ipfw-stateful  | inet6 | 2654472 | 2799940 | -5.2% | 2889202 | -8.1% | 2923937 | -9.2% | 2849928 | -6.9% | 8.0% |
| ipfw-stateless | inet4 | 3989512 | 4236756 | -5.8% | 4327068 | -7.8% | 4310537 | -7.4% | 4042203 | -1.3% | 12.3% |
| ipfw-stateless | inet6 | 3724874 | 3807717 | -2.2% | 3508535 | +6.2% | 3736330 | -0.3% | 3875365 | -3.9% | 8.6% |
| pf-stateful    | inet4 | 1949978 | 1944429 | +0.3% | 1849595 | +5.4% | 1909237 | +2.1% | 1704808 | +14.4% | 1.9% |
| pf-stateful    | inet6 | 1632654 | 1666548 | -2.0% | 1685016 | -3.1% | 1626280 | +0.4% | 1686950 | -3.2% | 1.8% |
| pf-stateless   | inet4 | 1561360 | 1471646 | +6.1% | 1562056 | -0.0% | 1564661 | -0.2% | 1387331 | +12.5% | 2.1% |
| pf-stateless   | inet6 | 1234977 | 1297876 | -4.8% | 1342896 | -8.0% | 1304248 | -5.3% | 1288081 | -4.1% | 0.4% |

The "2.4 + mp_ring" column is the 2.4 ordered image; the mp_ring setting is
inert on cxgbe. Spread is (max-min) over median for this run. As in the
earlier T520 sets, forwarding (5.39 to 5.97 Mpps inet4), ipfw-stateful
(2.99 to 3.38 Mpps inet4, 2.49 to 2.71 Mpps inet6) and ipfw-stateless (3.76
to 4.25 Mpps inet4, one iteration at 3.41 Mpps inet6) vary from one
iteration to the next.

## Observations

Against the image kernel with the old order list, 8 of 14 data points are
within 2.2%, pf-stateless inet4 is faster (+6.1%) and five are slower:
ipfw-stateless inet4 (-5.8%, 12.3% spread), ipf-stateful inet6 (-5.5%),
ipfw-stateful inet6 (-5.2%, 8.0% spread), pf-stateless inet6 (-4.8%, 0.4%
spread) and pf-stateful inet6 (-2.0%). The pf-stateless inet6 loss is the
clearest; the ipfw ones are within the iteration-to-iteration range of this
card.

Against the generic kernel it is slower on 9 of 14 data points (down to
-8.1%, ipfw-stateful inet6) and faster on ipfw-stateless inet6 (+6.2%),
pf-stateful inet4 (+5.4%), forwarding inet4 (+2.1%) and inet6 (+1.4%).

The bench log is [`../run-n316981-cdsort-apu.log`](../run-n316981-cdsort-apu.log).
