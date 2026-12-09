# Impact of firewalls on forwarding performance, FreeBSD n316981 with a generic call-graph (cdsort) function order

The n316981 image kernel relinked with a function order computed by lld
cdsort from a call graph merged from three platforms (APU2 / igb, this Atom
C2758 with an Intel 82599 / ix and with a Chelsio T520 / cxgbe). The kernel,
the call graph and how it was built are described in the APU2 set
[`fbsd16-n316981.BSDRP.cdsort-generic`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md).
The same kernel was benched on the [APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md) and the [Intel 82599](../../../../Intel_82599/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md).

The kernel was copied over the image kernel on the n316981 partition; the
rest of the image and the config sets ([`configs/`](../../configs/)) are as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Chelsio T520-SO (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    kernel relinked with the generic call-graph order (`kern.build_id`
    cb205086545dc2f9d081c17cdfce21e595b30627), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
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
| forwarding     | inet4 | 5705484 | 5856008 | -2.6% | 5950007 | -4.1% | 5555293 | +2.7% | 14.2% |
| forwarding     | inet6 | 5373882 | 5365212 | +0.2% | 5262030 | +2.1% | 5066834 | +6.1% | 4.4% |
| ipf-stateful   | inet4 | 654846 | 651085 | +0.6% | 660388 | -0.8% | 644450 | +1.6% | 4.1% |
| ipf-stateful   | inet6 | 913378 | 930340 | -1.8% | 905412 | +0.9% | 884726 | +3.2% | 4.1% |
| ipf-stateless  | inet4 | 1116112 | 1080592 | +3.3% | 1095519 | +1.9% | 1086712 | +2.7% | 2.6% |
| ipf-stateless  | inet6 | 1092820 | 1078436 | +1.3% | 1081268 | +1.1% | 1061925 | +2.9% | 0.6% |
| ipfw-stateful  | inet4 | 3384389 | 3268422 | +3.5% | 3371270 | +0.4% | 3195142 | +5.9% | 2.7% |
| ipfw-stateful  | inet6 | 2889202 | 2799940 | +3.2% | 2923937 | -1.2% | 2849928 | +1.4% | 4.8% |
| ipfw-stateless | inet4 | 4327068 | 4236756 | +2.1% | 4310537 | +0.4% | 4042203 | +7.0% | 9.9% |
| ipfw-stateless | inet6 | 3508535 | 3807717 | -7.9% | 3736330 | -6.1% | 3875365 | -9.5% | 5.8% |
| pf-stateful    | inet4 | 1849595 | 1944429 | -4.9% | 1909237 | -3.1% | 1704808 | +8.5% | 2.4% |
| pf-stateful    | inet6 | 1685016 | 1666548 | +1.1% | 1626280 | +3.6% | 1686950 | -0.1% | 0.8% |
| pf-stateless   | inet4 | 1562056 | 1471646 | +6.1% | 1564661 | -0.2% | 1387331 | +12.6% | 1.2% |
| pf-stateless   | inet6 | 1342896 | 1297876 | +3.5% | 1304248 | +3.0% | 1288081 | +4.3% | 0.7% |

Spread is (max-min) over median for this run. Forwarding inet4 is bimodal on both n316981 kernels (5.38 to 6.19 Mpps here, 5.59 to 6.03 Mpps on the image), so its -2.6% is within noise. ipfw-stateless inet4 has one iteration at 3.94 Mpps; the other four are between 4.21 and 4.37 Mpps.

## Observations

Mixed on the T520. Against the image kernel it is faster on 10 of 14 data
points (+0.2% to +6.1%: pf-stateless inet4 +6.1%, ipfw-stateful +3.2% to
+3.5%, ipf-stateless inet4 +3.3%). Two points are clearly slower:
ipfw-stateless inet6 (-7.9%, all five iterations below the image's lowest)
and pf-stateful inet4 (-4.9%); ipf-stateful inet6 (-1.8%) and forwarding inet4
(-2.6%) are within their noise.

Against the 2.4 ordered image, whose kernel differs only by layout and the
n316428 to n316981 changes (cxgbe does not use iflib), it ranges from -6.1%
to +3.6%, and against 2.3 from -9.5% (ipfw-stateless inet6) to +12.6%.

The bench log is [`../run-n316981-cdsort-generic.log`](../run-n316981-cdsort-generic.log).
