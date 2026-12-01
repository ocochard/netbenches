# Impact of firewalls on forwarding performance

Lab:
  - SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)
  - Dual port Intel 82599 (10-Gigabit)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel, no option RSS
  - iflib simple_tx transmit path (the new FreeBSD default, see below)
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate, 60 B frames)
  - 1024 tx/rx descriptors, flow control disabled
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), the same node as the n313366 baseline,
    through the switch10g-lab bench VLANs

# Results

## Graph

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428](graph.png)

Median values (pps):

| configuration  | inet4   | inet6   |
|----------------|---------|---------|
| forwarding     | 4833007 | 3165858 |
| ipf-stateful   | 647239  | 750565  |
| ipf-stateless  | 1017319 | 918516  |
| ipfw-stateful  | 2563858 | 1583631 |
| ipfw-stateless | 3260122 | 2149666 |
| pf-stateful    | 1613034 | 1113159 |
| pf-stateless   | 1293426 | 935291  |

Spread (max-min over median) is under 3.2% on every data point except
ipfw-stateful inet6 (7.2%).

## Version delta against [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)

Same board, same generator, same config sets:

| configuration  | n313366 inet4 | n316428 inet4 | delta  | n313366 inet6 | n316428 inet6 | delta  |
|----------------|---------------|---------------|--------|---------------|---------------|--------|
| forwarding     | 4729215       | 4833007       | +2.2%  | 3067944       | 3165858       | +3.2%  |
| ipf-stateful   | 663534        | 647239        | -2.5%  | 809104        | 750565        | -7.2%  |
| ipf-stateless  | 1055472       | 1017319       | -3.6%  | 962341        | 918516        | -4.6%  |
| ipfw-stateful  | 2780069       | 2563858       | -7.8%  | 1769754       | 1583631       | -10.5% |
| ipfw-stateless | 3487345       | 3260122       | -6.5%  | 2358686       | 2149666       | -8.9%  |
| pf-stateful    | 1804530       | 1613034       | -10.6% | 1220113       | 1113159       | -8.8%  |
| pf-stateless   | 1548077       | 1293426       | -16.4% | 1048978       | 935291        | -10.8% |

## Observations

Plain forwarding is slightly faster than on n313366, while every firewall
configuration is slower: ipf by 2.5 to 7.2%, ipfw by 6.5 to 10.5% and pf by
8.8 to 16.4%.

The transmit path changed between the two runs although the config sets did
not. Since FreeBSD main 29fcb855668, iflib transmits through its simple path
by default and ignores `tx_abdicate`; the `dev.ix.N.iflib.tx_abdicate=1` lines
in these config sets are inert on n316428 (verified on the DUT:
`net.iflib.prefer_mpring: 0`, `dev.ix.0.iflib.simple_tx: 1`). On this CPU the
new path costs nothing on plain forwarding, unlike on the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md),
where it explains most of a 32% loss.

The firewall losses are not a transmit path effect: the
[Chelsio T520-SO](../../../../Chelsio_T520-SO/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md)
in this same machine does not use iflib and shows the same pattern, with ipfw
and pf losing 6 to 16% while plain forwarding gains. The cause has not been
traced.

pf-stateful remains faster than pf-stateless (1613034 vs 1293426 on inet4,
+24.7%), as on n313366.
