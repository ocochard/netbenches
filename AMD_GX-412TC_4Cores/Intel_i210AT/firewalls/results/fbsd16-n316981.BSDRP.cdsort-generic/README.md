# Impact of firewalls on forwarding performance, FreeBSD n316981 with a generic call-graph (cdsort) function order

The kernel of
[`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md) was
ordered from APU2 profiles only. BSDRP ships one amd64 kernel, so this set
tests a call graph merged from three platforms: the APU2 (igb), the Atom C2758
with an Intel 82599 (ix) and the Atom C2758 with a Chelsio T520 (cxgbe). The
same kernel was benched on the three platforms:

  - APU2: this set
  - [Intel 82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md)
  - [Chelsio T520](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP.cdsort-generic/README.md)

## Kernel

  - Profiles: n316981 image kernel, below saturation, 7 inet4 configurations
    plus forwarding and ipfw-stateless inet6 on each platform:
    [APU2](../fbsd16-n316981.BSDRP/PMC/),
    [82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316981.BSDRP/PMC/),
    [T520](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP/PMC/).
  - Call graph: [`kernel/callgraph.txt`](kernel/callgraph.txt), 296
    `caller callee weight` arcs, built by
    [`kernel/mkcallgraph-merge.py`](kernel/mkcallgraph-merge.py). Arc weights
    follow hfsort as in the APU2-only graph, normalised per profile, averaged
    within a group and combined across six groups of equal weight (3 platforms
    x inet4/inet6):

        mkcallgraph-merge.py kern-text.txt 1:<APU2 inet4 profiles> 1:<APU2 inet6> \
            1:<82599 inet4> 1:<82599 inet6> 1:<T520 inet4> 1:<T520 inet6> > callgraph.txt

    `kern-text.txt` is the list of `.text` symbols of the kernel, used to skip
    frames that live in modules (`ipfw.ko`, `pf.ko`, `ipl.ko`).
  - Link: lld 21 `--call-graph-ordering-file` with
    `--call-graph-profile-sort=cdsort`
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)). The first
    300 functions of the resulting `.text` are in
    [`kernel/resulting-order.txt`](kernel/resulting-order.txt).
  - `kern.build_id` cb205086545dc2f9d081c17cdfce21e595b30627, recorded before
    traffic by all 70 iterations (`RAW/*.before`).

Offset from the start of `.text` of the per-packet functions of each driver:

| function              | APU2-only graph | generic graph |
|-----------------------|-----------------|---------------|
| ether_input           | +0x730          | +0x1a00       |
| ip_tryforward         | +0x1ae0         | +0xa980       |
| ip6_tryforward        | +0x931e80       | +0x9020       |
| iflib_transmit        | +0x2d40         | +0x250        |
| iflib_rxeof           | +0x5f30         | +0x4c00       |
| igb_isc_txd_encap     | +0x4a40         | +0xddf0       |
| igb_isc_rxd_pkt_get   | +0x6c90         | +0xd3c0       |
| ixgbe_isc_txd_encap   | +0x36d930       | +0x3350       |
| ixgbe_isc_rxd_pkt_get | +0x36dd60       | +0x5c50       |
| service_iq_fl (cxgbe) | +0x2858b0       | +0x5ea0       |
| eth_tx (cxgbe)        | +0x28a1e0       | +0xbd80       |

The generic layout brings the three drivers and inet6 into the first 56 KB,
but the igb path, which fitted in 28 KB with the APU2-only graph, is now
spread over 56 KB, with the ix and cxgbe functions in between. The APU2 L1
instruction cache is 32 KB, 2-way.

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

## Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, generic cdsort call-graph order](graph.png)

All n316981 layouts against 2.3 and the 2.4 image with mp_ring (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: n316981 kernel layouts vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 kernel layouts vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps):

| configuration  | AF    | this kernel | n316981 image | delta  | cdsort APU2-only | delta  | 2.4 + mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|-------------|---------------|--------|------------------|--------|---------------|--------|--------|--------|--------|
| forwarding     | inet4 | 1036432     | 947274        | +9.4%  | 974700           | +6.3%  | 1074588       | -3.6%  | 965776 | +7.3%  | 1.7%   |
| forwarding     | inet6 | 868994      | 866665        | +0.3%  | 944144           | -8.0%  | 995980        | -12.7% | 915611 | -5.1%  | 1.0%   |
| ipf-stateful   | inet4 | 242347      | 232021        | +4.5%  | 248522           | -2.5%  | 264383        | -8.3%  | 268170 | -9.6%  | 3.8%   |
| ipf-stateful   | inet6 | 242130      | 233042        | +3.9%  | 244714           | -1.1%  | 276960        | -12.6% | 275307 | -12.1% | 2.8%   |
| ipf-stateless  | inet4 | 392887      | 406813        | -3.4%  | 439185           | -10.5% | 477697        | -17.8% | 435643 | -9.8%  | 1.2%   |
| ipf-stateless  | inet6 | 353276      | 339869        | +3.9%  | 345492           | +2.3%  | 382603        | -7.7%  | 364259 | -3.0%  | 1.2%   |
| ipfw-stateful  | inet4 | 479452      | 428014        | +12.0% | 488364           | -1.8%  | 589170        | -18.6% | 566841 | -15.4% | 7.9%   |
| ipfw-stateful  | inet6 | 370711      | 381830        | -2.9%  | 429522           | -13.7% | 448559        | -17.4% | 471844 | -21.4% | 10.5%  |
| ipfw-stateless | inet4 | 627282      | 564060        | +11.2% | 658973           | -4.8%  | 753135        | -16.7% | 740992 | -15.3% | 2.0%   |
| ipfw-stateless | inet6 | 490262      | 566820        | -13.5% | 625184           | -21.6% | 667606        | -26.6% | 676658 | -27.5% | 1.5%   |
| pf-stateful    | inet4 | 265497      | 263856        | +0.6%  | 275925           | -3.8%  | 307538        | -13.7% | 304591 | -12.8% | 1.5%   |
| pf-stateful    | inet6 | 251210      | 248036        | +1.3%  | 253774           | -1.0%  | 296324        | -15.2% | 309438 | -18.8% | 0.8%   |
| pf-stateless   | inet4 | 229565      | 224441        | +2.3%  | 263803           | -13.0% | 268878        | -14.6% | 278955 | -17.7% | 0.2%   |
| pf-stateless   | inet6 | 193350      | 202694        | -4.6%  | 218661           | -11.6% | 260788        | -25.9% | 268687 | -28.0% | 0.8%   |

Spread is (max-min) over median for this run. The ipfw-stateful spreads come
from the first iteration of each family (506900 pps inet4, 404624 pps inet6);
in inet6 the other four are within 1.4%.

## Observations

On the APU2 the generic graph gives back most of what the APU2-only graph
gained. Against the APU2-only kernel it is slower on 12 of 14 data points, by
up to 21.6% (ipfw-stateless inet6), and faster only on forwarding inet4
(+6.3%) and ipf-stateless inet6 (+2.3%). Against the image kernel with the old
order list it is faster on 10 of 14 points, but 4 points fall below it
(ipfw-stateless inet6 -13.5%, pf-stateless inet6 -4.6%, ipf-stateless inet4
-3.4%, ipfw-stateful inet6 -2.9%), where the APU2-only kernel had none.

The APU2-only kernel did well on inet6 although its graph had no inet6
profile and `ip6_tryforward` landed 9 MB away: the inet6 path shares most of
its functions with inet4 (driver, iflib, `ether_*`). The generic layout pulls
`ip6_tryforward` in, but the igb path no longer fits the 32 KB L1i. This is
the likely cause of the loss; it was not measured with cache counters.

On the 10G machines the same kernel is faster than the image on 11 (82599)
and 10 (T520) of 14 points, by a few percent. See their READMEs. The
APU2-only kernel on those machines
([82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md),
[T520](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md))
is below this one on 10 and 9 of 14 points, by up to 10.8% (ipfw-stateful
inet6 on the 82599), and stays within -6.6% to +6.1% of the image.

Limits:

  - Equal weights per platform and per address family were not tuned.
  - The firewall modules are outside the kernel link, so their arcs are not
    used.

The bench log is [`../run-n316981-cdsort-generic.log`](../run-n316981-cdsort-generic.log).
