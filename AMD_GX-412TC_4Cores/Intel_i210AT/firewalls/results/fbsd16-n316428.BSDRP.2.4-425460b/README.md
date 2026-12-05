# Impact of firewalls on forwarding performance, BSDRP image with function ordering and mp_ring by default

Validation of the BSDRP build after commit
[425460b](https://github.com/ocochard/BSDRP/commit/425460b), which makes the
two BSDRP 2.4 fixes the default:

  - the amd64 kernel is linked with `-ffunction-sections` and the generic
    function order list (`BSDRP/kernels/amd64.function-order`, the same 119
    functions as the hand-built kernel of
    [`fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md));
  - `/boot/loader.conf.local` sets `net.iflib.prefer_mpring="1"`.

Unlike the previous APU2 sets, which swapped only the kernel, this one flashed
the full upgrade image produced by `make` in the BSDRP repository (image
version 2.4, FreeBSD n316428). It is the same image as the 82599 set
[`Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4-425460b`](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4-425460b/README.md).
The config sets replace `/boot/loader.conf.local`, so they are the same as for
the function-ordering + mp_ring set: the unchanged [`configs/`](../../configs/)
with `net.iflib.prefer_mpring="1"` appended, matching the new image default
(example set in [`configs/`](configs/)).

  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - BSDRP image built from BSDRP 425460b, FreeBSD 16-CURRENT n316428,
    BSDRP-AMD64 kernel (`kern.build_id` 2a7cbcbea10432f434ba6725c5ffaaab3e4eda65),
    no option RSS
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1, as for the other APU2 sets, with the same link-state
    `IS_DUT_ONLINE_CMD` as the function-ordering sets

Every one of the 70 iterations recorded, before traffic, this build-id,
`net.iflib.prefer_mpring: 1` and `dev.igb.1.iflib.simple_tx: 0`
(`RAW/*.before`).

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, BSDRP image built from 425460b](graph.png)

Against 2.3 and the stock 2.4 image, side by side (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 image with function ordering](compare-inet6.png)

Median values (pps), against the hand-built function-ordered kernel with
mp_ring
([`fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md)),
the stock 2.4 image ([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)),
the stock 2.4 kernel with mp_ring
([`fbsd16-n316428.BSDRP.2.4.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.prefer_mpring/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | this image | ordered + mp_ring | delta | 2.4    | delta  | 2.4 mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|------------|-------------------|-------|--------|--------|-------------|--------|--------|--------|--------|
| forwarding     | inet4 | 1074588    | 1075530           | -0.1% | 652436 | +64.7% | 846917      | +26.9% | 965776 | +11.3% | 2.0%   |
| forwarding     | inet6 | 995980     | 998826            | -0.3% | 772946 | +28.9% | 865237      | +15.1% | 915611 | +8.8%  | 2.6%   |
| ipf-stateful   | inet4 | 264383     | 266887            | -0.9% | 212079 | +24.7% | 244581      | +8.1%  | 268170 | -1.4%  | 4.7%   |
| ipf-stateful   | inet6 | 276960     | 275507            | +0.5% | 212181 | +30.5% | 252024      | +9.9%  | 275307 | +0.6%  | 3.9%   |
| ipf-stateless  | inet4 | 477697     | 480232            | -0.5% | 324622 | +47.2% | 390238      | +22.4% | 435643 | +9.7%  | 0.7%   |
| ipf-stateless  | inet6 | 382603     | 382860            | -0.1% | 275245 | +39.0% | 333907      | +14.6% | 364259 | +5.0%  | 6.0%   |
| ipfw-stateful  | inet4 | 589170     | 586980            | +0.4% | 388302 | +51.7% | 500180      | +17.8% | 566841 | +3.9%  | 7.2%   |
| ipfw-stateful  | inet6 | 448559     | 447108            | +0.3% | 355535 | +26.2% | 417624      | +7.4%  | 471844 | -4.9%  | 11.0%  |
| ipfw-stateless | inet4 | 753135     | 756014            | -0.4% | 449815 | +67.4% | 605699      | +24.3% | 740992 | +1.6%  | 1.3%   |
| ipfw-stateless | inet6 | 667606     | 668406            | -0.1% | 454780 | +46.8% | 537989      | +24.1% | 676658 | -1.3%  | 0.5%   |
| pf-stateful    | inet4 | 307538     | 306968            | +0.2% | 226989 | +35.5% | 275268      | +11.7% | 304591 | +1.0%  | 1.0%   |
| pf-stateful    | inet6 | 296323     | 295612            | +0.2% | 221137 | +34.0% | 276914      | +7.0%  | 309438 | -4.2%  | 1.4%   |
| pf-stateless   | inet4 | 268878     | 269605            | -0.3% | 205007 | +31.2% | 258187      | +4.1%  | 278955 | -3.6%  | 0.5%   |
| pf-stateless   | inet6 | 260787     | 260327            | +0.2% | 190952 | +36.6% | 236337      | +10.3% | 268687 | -2.9%  | 0.3%   |

Spread is (max-min) over median for this run. The ipfw-stateful spread comes
from the first iteration of each family (628557 pps inet4, 489506 pps inet6);
the other four are within 0.7% (inet4) and 2.1% (inet6). The ipf-stateless
inet6 spread comes from one iteration at 362086 pps; the other four are
between 382 and 385 Kpps.

## Observations

The image the BSDRP build now produces performs like the hand-built ordered
kernel with mp_ring: every data point is within 1% (-0.9% to +0.5%). It is
faster than the stock 2.4 image on every data point (+24.7% to +67.4%).

Against 2.3 the picture is unchanged from the hand-built kernel: forwarding
(+11.3% inet4, +8.8% inet6), ipf-stateless and ipfw-stateful inet4 are above,
ipf-stateful, ipfw-stateless and pf-stateful inet4 are level, and pf (both
families except pf-stateful inet4) plus ipfw-stateful inet6 stay 3 to 5%
below.

The ipf-stateful drop seen on the 82599 with this image (-2.2% inet4, -3.4%
inet6 against the hand-built kernel) does not reproduce here (-0.9% inet4,
+0.5% inet6), which points to run-to-run noise on that platform rather than a
difference between the two kernels.

The bench log is [`../run-2.4-bsdrp-ordered.log`](../run-2.4-bsdrp-ordered.log).
