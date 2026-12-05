# Impact of firewalls on forwarding performance, BSDRP image with function ordering and mp_ring by default

Validation of the BSDRP build after commit
[425460b](https://github.com/ocochard/BSDRP/commit/425460b), which makes the
two BSDRP 2.4 fixes the default:

  - the amd64 kernel is linked with `-ffunction-sections` and the generic
    function order list (`BSDRP/kernels/amd64.function-order`, the same 119
    functions as the hand-built kernel of
    [`fbsd16-n316428.BSDRP.2.4.generic-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.generic-ordering.prefer_mpring/README.md));
  - `/boot/loader.conf.local` sets `net.iflib.prefer_mpring="1"`.

Unlike the previous sets, which swapped only the kernel, this one flashed the
full upgrade image produced by `make` in the BSDRP repository (image version
2.4, FreeBSD n316428). The config sets replace `/boot/loader.conf.local`, so
they are the same as for the generic-ordering set: the unchanged
[`configs/`](../../configs/) with `net.iflib.prefer_mpring="1"` appended,
matching the new image default (example set in [`configs/`](configs/)).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - BSDRP image built from BSDRP 425460b, FreeBSD 16-CURRENT n316428,
    BSDRP-AMD64 kernel (`kern.build_id` 2a7cbcbea10432f434ba6725c5ffaaab3e4eda65),
    no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate, 60 B frames)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded, before traffic, this build-id,
`net.iflib.prefer_mpring: 1` and `dev.ix.0.iflib.simple_tx: 0`
(`RAW/*.before`).

Before benching, the image's kernel was checked: all 119 listed functions are
present, the block starts at the beginning of `.text` with `ip_tryforward`,
`ether_output`, `lock_delay`, `ip_input`, ... and spans 86.6 KB. The only
functions out of list order are assembler ones (`doreti`, the `mem*`
variants), which move with their whole source file.

# Results

## Graph

![Impact of enabling firewalls on forwarding performance, BSDRP image built from 425460b](graph.png)

Against 2.3 and the stock 2.4 image, side by side (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet6.png)

## Against the hand-built ordered kernel, stock 2.4 and 2.3

Median values (pps), against
[`fbsd16-n316428.BSDRP.2.4.generic-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.generic-ordering.prefer_mpring/README.md)
(GEN + mp_ring),
[`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md) (stock
2.4) and [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md):

| configuration  | AF    | this image | GEN + mp_ring | delta | 2.4     | delta  | 2.3     | delta  | spread |
|----------------|-------|------------|---------------|-------|---------|--------|---------|--------|--------|
| forwarding     | inet4 | 5345788    | 5278053       | +1.3% | 4833007 | +10.6% | 4729215 | +13.0% | 1.4%   |
| forwarding     | inet6 | 3749039    | 3709796       | +1.1% | 3165858 | +18.4% | 3067944 | +22.2% | 2.6%   |
| ipf-stateful   | inet4 | 673479     | 688476        | -2.2% | 647239  | +4.1%  | 663534  | +1.5%  | 4.3%   |
| ipf-stateful   | inet6 | 868954     | 899780        | -3.4% | 750565  | +15.8% | 809104  | +7.4%  | 4.3%   |
| ipf-stateless  | inet4 | 1054289    | 1056292       | -0.2% | 1017319 | +3.6%  | 1055472 | -0.1%  | 2.1%   |
| ipf-stateless  | inet6 | 1006226    | 1002419       | +0.4% | 918516  | +9.5%  | 962341  | +4.6%  | 1.4%   |
| ipfw-stateful  | inet4 | 2988744    | 2966760       | +0.7% | 2563858 | +16.6% | 2780069 | +7.5%  | 2.8%   |
| ipfw-stateful  | inet6 | 1941865    | 1937487       | +0.2% | 1583631 | +22.6% | 1769754 | +9.7%  | 10.0%  |
| ipfw-stateless | inet4 | 3788721    | 3779358       | +0.2% | 3260122 | +16.2% | 3487345 | +8.6%  | 1.8%   |
| ipfw-stateless | inet6 | 2640295    | 2629523       | +0.4% | 2149666 | +22.8% | 2358686 | +11.9% | 0.5%   |
| pf-stateful    | inet4 | 1997348    | 2001078       | -0.2% | 1613034 | +23.8% | 1804530 | +10.7% | 1.3%   |
| pf-stateful    | inet6 | 1409374    | 1412653       | -0.2% | 1113159 | +26.6% | 1220113 | +15.5% | 1.6%   |
| pf-stateless   | inet4 | 1735431    | 1733186       | +0.1% | 1293426 | +34.2% | 1548077 | +12.1% | 0.5%   |
| pf-stateless   | inet6 | 1165548    | 1166607       | -0.1% | 935291  | +24.6% | 1048978 | +11.1% | 0.7%   |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread
comes from one run at 2.115 Mpps; the other four are between 1.921 and 1.956
Mpps.

## Observations

The image the BSDRP build now produces performs like the hand-built ordered
kernel with mp_ring: within 1.3% on 12 of the 14 data points. It is faster
than the stock 2.4 image on every data point (+3.6% to +34.2%) and at or above
2.3 on every data point (-0.1% to +22.2%).

ipf-stateful is 2.2% (inet4) and 3.4% (inet6) below the hand-built kernel.
That configuration is the noisiest of the sweep (7.0% spread on inet6 in the
GEN + mp_ring set, 4.3% here). The two kernels may also differ in source: this
image includes BSDRP commit f467f0c (ECMP hash patch rework), and whether the
hand-built kernel did was not recorded. The difference has not been traced.

The bench log is [`../run-2.4-bsdrp-ordered.log`](../run-2.4-bsdrp-ordered.log).
