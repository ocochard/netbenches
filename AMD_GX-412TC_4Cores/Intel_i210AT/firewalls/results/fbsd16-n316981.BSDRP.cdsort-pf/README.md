# Impact of firewalls on forwarding performance, FreeBSD n316981 with pf built in and a cdsort order including pf

In the n316981 profiles used by
[`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md), pf
runs as `pf.ko`, outside the kernel link, so the call graph cannot place any pf
function. This set tests the first step of fixing that: `device pf` in the
kernel config, pf profiles taken on that kernel, and a call graph that
includes them.

pf built in does not filter by itself: its pfil hooks attach only when pf is
enabled (`pfctl -e`, or `pf_enable` in `rc.conf`), so the forwarding, ipf and
ipfw configs run with pf idle. `rc.d/pf` works unchanged with pf built in.

## Kernel

  - Step 1, profiling kernel: the APU2-only call graph of the cdsort set plus
    `device pf` (`kern.build_id` fcdb8f905870f5e89995daae7d2e74658fa7a6e9).
    pf-stateful and pf-stateless profiles taken on it at 150 Kpps, as in
    [`../fbsd16-n316981.BSDRP/PMC/`](../fbsd16-n316981.BSDRP/PMC/); the
    receiver got the offered rate (149987 and 149989 pps median). They are in
    [`PMC/`](PMC/) (folded stacks and flamegraphs), `pf_test` is the top leaf
    of both.
  - Step 2, this kernel: call graph [`kernel/callgraph.txt`](kernel/callgraph.txt),
    205 arcs, built by the same
    [`mkcallgraph.py`](../fbsd16-n316981.BSDRP.cdsort/kernel/mkcallgraph.py)
    from the 5 non-pf inet4 profiles of the image
    (forwarding, ipf-stateful, ipf-stateless, ipfw-stateful, ipfw-stateless)
    and the 2 pf profiles of step 1, with the `.text` symbol list of the step 1
    kernel so that `pf_*` frames count as kernel functions:

        mkcallgraph.py kern-text.txt <5 image profiles> PMC/pf-stateful.folded.txt PMC/pf-stateless.folded.txt

  - Link: lld 21 `--call-graph-ordering-file` with
    `--call-graph-profile-sort=cdsort`, plus `device pf`
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)). The first
    300 functions of the resulting `.text` are in
    [`kernel/resulting-order.txt`](kernel/resulting-order.txt).
  - `kern.build_id` aeb5b636ee3fe50ba63f63676b65404695cf7dff, recorded before
    traffic by all 70 iterations (`RAW/*.before`).

Offset from the start of `.text`:

| function            | APU2-only graph | this kernel |
|---------------------|-----------------|-------------|
| iflib_transmit      | +0x2d40         | +0x730      |
| igb_isc_txd_encap   | +0x4a40         | +0x1fd0     |
| iflib_rxeof         | +0x5f30         | +0x3860     |
| ether_input         | +0x730          | +0x4820     |
| ip_tryforward       | +0x1ae0         | +0x5bd0     |
| pf_test             | (pf.ko)         | +0x8c70     |
| pf_find_state       | (pf.ko)         | +0xdd30     |
| ip6_tryforward      | +0x931e80       | +0x93c7b0   |

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md). The kernel was
installed on the n316981 image partition.

## Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, pf built in, cdsort order with pf profiles](graph.png)

The comparison graphs with all kernels are in
[`fbsd16-n316981.BSDRP.cdsort-pf-inet6`](../fbsd16-n316981.BSDRP.cdsort-pf-inet6/README.md).

Median values (pps):

| configuration  | AF    | this kernel | cdsort APU2-only | delta  | n316981 image | delta  | 2.4 + mp_ring | delta  | spread |
|----------------|-------|-------------|------------------|--------|---------------|--------|---------------|--------|--------|
| forwarding     | inet4 | 1068609     | 974700   | +9.6% | 947274   | +12.8% | 1074588  | -0.6% | 1.0% |
| forwarding     | inet6 | 698842      | 944144   | -26.0% | 866665   | -19.4% | 995980   | -29.8% | 3.3% |
| ipf-stateful   | inet4 | 236198      | 248522   | -5.0% | 232021   | +1.8% | 264383   | -10.7% | 2.3% |
| ipf-stateful   | inet6 | 209966      | 244714   | -14.2% | 233042   | -9.9% | 276960   | -24.2% | 2.4% |
| ipf-stateless  | inet4 | 354391      | 439185   | -19.3% | 406813   | -12.9% | 477697   | -25.8% | 0.6% |
| ipf-stateless  | inet6 | 283316      | 345492   | -18.0% | 339869   | -16.6% | 382603   | -26.0% | 2.3% |
| ipfw-stateful  | inet4 | 524145      | 488364   | +7.3% | 428014   | +22.5% | 589170   | -11.0% | 6.9% |
| ipfw-stateful  | inet6 | 342295      | 429522   | -20.3% | 381830   | -10.4% | 448559   | -23.7% | 7.5% |
| ipfw-stateless | inet4 | 641401      | 658973   | -2.7% | 564060   | +13.7% | 753135   | -14.8% | 1.6% |
| ipfw-stateless | inet6 | 436220      | 625184   | -30.2% | 566820   | -23.0% | 667606   | -34.7% | 0.8% |
| pf-stateful    | inet4 | 262294      | 275925   | -4.9% | 263856   | -0.6% | 307538   | -14.7% | 1.2% |
| pf-stateful    | inet6 | 238970      | 253774   | -5.8% | 248036   | -3.7% | 296324   | -19.4% | 1.3% |
| pf-stateless   | inet4 | 209182      | 263803   | -20.7% | 224441   | -6.8% | 268878   | -22.2% | 0.3% |
| pf-stateless   | inet6 | 193162      | 218661   | -11.7% | 202694   | -4.7% | 260788   | -25.9% | 0.9% |

Spread is (max-min) over median for this run. The ipfw-stateful spreads come
from two iterations in each family (546125 and 550878 pps inet4, 362948 and
365676 pps inet6).

## Observations

This kernel is a loss. Against the APU2-only cdsort kernel it is slower on 12
of 14 data points, faster only on forwarding inet4 (+9.6%) and ipfw-stateful
inet4 (+7.3%). pf itself does not gain: pf-stateful -4.9% / -5.8%,
pf-stateless -20.7% / -11.7%.

Every inet6 point loses, by 5.8% to 30.2%, and forwarding inet6 falls from
944144 to 698842 pps. The graph has no inet6 profile: the inet6 functions
are placed outside the hot block, and this time they collide with it in the
L1 instruction cache (32 KB, 2-way, so addresses 16 KB apart share a set).
The APU2-only kernel had no inet6 profile either and did well on inet6; that
was luck of the layout. Adding the inet6 profiles fixes it, see
[`fbsd16-n316981.BSDRP.cdsort-pf-inet6`](../fbsd16-n316981.BSDRP.cdsort-pf-inet6/README.md).
The collision explanation was not measured with cache counters.

The bench log is [`../run-n316981-cdsort-pf.log`](../run-n316981-cdsort-pf.log).
