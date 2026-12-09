# Impact of firewalls on forwarding performance, FreeBSD n316981 with pf built in and a cdsort order including pf and inet6

Second step after
[`fbsd16-n316981.BSDRP.cdsort-pf`](../fbsd16-n316981.BSDRP.cdsort-pf/README.md),
whose call graph had no inet6 profile and lost on every inet6 data point.
Same kernel (pf built in), with the two inet6 profiles of the image added to
the call graph.

## Kernel

  - Call graph: [`kernel/callgraph.txt`](kernel/callgraph.txt), 231 arcs,
    built by
    [`mkcallgraph.py`](../fbsd16-n316981.BSDRP.cdsort/kernel/mkcallgraph.py)
    from the 7 non-pf profiles of the image
    ([`../fbsd16-n316981.BSDRP/PMC/`](../fbsd16-n316981.BSDRP/PMC/):
    forwarding, ipf-stateful, ipf-stateless, ipfw-stateful, ipfw-stateless,
    forwarding.inet6, ipfw-stateless.inet6) and the 2 pf profiles taken on
    the pf built-in kernel
    ([`../fbsd16-n316981.BSDRP.cdsort-pf/PMC/`](../fbsd16-n316981.BSDRP.cdsort-pf/PMC/)).
    All profiles have equal weight.
  - Link: lld 21 `--call-graph-ordering-file` with
    `--call-graph-profile-sort=cdsort`, plus `device pf`
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)). The first
    300 functions of the resulting `.text` are in
    [`kernel/resulting-order.txt`](kernel/resulting-order.txt).
  - `kern.build_id` 337697674a14aa96396ebc9adad268a48af647c1, recorded
    before traffic by all 70 iterations (`RAW/*.before`).

Offset from the start of `.text`:

| function            | APU2-only graph | pf graph  | this kernel |
|---------------------|-----------------|-----------|-------------|
| iflib_transmit      | +0x2d40         | +0x730    | +0x770      |
| igb_isc_txd_encap   | +0x4a40         | +0x1fd0   | +0x2010     |
| iflib_rxeof         | +0x5f30         | +0x3860   | +0x3960     |
| ether_input         | +0x730          | +0x4820   | +0x4c00     |
| ip_tryforward       | +0x1ae0         | +0x5bd0   | +0x63f0     |
| pf_test             | (pf.ko)         | +0x8c70   | +0xa8b0     |
| pf_find_state       | (pf.ko)         | +0xdd30   | +0xef80     |
| ip6_tryforward      | +0x931e80       | +0x93c7b0 | +0x12f00    |

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md). The kernel was
installed on the n316981 image partition.

## Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, pf built in, cdsort order with pf and inet6 profiles](graph.png)

All n316981 kernels against 2.3 and the 2.4 image with mp_ring (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: n316981 kernels with and without pf built in vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 kernels with and without pf built in vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps), against the APU2-only cdsort kernel
([`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md)),
the pf graph kernel, the n316981 image, the 2.4 image with mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | this kernel | cdsort APU2-only | delta  | cdsort + pf | delta  | n316981 image | delta  | 2.4 + mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|-------------|------------------|--------|-------------|--------|---------------|--------|---------------|--------|--------|--------|--------|
| forwarding     | inet4 | 1120229     | 974700   | +14.9% | 1068609  | +4.8% | 947274   | +18.3% | 1074588  | +4.2% | 965776   | +16.0% | 0.7% |
| forwarding     | inet6 | 1019102     | 944144   | +7.9% | 698842   | +45.8% | 866665   | +17.6% | 995980   | +2.3% | 915611   | +11.3% | 2.3% |
| ipf-stateful   | inet4 | 239487      | 248522   | -3.6% | 236198   | +1.4% | 232021   | +3.2% | 264383   | -9.4% | 268170   | -10.7% | 5.3% |
| ipf-stateful   | inet6 | 261664      | 244714   | +6.9% | 209966   | +24.6% | 233042   | +12.3% | 276960   | -5.5% | 275307   | -5.0% | 2.0% |
| ipf-stateless  | inet4 | 397716      | 439185   | -9.4% | 354391   | +12.2% | 406813   | -2.2% | 477697   | -16.7% | 435643   | -8.7% | 1.8% |
| ipf-stateless  | inet6 | 343340      | 345492   | -0.6% | 283316   | +21.2% | 339869   | +1.0% | 382603   | -10.3% | 364259   | -5.7% | 3.2% |
| ipfw-stateful  | inet4 | 532447      | 488364   | +9.0% | 524145   | +1.6% | 428014   | +24.4% | 589170   | -9.6% | 566841   | -6.1% | 6.8% |
| ipfw-stateful  | inet6 | 421344      | 429522   | -1.9% | 342295   | +23.1% | 381830   | +10.3% | 448559   | -6.1% | 471844   | -10.7% | 11.4% |
| ipfw-stateless | inet4 | 697215      | 658973   | +5.8% | 641401   | +8.7% | 564060   | +23.6% | 753135   | -7.4% | 740992   | -5.9% | 2.0% |
| ipfw-stateless | inet6 | 615431      | 625184   | -1.6% | 436220   | +41.1% | 566820   | +8.6% | 667606   | -7.8% | 676658   | -9.0% | 2.8% |
| pf-stateful    | inet4 | 290857      | 275925   | +5.4% | 262294   | +10.9% | 263856   | +10.2% | 307538   | -5.4% | 304591   | -4.5% | 2.0% |
| pf-stateful    | inet6 | 278347      | 253774   | +9.7% | 238970   | +16.5% | 248036   | +12.2% | 296324   | -6.1% | 309438   | -10.0% | 1.4% |
| pf-stateless   | inet4 | 245536      | 263803   | -6.9% | 209182   | +17.4% | 224441   | +9.4% | 268878   | -8.7% | 278955   | -12.0% | 1.6% |
| pf-stateless   | inet6 | 250345      | 218661   | +14.5% | 193162   | +29.6% | 202694   | +23.5% | 260788   | -4.0% | 268687   | -6.8% | 0.6% |

Spread is (max-min) over median for this run. The ipfw-stateful spreads come
from one iteration in each family (564665 pps inet4, 466544 pps inet6); the
other four are within 0.8% (inet4) and 1.1% (inet6). ipf-stateful inet4 ranges
from 230619 to 243317 pps.

## Observations

Adding the inet6 profiles gives back everything the pf graph lost: this
kernel is faster than it on all 14 data points, by up to 45.8% (forwarding
inet6). `ip6_tryforward` moves from 9 MB away into the first 80 KB.

It is the best n316981 kernel on the APU2 so far:

  - Against the n316981 image it is faster on 13 of 14 points (+1.0% to
    +24.4%); ipf-stateless inet4 is the exception (-2.2%).
  - Against the APU2-only cdsort kernel it is faster on 8 of 14 points, and
    slower on 6: ipf-stateless inet4 (-9.4%), pf-stateless inet4 (-6.9%),
    ipf-stateful inet4 (-3.6%) and three inet6 points within 2%. A different
    trade-off rather than a strict improvement.
  - pf gains the most against the APU2-only kernel, where pf was a module:
    pf-stateful +5.4% / +9.7%, pf-stateless inet6 +14.5%. pf-stateless inet4
    still loses 6.9%. Built-in pf and the pf arcs in the graph change
    together, so these data do not separate the two.
  - Forwarding is above the 2.4 image with mp_ring for the first time on
    n316981 (+4.2% inet4, +2.3% inet6). Every firewall configuration is still
    below it, by 4.0% to 16.7%, so function layout alone does not make up
    for mp_ring on firewall loads.

The three cdsort kernels move single data points by up to 46% with
the layout. Any one layout result on this 32 KB L1i CPU should be read with
that margin.

ipfw built in, with ipfw profiles in the graph, is tested in
[`fbsd16-n316981.BSDRP.cdsort-ipfw`](../fbsd16-n316981.BSDRP.cdsort-ipfw/README.md).

The bench log is [`../run-n316981-cdsort-pf6.log`](../run-n316981-cdsort-pf6.log).
