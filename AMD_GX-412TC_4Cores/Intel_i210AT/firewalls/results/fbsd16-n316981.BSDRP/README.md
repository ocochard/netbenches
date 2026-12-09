# Impact of firewalls on forwarding performance, FreeBSD n316981 (mp_ring removed)

FreeBSD 16-CURRENT n316981 includes the commit removing the iflib mp_ring tx
queuing mechanism ("simple_tx is between just-as-good and 20x cheaper than
mp_ring"). `net.iflib.prefer_mpring` and `tx_abdicate` no longer exist; the tx
path was reworked at the same time, with new tunables (`net.iflib.max_producers`,
`drain_quota`, `drain_quota_thread`, `tx_drain_min_us`, `txbr_size`,
`no_tx_batch`).

This set measures what that means for the APU2, which depended on mp_ring to
get back to 2.3 performance (see
[`fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md)
and the image set
[`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md)).

The full upgrade image `BSDRP-n316981-upgrade-amd64.img` was flashed. Its
kernel is linked with the generic function order list (`.text` starts with
`ip_tryforward`, `ether_output`, `lock_delay`, `ip_input`), so the comparison
with the 425460b image isolates the FreeBSD changes, mostly the tx path. The
config sets are the unchanged [`configs/`](../../configs/): they replace the
image's `/boot/loader.conf.local` and do not set `prefer_mpring`, which would
be inert anyway. All new iflib tunables are at their default.

  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    BSDRP-AMD64 kernel (`kern.build_id` 9410dbd882b2a9fc273b506a2abdeb78afd2f83a),
    no option RSS
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1, as for the other APU2 sets, with the same link-state
    `IS_DUT_ONLINE_CMD` as the function-ordering sets

Every one of the 70 iterations recorded, before traffic, this build-id and
`net.iflib.max_producers: 8`, `drain_quota: 8`, `txbr_size: 1024`,
`no_tx_batch: 0` (`RAW/*.before`).

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316981](graph.png)

Against 2.3, the stock 2.4 image and the 2.4 image with function ordering and
mp_ring, side by side (data in `compare-inet4.data` / `compare-inet6.data`,
plot with `gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 ordered + mp_ring vs n316981](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 ordered + mp_ring vs n316981](compare-inet6.png)

Median values (pps), against the 2.4 image with function ordering and mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md)),
the function-ordered 2.4 kernel on the old simple_tx path
([`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md)),
the stock 2.4 image ([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | n316981 | 2.4 ordered + mp_ring | delta  | 2.4 ordered simple_tx | delta  | 2.4    | delta  | 2.3    | delta  | spread |
|----------------|-------|---------|-----------------------|--------|-----------------------|--------|--------|--------|--------|--------|--------|
| forwarding     | inet4 | 947274  | 1074588               | -11.8% | 872000                | +8.6%  | 652436 | +45.2% | 965776 | -1.9%  | 1.0%   |
| forwarding     | inet6 | 866665  | 995980                | -13.0% | 786440                | +10.2% | 772946 | +12.1% | 915611 | -5.3%  | 1.5%   |
| ipf-stateful   | inet4 | 232021  | 264383                | -12.2% | 214554                | +8.1%  | 212079 | +9.4%  | 268170 | -13.5% | 1.1%   |
| ipf-stateful   | inet6 | 233042  | 276960                | -15.9% | 206597                | +12.8% | 212181 | +9.8%  | 275307 | -15.4% | 3.9%   |
| ipf-stateless  | inet4 | 406813  | 477697                | -14.8% | 341955                | +19.0% | 324622 | +25.3% | 435643 | -6.6%  | 1.5%   |
| ipf-stateless  | inet6 | 339869  | 382603                | -11.2% | 294366                | +15.5% | 275245 | +23.5% | 364259 | -6.7%  | 3.6%   |
| ipfw-stateful  | inet4 | 428014  | 589170                | -27.4% | 371002                | +15.4% | 388302 | +10.2% | 566841 | -24.5% | 5.4%   |
| ipfw-stateful  | inet6 | 381830  | 448559                | -14.9% | 362678                | +5.3%  | 355535 | +7.4%  | 471844 | -19.1% | 10.6%  |
| ipfw-stateless | inet4 | 564060  | 753135                | -25.1% | 482496                | +16.9% | 449815 | +25.4% | 740992 | -23.9% | 1.7%   |
| ipfw-stateless | inet6 | 566820  | 667606                | -15.1% | 507427                | +11.7% | 454780 | +24.6% | 676658 | -16.2% | 0.9%   |
| pf-stateful    | inet4 | 263856  | 307538                | -14.2% | 252020                | +4.7%  | 226989 | +16.2% | 304591 | -13.4% | 0.7%   |
| pf-stateful    | inet6 | 248035  | 296323                | -16.3% | 245083                | +1.2%  | 221137 | +12.2% | 309438 | -19.8% | 1.0%   |
| pf-stateless   | inet4 | 224441  | 268878                | -16.5% | 206631                | +8.6%  | 205007 | +9.5%  | 278955 | -19.5% | 0.4%   |
| pf-stateless   | inet6 | 202694  | 260787                | -22.3% | 203055                | -0.2%  | 190952 | +6.1%  | 268687 | -24.6% | 0.2%   |

Spread is (max-min) over median for this run. As in the other APU2 sets, the
ipfw-stateful spread comes from the first iteration of each family (444823
pps inet4, 420582 pps inet6); the other four are within 1.8% (inet4) and 0.6%
(inet6).

## Observations

The reworked tx path is better than the simple_tx path of n316428: with the
same function ordering it is faster on 13 of 14 data points (+1.2% to +19.0%),
pf-stateless inet6 being level (-0.2%).

It does not replace mp_ring on this platform. Against the 2.4 image with
function ordering and mp_ring, which BSDRP ships today, every data point is
slower, by 11.2% to 27.4%. ipfw inet4 (-27.4% stateful, -25.1% stateless) and
pf-stateless inet6 (-22.3%) lose the most. Against 2.3 every data point is
below too, from -1.9% (forwarding inet4) to -24.6% (pf-stateless inet6).

ipfw-stateless reaches about the same rate on both families (564060 pps inet4,
566820 pps inet6), while with mp_ring inet4 goes 13% higher than inet6
(753135 vs 667606 pps). This looks like a ceiling in the new tx path rather
than in ipfw; these data do not show where it comes from.

Limits of this comparison:

  - n316981 is about 550 commits newer than n316428, so not all of the delta
    is necessarily the tx path.
  - The new iflib tunables were left at their default; tuning them
    (`drain_quota`, `max_producers`, `txbr_size`, `no_tx_batch`) might close
    part of the gap.

## CPU profiles

[`PMC/`](PMC/) holds hwpmc profiles of this kernel (event `BU_CPU_CLK_UNHALTED`,
folded call graphs and flamegraphs), taken below saturation with
[`PMC/profile.sh`](PMC/profile.sh): 300 Kpps for forwarding, ipfw-stateful and
ipfw-stateless, 250 Kpps for ipf-stateless, 150 Kpps for ipf-stateful,
pf-stateful and pf-stateless. Receiver rate equals sender rate except
ipf-stateful (0.89% loss, near saturation). Two inet6 profiles,
`forwarding.inet6` and `ipfw-stateless.inet6`, were added for the generic
call graph. They were used to rebuild the kernel function order: see
[`fbsd16-n316981.BSDRP.hotness-reorder`](../fbsd16-n316981.BSDRP.hotness-reorder/README.md),
[`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md)
and [`fbsd16-n316981.BSDRP.cdsort-generic`](../fbsd16-n316981.BSDRP.cdsort-generic/README.md).

The bench log is [`../run-n316981.log`](../run-n316981.log).
