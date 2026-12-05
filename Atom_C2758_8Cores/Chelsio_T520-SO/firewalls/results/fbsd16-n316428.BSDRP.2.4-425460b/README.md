# Impact of firewalls on forwarding performance, BSDRP image with function ordering and mp_ring by default

Validation of the BSDRP build after commit
[425460b](https://github.com/ocochard/BSDRP/commit/425460b), which makes the
two BSDRP 2.4 fixes the default:

  - the amd64 kernel is linked with `-ffunction-sections` and the generic
    function order list (`BSDRP/kernels/amd64.function-order`, the same 119
    functions as the hand-built kernel of
    [`fbsd16-n316428.BSDRP.2.4.generic-ordering`](../fbsd16-n316428.BSDRP.2.4.generic-ordering/README.md));
  - `/boot/loader.conf.local` sets `net.iflib.prefer_mpring="1"`. cxgbe is not
    an iflib driver, so this setting has no effect on this NIC.

Unlike the previous sets, which swapped only the kernel, this one flashed the
full upgrade image produced by `make` in the BSDRP repository (image version
2.4, FreeBSD n316428). It is the same image as the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4-425460b/README.md)
and [Intel 82599](../../../../Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4-425460b/README.md)
sets. The config sets replace `/boot/loader.conf.local`, so they are the
unchanged [`configs/`](../../configs/) with `net.iflib.prefer_mpring="1"`
appended, matching the new image default (example set in
[`configs/`](configs/)).

Lab:
  - [SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)](https://www.supermicro.com/en/products/system/1U/5018/SYS-5018A-FTN4.cfm)
  - Chelsio T520-SO (10-Gigabit)
  - BSDRP image built from BSDRP 425460b, FreeBSD 16-CURRENT n316428,
    BSDRP-AMD64 kernel (`kern.build_id` 2a7cbcbea10432f434ba6725c5ffaaab3e4eda65),
    no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded, before traffic, this build-id and
`net.iflib.prefer_mpring: 1` (`RAW/*.before`).

# Results

## Graph

![Impact of enabling firewalls on forwarding performance, BSDRP image built from 425460b](graph.png)

Against 2.3 and the stock 2.4 image, side by side (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet6.png)

## Against the hand-built ordered kernel, stock 2.4 and 2.3

Median values (pps), against
[`fbsd16-n316428.BSDRP.2.4.generic-ordering`](../fbsd16-n316428.BSDRP.2.4.generic-ordering/README.md)
(hand-built kernel with the same generic order),
[`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md) (stock
2.4) and [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md):

| configuration  | AF    | this image | hand-built ordered | delta | 2.4     | delta  | 2.3     | delta  | spread |
|----------------|-------|------------|--------------------|-------|---------|--------|---------|--------|--------|
| forwarding     | inet4 | 5950007    | 5871414            | +1.3% | 5650659 | +5.3%  | 5555293 | +7.1%  | 4.5%   |
| forwarding     | inet6 | 5262030    | 5276222            | -0.3% | 5251403 | +0.2%  | 5066834 | +3.9%  | 2.3%   |
| ipf-stateful   | inet4 | 660387     | 650326             | +1.5% | 645400  | +2.3%  | 644450  | +2.5%  | 1.8%   |
| ipf-stateful   | inet6 | 905411     | 926431             | -2.3% | 857243  | +5.6%  | 884726  | +2.3%  | 7.4%   |
| ipf-stateless  | inet4 | 1095519    | 1089956            | +0.5% | 1085076 | +1.0%  | 1086712 | +0.8%  | 2.2%   |
| ipf-stateless  | inet6 | 1081268    | 1083558            | -0.2% | 1049143 | +3.1%  | 1061925 | +1.8%  | 1.7%   |
| ipfw-stateful  | inet4 | 3371270    | 3471368            | -2.9% | 2910034 | +15.8% | 3195142 | +5.5%  | 12.4%  |
| ipfw-stateful  | inet6 | 2923937    | 2925505            | -0.1% | 2431457 | +20.3% | 2849927 | +2.6%  | 3.0%   |
| ipfw-stateless | inet4 | 4310537    | 4294354            | +0.4% | 3579167 | +20.4% | 4042203 | +6.6%  | 3.7%   |
| ipfw-stateless | inet6 | 3736330    | 3806491            | -1.8% | 3246581 | +15.1% | 3875365 | -3.6%  | 2.4%   |
| pf-stateful    | inet4 | 1909237    | 1904596            | +0.2% | 1605145 | +18.9% | 1704808 | +12.0% | 2.4%   |
| pf-stateful    | inet6 | 1626280    | 1626157            | +0.0% | 1414968 | +14.9% | 1686950 | -3.6%  | 1.0%   |
| pf-stateless   | inet4 | 1564661    | 1567138            | -0.2% | 1295067 | +20.8% | 1387331 | +12.8% | 1.6%   |
| pf-stateless   | inet6 | 1304248    | 1308356            | -0.3% | 1156755 | +12.8% | 1288081 | +1.3%  | 0.6%   |

Spread is (max-min) over median for this run. The ipfw-stateful inet4 spread
comes from one iteration at 3033582 pps; the other four are between 3.29 and
3.45 Mpps. The forwarding inet4 spread comes from the first two iterations
(5.74 and 5.79 Mpps); the other three are between 5.95 and 6.01 Mpps.

## Observations

The image the BSDRP build now produces performs like the hand-built ordered
kernel: 11 of the 14 data points are within 1.5%, and the three others
(ipf-stateful inet6 -2.3%, ipfw-stateful inet4 -2.9%, ipfw-stateless inet6
-1.8%) are on noisy configurations (7.4% and 12.4% spread) or within the
run-to-run range. It is faster than the stock 2.4 image on every data point
(+0.2% to +20.8%) and at or above 2.3 on 12 of the 14 points. The two below
2.3, ipfw-stateless inet6 and pf-stateful inet6 (both -3.6%), are the same two
points the hand-built kernel left below 2.3.

The bench log is [`../run-2.4-bsdrp-ordered.log`](../run-2.4-bsdrp-ordered.log).
