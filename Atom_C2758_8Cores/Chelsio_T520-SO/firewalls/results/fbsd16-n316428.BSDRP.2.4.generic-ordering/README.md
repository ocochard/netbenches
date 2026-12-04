# Impact of firewalls on forwarding performance, generic function-ordered kernel

Same bench as [`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)
and [`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md)
(same image, userland, config sets and generator); only the kernel differs.

The profile-ordered kernel of the `function-ordering` set used an order learned
from this machine's own inet4 profiles. This kernel uses a generic order
instead: network-stack functions hot on three different routers, plus the IPv6
forwarding path, and no NIC driver function. It is the very same kernel build
as the APU2 set
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/README.md),
whose [`kernel/`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/kernel/)
directory holds the configuration, the order list and how it was built.

Lab:
  - [SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)](https://www.supermicro.com/en/products/system/1U/5018/SYS-5018A-FTN4.cfm)
  - Chelsio T520-SO (10-Gigabit)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel with a generic
    function order (`kern.build_id` 3f4d06bb7155768760e4330b93b1a071d8e68379,
    checked before each of the 70 runs, see `RAW/*.before`), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

# Results

## Graph

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, generic function-ordered kernel](graph.png)

## Against the stock 2.4 kernel, the profile-ordered kernel and 2.3

Median values (pps); "ORD" is the profile-ordered kernel, "GEN" this one:

| configuration  | 2.3 inet4 | 2.4 inet4 | ORD inet4 | GEN inet4 | vs 2.4 | vs ORD | vs 2.3 | 2.3 inet6 | 2.4 inet6 | ORD inet6 | GEN inet6 | vs 2.4 | vs ORD | vs 2.3 |
|----------------|-----------|-----------|-----------|-----------|--------|--------|--------|-----------|-----------|-----------|-----------|--------|--------|--------|
| forwarding     | 5555293   | 5650659   | 6070057   | 5871414   | +3.9%  | -3.3%  | +5.7%  | 5066834   | 5251403   | 5354036   | 5276222   | +0.5%  | -1.5%  | +4.1%  |
| ipf-stateful   | 644450    | 645400    | 660341    | 650326    | +0.8%  | -1.5%  | +0.9%  | 884726    | 857243    | 904053    | 926431    | +8.1%  | +2.5%  | +4.7%  |
| ipf-stateless  | 1086712   | 1085076   | 1092731   | 1089956   | +0.4%  | -0.3%  | +0.3%  | 1061925   | 1049143   | 1076543   | 1083558   | +3.3%  | +0.7%  | +2.0%  |
| ipfw-stateful  | 3195142   | 2910034   | 3116190   | 3471368   | +19.3% | +11.4% | +8.6%  | 2849927   | 2431457   | 2508586   | 2925505   | +20.3% | +16.6% | +2.7%  |
| ipfw-stateless | 4042203   | 3579167   | 4249702   | 4294354   | +20.0% | +1.1%  | +6.2%  | 3875365   | 3246581   | 3472601   | 3806491   | +17.2% | +9.6%  | -1.8%  |
| pf-stateful    | 1704808   | 1605145   | 1895947   | 1904596   | +18.7% | +0.5%  | +11.7% | 1686950   | 1414968   | 1609866   | 1626157   | +14.9% | +1.0%  | -3.6%  |
| pf-stateless   | 1387331   | 1295067   | 1590673   | 1567138   | +21.0% | -1.5%  | +13.0% | 1288081   | 1156755   | 1312841   | 1308356   | +13.1% | -0.3%  | +1.6%  |

Spread (max-min over median) is under 7% on every data point except
ipfw-stateful inet4 (26.4%: one run at 2.60 Mpps, the other four between 3.39
and 3.52 Mpps) and ipfw-stateless inet4 (11.5%: one run at 3.86 Mpps, the
other four between 4.28 and 4.36 Mpps).

The generic kernel is faster than the stock 2.4 kernel on every data point
and at or above 2.3 on 12 of 14. On inet4 it is within 3.3% of the
profile-ordered kernel, which was tuned for this exact machine; plain
forwarding loses the most (-3.3%), likely because the generic order holds no
cxgbe function (`eth_tx` and `service_iq_fl` lead the profile order).
On inet6 it does better than the profile-ordered kernel, whose inet4-only
order left the IPv6 path out: ipfw gains 9.6 to 16.6% and comes back to within
2% of 2.3 or above it. pf-stateful inet6 stays 3.6% below 2.3.

The same kernel on the APU2 (AMD GX-412TC, Intel i210) is in
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/README.md)
and, with `net.iflib.prefer_mpring=1`,
[`fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring`](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md):
one order list, without any driver function, recovers the 2.4 layout
regression on both machines.
