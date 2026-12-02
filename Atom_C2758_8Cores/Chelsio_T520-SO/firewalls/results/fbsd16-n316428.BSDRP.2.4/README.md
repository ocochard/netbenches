# Impact of firewalls on forwarding performance

Lab:
  - [SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)](https://www.supermicro.com/en/products/system/1U/5018/SYS-5018A-FTN4.cfm)
  - Chelsio T520-SO (10-Gigabit)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel, no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), the same node as the n313366 baseline,
    through the switch10g-lab bench VLANs

# Results

## Graph

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428](graph.png)

Median values (pps):

| configuration  | inet4   | inet6   |
|----------------|---------|---------|
| forwarding     | 5650659 | 5251403 |
| ipf-stateful   | 645400  | 857243  |
| ipf-stateless  | 1085076 | 1049143 |
| ipfw-stateful  | 2910034 | 2431457 |
| ipfw-stateless | 3579167 | 3246581 |
| pf-stateful    | 1605145 | 1414968 |
| pf-stateless   | 1295067 | 1156755 |

Spread (max-min over median) is at most 4.8% on every data point except
forwarding inet4 (11.7%), where one iteration out of five ran at 5.07 Mpps
against 5.65 to 5.75 Mpps for the other four. The n313366 forwarding inet4 set
had the same kind of outlier (minimum 4.79 Mpps).

## Version delta against [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)

Same board, same generator, same config sets:

| configuration  | n313366 inet4 | n316428 inet4 | delta  | n313366 inet6 | n316428 inet6 | delta  |
|----------------|---------------|---------------|--------|---------------|---------------|--------|
| forwarding     | 5555293       | 5650659       | +1.7%  | 5066834       | 5251403       | +3.6%  |
| ipf-stateful   | 644450        | 645400        | +0.1%  | 884726        | 857243        | -3.1%  |
| ipf-stateless  | 1086712       | 1085076       | -0.2%  | 1061925       | 1049143       | -1.2%  |
| ipfw-stateful  | 3195142       | 2910034       | -8.9%  | 2849927       | 2431457       | -14.7% |
| ipfw-stateless | 4042203       | 3579167       | -11.5% | 3875365       | 3246581       | -16.2% |
| pf-stateful    | 1704808       | 1605145       | -5.8%  | 1686950       | 1414968       | -16.1% |
| pf-stateless   | 1387331       | 1295067       | -6.7%  | 1288081       | 1156755       | -10.2% |

## Observations

This is the cleanest version comparison of the three n316428 firewalls sets:
cxgbe does not use iflib, so the iflib transmit path change that hit the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md)
cannot apply here.

Plain forwarding gains 1.7% (inet4) and 3.6% (inet6), and ipf is flat
(-3.1% to +0.1%). ipfw and pf lose 5.8 to 16.2%, inet6 more than inet4.
The [Intel 82599](../../../../Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md)
in this same machine shows the same split, so the cost sits in ipfw and pf
(or in something they share and ipf does not), not in the NIC driver. The
cause has not been traced.

pf-stateful remains faster than pf-stateless (1605145 vs 1295067 on inet4,
+23.9%), as on n313366.

## CPU profiling (hwpmc / flamegraph)

Profiled each configuration with `hwpmc` (event `cpu_clk_unhalted.core_p`,
20 s window started 12 s into a rate-limited blast) while forwarding IPv4
60 B frames, at **exactly the offered rates of the n313366 profiles**
([`PMC/capture-rates.txt`](PMC/capture-rates.txt)), so each row compares with
the same row of [`../fbsd16-n313366.BSDRP.2.3/PMC/`](../fbsd16-n313366.BSDRP.2.3/PMC/).
Flamegraphs and folded call graphs are under [`PMC/`](PMC/).

| configuration  | offered   | n313366 idle | n316428 idle | n313366 cycles in firewall | n316428 cycles in firewall |
|----------------|-----------|--------------|--------------|----------------------------|----------------------------|
| forwarding     | 2220 Kpps | 2.3%         | 1.9%         | 0.0%                       | 0.0%                       |
| ipfw-stateless | 1610 Kpps | 1.8%         | 1.7%         | 21.1%                      | 21.9%                      |
| ipfw-stateful  | 1270 Kpps | 1.5%         | 1.8%         | 31.4%                      | 30.4%                      |
| pf-stateful    | 680 Kpps  | 0.8%         | 1.1%         | 48.0%                      | 47.8%                      |
| pf-stateless   | 550 Kpps  | 0.7%         | 0.9%         | 52.7%                      | 50.4%                      |
| ipf-stateless  | 430 Kpps  | 0.6%         | 0.9%         | 54.8%                      | 64.8%                      |
| ipf-stateful   | 250 Kpps  | 0.5%         | 0.6%         | 68.7%                      | 75.6%                      |

"Cycles in firewall" is the share of non-idle samples whose stack passes
through a `pfil_*`, `ipfw_*`, `pf_test`/`pf_check_*`/`pf_find_state` or
`ipf_*`/`fr_check` frame, computed the same way on both versions (it is a
broader match than the one used in the n313366 README, hence the different
n313366 figures). The receiver matched the sender within 0.03% on every
capture except ipf-stateful (0.7% short, as in n313366).

**The profiles do not localise the ipfw/pf slowdown.** The share of cycles
spent inside ipfw and pf is unchanged within 2.3 points, and no leaf function
grows by more than 1.5 points in the ipfw or pf captures. The leaves that do
grow (`fib4_hash_forwarded`, `parse_pkt`, `ether_nh_input`,
`write_txpkt_wr`) grow in the plain forwarding capture too, where 2.4 is not
slower. `fib4_hash_forwarded` is new in BSDRP 2.4 (the
`freebsd.ecmp-hash-forwarded.patch` BSDRP patch): with
`net.route.hash_forward=0` it still costs an out-of-line call per forwarded
packet, 0.4 to 0.8% of cycles here.

ipf is the one firewall whose share grows (+7 to +10 points), while its
throughput is unchanged; the profiles cannot tell whether ipf became more
expensive or everything around it became cheaper.

This method has a known limit on this machine: even at 40% of each
configuration's median the 8 cores are 98-99% busy on both versions, so the
shares say where the cycles go but not how many cycles a packet costs, and a
cost spread evenly over the path, or one that only appears at saturation
(contention), cannot show up.

Update: counting mode located it. The slowdown is L1 instruction cache
conflict misses caused by the kernel code layout, not extra work per packet;
a kernel linked with a profile-guided function order recovers it, see
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md).
