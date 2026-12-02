# Impact of firewalls on forwarding performance, profile-ordered kernel

Same bench as [`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)
(same image, userland, config sets and generator); only the kernel differs. It
is the BSDRP-AMD64 kernel from the same sources, recompiled with
`-ffunction-sections` and linked with an ordering file that puts the hot
forwarding/firewall functions next to each other (see [Kernel](#kernel)).

Lab:
  - [SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)](https://www.supermicro.com/en/products/system/1U/5018/SYS-5018A-FTN4.cfm)
  - Chelsio T520-SO (10-Gigabit)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel with a
    profile-guided function order (`kern.build_id`
    06ba7e077235f38677a32b47771ce81fcb01a2f0, checked before each of the 70
    runs, see `RAW/*.before`), no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

The DUT hung once with a silent console during the reboot after run 47 and
was power-cycled through its BMC; the run itself had completed and the bench
resumed with run 48. The pf runs (51-70) had kernel dumps to bigone enabled
(`dumpdev`), which does not touch the forwarding path.

# Results

## Graph

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, profile-ordered kernel](graph.png)

## Against the stock 2.4 kernel and 2.3

Median values (pps):

| configuration  | 2.3 inet4 | 2.4 inet4 | ordered inet4 | vs 2.4 | vs 2.3 | 2.3 inet6 | 2.4 inet6 | ordered inet6 | vs 2.4 | vs 2.3 |
|----------------|-----------|-----------|---------------|--------|--------|-----------|-----------|---------------|--------|--------|
| forwarding     | 5555293   | 5650659   | 6070057       | +7.4%  | +9.3%  | 5066834   | 5251403   | 5354036       | +2.0%  | +5.7%  |
| ipf-stateful   | 644450    | 645400    | 660341        | +2.3%  | +2.5%  | 884726    | 857243    | 904053        | +5.5%  | +2.2%  |
| ipf-stateless  | 1086712   | 1085076   | 1092731       | +0.7%  | +0.6%  | 1061925   | 1049143   | 1076543       | +2.6%  | +1.4%  |
| ipfw-stateful  | 3195142   | 2910034   | 3116190       | +7.1%  | -2.5%  | 2849927   | 2431457   | 2508586       | +3.2%  | -12.0% |
| ipfw-stateless | 4042203   | 3579167   | 4249702       | +18.7% | +5.1%  | 3875365   | 3246581   | 3472601       | +7.0%  | -10.4% |
| pf-stateful    | 1704808   | 1605145   | 1895947       | +18.1% | +11.2% | 1686950   | 1414968   | 1609866       | +13.8% | -4.6%  |
| pf-stateless   | 1387331   | 1295067   | 1590673       | +22.8% | +14.7% | 1288081   | 1156755   | 1312841       | +13.5% | +1.9%  |

Spread (max-min over median) is under 9% on every data point except
ipfw-stateful inet4 (12.9%).

The ordered kernel is faster than the stock 2.4 kernel on every data point.
On inet4 it recovers the whole 2.3 to 2.4 regression and beats 2.3, except
ipfw-stateful (-2.5%, within its spread). On inet6 ipfw stays 10 to 12% below
2.3 and pf-stateful 4.6% below: the order was learned from inet4 profiles
only, so the IPv6 input and forwarding functions were not placed in the hot
region. ipf barely moves, consistent with ipf being bound by lock contention
(`lock_delay` is 26 to 30% of its cycles) rather than by instruction fetch.

# Why the stock 2.4 kernel is slower

The 2.4 README could not locate the ipfw/pf slowdown from sampled profiles
(cycle shares were unchanged). Counting mode at line rate does: system-wide
`pmcstat` counting over 12 s windows, divided by the packets the DUT actually
forwarded (cxl1 output counter), 3 iterations per kernel. Data and scripts are
under [`counting/`](counting/).

Per forwarded packet, inet4, mean of 3 iterations:

| configuration  | kernel | instructions | cycles | icache misses | icache fill stall cycles | ITLB fill stall cycles |
|----------------|--------|--------------|--------|---------------|--------------------------|------------------------|
| forwarding     | 2.3    | 2587         | 3371   | 4.8           | 54                       | 4.1                    |
| forwarding     | 2.4    | 2616         | 3380   | 13.9          | 166                      | 3.7                    |
| forwarding     | 2.4 ordered | 2590    | 3150   | 3.3           | 35                       | 0.3                    |
| ipfw-stateless | 2.3    | 3726         | 4748   | 26.9          | 236                      | 6.1                    |
| ipfw-stateless | 2.4    | 3793         | 5254   | 71.0          | 708                      | 5.1                    |
| ipfw-stateless | 2.4 ordered | 3784    | 4562   | 18.7          | 183                      | 1.3                    |
| pf-stateless   | 2.3    | 6282         | 13693  | 316.4         | 2906                     | 785.0                  |
| pf-stateless   | 2.4    | 6489         | 14822  | 362.0         | 3547                     | 656.2                  |
| pf-stateless   | 2.4 ordered | 6425    | 12058  | 270.3         | 2675                     | 5.0                    |

The 2.3 and 2.4 rows come from two counting runs (one per event set, see
`counting/2.3-vs-2.4*.txt`); cycles agree within 1% between them. The
ordered rows come from an A/B against a kernel built from the same sources and
config without ordering ("BASE" in `counting/BASE-vs-ORD.txt`), whose figures
match the 2.4 image kernel within 1%.

2.4 executes 1 to 3% more instructions per packet than 2.3, which does not
explain a 10% throughput loss. What changes is instruction fetch: on
ipfw-stateless the L1 instruction cache misses 2.6 times more often per
packet (26.9 to 71.0) and the fetch unit stalls three times longer. The
Silvermont L1 icache is 32 KB, 8-way, 64 sets of 64 B lines, and the hot path
of these configurations is about the same size, so which functions collide in
the same sets depends on their addresses modulo 4 KB. The 2.4 kernel text is
208 KB larger with no configuration change; that shifts every function and
the ipfw hot path happens to land with more conflicting lines. The extra
misses are spread over the whole path (driver, ether, ip, pfil), not inside
ipfw or pf, which is why sampled profiles showed no single function growing.

Packing the hot functions contiguously removes most conflict misses (icache
misses per packet -73% on forwarding, -71% on ipfw) and, on pf, also nearly
all ITLB fill stalls (653 to 5 cycles per packet), presumably because the
hot code now spans fewer pages (not verified). Cycles per packet drop 7.1% (forwarding), 13.1% (ipfw)
and 17.8% (pf), with the same instruction count. This is the gain the
throughput table shows.

# Kernel

[`kernel/ORD`](kernel/ORD) is the kernel configuration: it includes the stock
BSDRP-AMD64 configuration (`BSDRP/kernels/amd64`) and only adds

```
makeoptions	CONF_CFLAGS=-ffunction-sections
makeoptions	LDFLAGS=--symbol-ordering-file=/path/to/order.txt
```

`-ffunction-sections` puts each function in its own section so the linker
can move it; `--symbol-ordering-file` makes lld place the listed functions
first, in the listed order. The generated code is unchanged, only addresses
move. Modules (`ipfw.ko`, `pf.ko`, `if_cxgbe.ko`) are not reordered.

[`kernel/order.txt`](kernel/order.txt) lists 93 kernel functions (52 KB of
code), sorted by their mean self share of cycles
([`kernel/weights.txt`](kernel/weights.txt), percent) over the seven 2.4
flamegraphs in [`../fbsd16-n316428.BSDRP.2.4/PMC/`](../fbsd16-n316428.BSDRP.2.4/PMC/),
keeping kernel functions above 0.02%. Those profiles are inet4 only, which
explains the smaller inet6 gains above.

The ordering is specific to these sources and this workload: functions
renamed in later sources silently drop out of the list, and code paths absent
from the profiles (inet6 here) get no benefit.
