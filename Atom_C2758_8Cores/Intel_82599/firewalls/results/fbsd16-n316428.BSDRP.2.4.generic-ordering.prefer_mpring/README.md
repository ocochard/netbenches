# Impact of firewalls on forwarding performance, generic function-ordered kernel with mp_ring

Same bench as [`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)
(same image, userland, generator), with both 2.4 fixes applied together:

  - the kernel is the generic function-ordered kernel, the very same build as
    the APU2 set
    [`fbsd16-n316428.BSDRP.2.4.function-ordering`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/README.md),
    whose [`kernel/`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/kernel/)
    directory holds the configuration, the order list and how it was built;
  - the config sets are the unchanged [`configs/`](../../configs/) with
    `net.iflib.prefer_mpring="1"` appended to every `boot/loader.conf.local`,
    so iflib uses the mp_ring transmit path of BSDRP 2.3 and the existing
    `dev.ix.N.iflib.tx_abdicate=1` lines take effect again (example set
    archived in [`configs/`](configs/)).

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel with a generic
    function order (`kern.build_id` 3f4d06bb7155768760e4330b93b1a071d8e68379),
    no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate, 60 B frames)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded, before traffic, the ordered kernel's
build-id, `net.iflib.prefer_mpring: 1` and `dev.ix.0.iflib.simple_tx: 0`
(`RAW/*.before`).

# Results

## Graph

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, generic function-ordered kernel with prefer_mpring](graph.png)

## Against the stock 2.4 kernel and 2.3

Median values (pps), against the stock 2.4 kernel with the simple_tx default
([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)) and
2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | ordered + mp_ring | 2.4     | delta  | 2.3     | delta  | spread |
|----------------|-------|-------------------|---------|--------|---------|--------|--------|
| forwarding     | inet4 | 5278053           | 4833007 | +9.2%  | 4729215 | +11.6% | 1.8%   |
| forwarding     | inet6 | 3709796           | 3165858 | +17.2% | 3067944 | +20.9% | 2.7%   |
| ipf-stateful   | inet4 | 688476            | 647239  | +6.4%  | 663534  | +3.8%  | 3.3%   |
| ipf-stateful   | inet6 | 899780            | 750565  | +19.9% | 809104  | +11.2% | 7.0%   |
| ipf-stateless  | inet4 | 1056292           | 1017319 | +3.8%  | 1055472 | +0.1%  | 0.9%   |
| ipf-stateless  | inet6 | 1002419           | 918516  | +9.1%  | 962341  | +4.2%  | 2.9%   |
| ipfw-stateful  | inet4 | 2966760           | 2563858 | +15.7% | 2780069 | +6.7%  | 6.2%   |
| ipfw-stateful  | inet6 | 1937487           | 1583631 | +22.3% | 1769754 | +9.5%  | 9.4%   |
| ipfw-stateless | inet4 | 3779358           | 3260122 | +15.9% | 3487345 | +8.4%  | 1.3%   |
| ipfw-stateless | inet6 | 2629523           | 2149666 | +22.3% | 2358686 | +11.5% | 1.3%   |
| pf-stateful    | inet4 | 2001078           | 1613034 | +24.1% | 1804530 | +10.9% | 1.6%   |
| pf-stateful    | inet6 | 1412653           | 1113159 | +26.9% | 1220113 | +15.8% | 1.4%   |
| pf-stateless   | inet4 | 1733186           | 1293426 | +34.0% | 1548077 | +12.0% | 1.7%   |
| pf-stateless   | inet6 | 1166607           | 935291  | +24.7% | 1048978 | +11.2% | 0.9%   |

Spread is (max-min) over median for this run.

## Observations

The combination is faster than the stock 2.4 kernel on every data point
(+3.8% to +34.0%) and faster than 2.3 on every data point (+0.1% to +20.9%).
The 2.4 firewall losses on this NIC (ipfw and pf 6.5 to 16.4% below 2.3) turn
into gains of 6.7 to 15.8%.

This run does not separate the two fixes: there is no ordered-only or
mp_ring-only set on the 82599. On the
[Chelsio T520-SO](../../../../Chelsio_T520-SO/firewalls/results/fbsd16-n316428.BSDRP.2.4.generic-ordering/README.md)
in this same machine, which does not use iflib, the same kernel alone gains
up to 21% on firewalls, so the ordering likely carries most of the firewall
recovery here too. On the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md),
also iflib, adding mp_ring to the ordered kernel brought another 4 to 27%.

Plain inet6 forwarding gains 17.2% here while the Chelsio barely moved
(+0.5%). A plausible reason, not verified: the iflib group of the order list
comes from 82599 and i210 profiles, and the list also carries the IPv6
forwarding path.

The bench log is [`../run-2.4-gen-mpring.log`](../run-2.4-gen-mpring.log).
