# Impact of firewalls on forwarding performance, function-ordered kernel with mp_ring

Both 2.4 fixes together. The kernel is the generic function-ordered kernel of
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md)
(same build), and the config sets are those of
[`fbsd16-n316428.BSDRP.2.4.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.prefer_mpring/README.md):
`net.iflib.prefer_mpring="1"` appended to every `boot/loader.conf.local`, so
iflib uses the mp_ring transmit path of BSDRP 2.3 (example set archived in
[`configs/`](configs/)).

  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel with a generic
    function order (`kern.build_id` 3f4d06bb7155768760e4330b93b1a071d8e68379),
    no option RSS
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1, as for the other APU2 sets, with the same link-state
    `IS_DUT_ONLINE_CMD` as the function-ordering set

Every one of the 70 iterations recorded, before traffic, the ordered kernel's
build-id, `net.iflib.prefer_mpring: 1` and `dev.igb.1.iflib.simple_tx: 0`
(`RAW/*.before`).

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, function-ordered kernel with prefer_mpring](graph.png)

Median values (pps), against the stock 2.4 kernel
([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)), the
stock kernel with mp_ring
([`fbsd16-n316428.BSDRP.2.4.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.prefer_mpring/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | ordered + mp_ring | 2.4    | delta  | 2.4 mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|-------------------|--------|--------|-------------|--------|--------|--------|--------|
| forwarding     | inet4 | 1075530           | 652436 | +64.8% | 846917      | +27.0% | 965776 | +11.4% | 1.5%   |
| forwarding     | inet6 | 998826            | 772946 | +29.2% | 865237      | +15.4% | 915611 | +9.1%  | 1.7%   |
| ipf-stateful   | inet4 | 266887            | 212079 | +25.8% | 244581      | +9.1%  | 268170 | -0.5%  | 5.0%   |
| ipf-stateful   | inet6 | 275507            | 212181 | +29.8% | 252024      | +9.3%  | 275307 | +0.1%  | 6.1%   |
| ipf-stateless  | inet4 | 480232            | 324622 | +47.9% | 390238      | +23.1% | 435643 | +10.2% | 1.7%   |
| ipf-stateless  | inet6 | 382860            | 275245 | +39.1% | 333907      | +14.7% | 364259 | +5.1%  | 1.2%   |
| ipfw-stateful  | inet4 | 586980            | 388302 | +51.2% | 500180      | +17.4% | 566841 | +3.6%  | 0.9%   |
| ipfw-stateful  | inet6 | 447108            | 355535 | +25.8% | 417624      | +7.1%  | 471844 | -5.2%  | 10.0%  |
| ipfw-stateless | inet4 | 756014            | 449815 | +68.1% | 605699      | +24.8% | 740992 | +2.0%  | 0.3%   |
| ipfw-stateless | inet6 | 668406            | 454780 | +47.0% | 537989      | +24.2% | 676658 | -1.2%  | 1.1%   |
| pf-stateful    | inet4 | 306968            | 226989 | +35.2% | 275268      | +11.5% | 304591 | +0.8%  | 1.0%   |
| pf-stateful    | inet6 | 295612            | 221137 | +33.7% | 276914      | +6.8%  | 309438 | -4.5%  | 1.0%   |
| pf-stateless   | inet4 | 269605            | 205007 | +31.5% | 258187      | +4.4%  | 278955 | -3.4%  | 0.6%   |
| pf-stateless   | inet6 | 260327            | 190952 | +36.3% | 236337      | +10.2% | 268687 | -3.1%  | 0.4%   |

Spread is (max-min) over median for this run.

Observations:

The two 2.4 regressions on this hardware have separate causes and separate
fixes: the simple_tx transmit-path default (fixed by
`net.iflib.prefer_mpring=1`) and the kernel code layout (fixed by function
ordering). Together they are 26% to 68% faster than the stock 2.4 kernel,
and faster than mp_ring alone on every data point (+4.4% to +27.0%).

Against 2.3, this combination wins or ties on 9 of the 14 data points: plain
forwarding gains 11.4% (inet4, 1.08 Mpps) and 9.1% (inet6), ipf-stateless
5 to 10%. It stays below 2.3 on pf (-3.1% to -4.5%, except pf-stateful inet4
at +0.8%), on ipfw-stateless inet6 (-1.2%) and on ipfw-stateful inet6
(-5.2%). That last point has a 10% spread: the first run reached 489882 pps,
the other four stayed around 447k. As on the Atom C2758, pf's hot code is much
larger than the 32 KB L1 instruction cache, so ordering recovers less there.

The ordering gains far more on the mp_ring path than on the simple_tx default
(compare with
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md),
where firewall configurations gained at most 11.6% and ipfw-stateful inet4
lost 4.5%). A plausible reason, not verified: the iflib functions in the
order list come from 2.3 profiles, which used mp_ring.
