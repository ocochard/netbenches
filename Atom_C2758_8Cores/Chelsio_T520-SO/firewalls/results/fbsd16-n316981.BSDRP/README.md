# Impact of firewalls on forwarding performance, FreeBSD n316981 (mp_ring removed from iflib)

FreeBSD 16-CURRENT n316981 removes the iflib mp_ring tx queuing mechanism and
reworks the iflib tx path. cxgbe is not an iflib driver (it keeps its own
ring), so this set is the control of the
[APU2](../../../../../AMD_GX-412TC_4Cores/Intel_i210AT/firewalls/results/fbsd16-n316981.BSDRP/README.md)
and [Intel 82599](../../../../Intel_82599/firewalls/results/fbsd16-n316981.BSDRP/README.md)
sets: it shows how much the other FreeBSD changes between n316428 and n316981
move the results, on the same image.

The full upgrade image `BSDRP-n316981-upgrade-amd64.img` was flashed. Its
kernel is linked with the generic function order list, as in the 2.4 image
built from 425460b
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md)).
The config sets are the unchanged [`configs/`](../../configs/).

Lab:
  - [SuperMicro SuperServer 5018A-FTN4 (8 cores Atom C2758 at 2.4GHz)](https://www.supermicro.com/en/products/system/1U/5018/SYS-5018A-FTN4.cfm)
  - Chelsio T520-SO (10-Gigabit)
  - BSDRP image `BSDRP-n316981-upgrade-amd64.img`, FreeBSD 16-CURRENT n316981,
    BSDRP-AMD64 kernel (`kern.build_id` 9410dbd882b2a9fc273b506a2abdeb78afd2f83a),
    no option RSS
  - 2000 flows of smallest UDP packets
  - 2 static routes
  - Traffic load at 14.88 Mpps (10-Gigabit line rate)
  - cxgbe TOE/RDMA/iSCSI/FCoE capabilities disabled, pause frames off
  - 5 iterations per data point, reboot between each
  - Generator: bigone (ix0/ix1), through the switch10g-lab bench VLANs

Every one of the 70 iterations recorded this build-id before traffic
(`RAW/*.before`).

# Results

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316981](graph.png)

Against 2.3, the stock 2.4 image and the 2.4 image with function ordering
(data in `compare-inet4.data` / `compare-inet6.data`, plot with
`gnuplot compare.plt`):

![inet4: BSDRP 2.3 vs stock 2.4 vs 2.4 ordered vs n316981](compare-inet4.png)

![inet6: BSDRP 2.3 vs stock 2.4 vs 2.4 ordered vs n316981](compare-inet6.png)

Median values (pps), against the 2.4 image with function ordering
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md),
labelled "2.4 + mp_ring" in the graphs for consistency with the other NICs;
the setting is inert on cxgbe), the stock 2.4 image
([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)) and 2.3
([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | n316981 | 2.4 ordered | delta | 2.4     | delta  | 2.3     | delta  | spread |
|----------------|-------|---------|-------------|-------|---------|--------|---------|--------|--------|
| forwarding     | inet4 | 5856008 | 5950007     | -1.6% | 5650659 | +3.6%  | 5555293 | +5.4%  | 7.5%   |
| forwarding     | inet6 | 5365212 | 5262030     | +2.0% | 5251403 | +2.2%  | 5066834 | +5.9%  | 3.8%   |
| ipf-stateful   | inet4 | 651085  | 660388      | -1.4% | 645400  | +0.9%  | 644450  | +1.0%  | 1.7%   |
| ipf-stateful   | inet6 | 930340  | 905412      | +2.8% | 857243  | +8.5%  | 884726  | +5.2%  | 4.9%   |
| ipf-stateless  | inet4 | 1080592 | 1095519     | -1.4% | 1085076 | -0.4%  | 1086712 | -0.6%  | 0.9%   |
| ipf-stateless  | inet6 | 1078436 | 1081268     | -0.3% | 1049143 | +2.8%  | 1061925 | +1.6%  | 1.4%   |
| ipfw-stateful  | inet4 | 3268422 | 3371270     | -3.1% | 2910034 | +12.3% | 3195142 | +2.3%  | 1.3%   |
| ipfw-stateful  | inet6 | 2799940 | 2923937     | -4.2% | 2431457 | +15.2% | 2849928 | -1.8%  | 4.3%   |
| ipfw-stateless | inet4 | 4236756 | 4310537     | -1.7% | 3579167 | +18.4% | 4042203 | +4.8%  | 13.4%  |
| ipfw-stateless | inet6 | 3807717 | 3736330     | +1.9% | 3246581 | +17.3% | 3875365 | -1.7%  | 5.3%   |
| pf-stateful    | inet4 | 1944429 | 1909237     | +1.8% | 1605145 | +21.1% | 1704808 | +14.1% | 4.1%   |
| pf-stateful    | inet6 | 1666548 | 1626280     | +2.5% | 1414968 | +17.8% | 1686950 | -1.2%  | 1.5%   |
| pf-stateless   | inet4 | 1471646 | 1564661     | -5.9% | 1295067 | +13.6% | 1387331 | +6.1%  | 0.5%   |
| pf-stateless   | inet6 | 1297876 | 1304248     | -0.5% | 1156755 | +12.2% | 1288081 | +0.8%  | 0.6%   |

Spread is (max-min) over median for this run. The ipfw-stateless inet4 spread
comes from two iterations (3.69 and 3.89 Mpps); the other three are between
4.24 and 4.25 Mpps. Forwarding inet4 ranges from 5.59 to 6.03 Mpps, as in the
earlier T520 sets.

## Observations

As expected for a non-iflib driver, n316981 is level with the 2.4 ordered
image: 13 of 14 data points are within 4.2%, moving both ways
(-4.2% to +2.8%). The exception is pf-stateless inet4 (-5.9%, with 0.5% and
1.6% spreads on the two sets), which is not explained by these data. So the
FreeBSD changes other than the iflib tx path cost the 10G Atom little;
most of what the APU2 and the 82599 lose on n316981 is the iflib tx path.

The bench log is [`../run-n316981.log`](../run-n316981.log).

## CPU profiles

[`PMC/`](PMC/) holds hwpmc profiles of this kernel, taken as for the
[82599](../../../../Intel_82599/firewalls/results/fbsd16-n316981.BSDRP/README.md#cpu-profiles)
with [`PMC/profile10g.sh`](PMC/profile10g.sh) (event
`cpu_clk_unhalted.core_p`). The receiver got the offered rate on every
capture. They feed the generic call graph of
[`fbsd16-n316981.BSDRP.cdsort-generic`](../fbsd16-n316981.BSDRP.cdsort-generic/README.md).

| profile              | offered   | non-idle samples | in firewall | top leaf          | flamegraph |
|----------------------|-----------|------------------|-------------|-------------------|------------|
| forwarding           | 2220 Kpps | 5653307          | 0.0%        | `service_iq_fl`   | [svg](PMC/forwarding.svg) |
| forwarding inet6     | 2100 Kpps | 5934919          | 0.0%        | `service_iq_fl`   | [svg](PMC/forwarding.inet6.svg) |
| ipf-stateful         | 245 Kpps  | 5003136          | 76.9%       | `ipf_matchsrcdst` | [svg](PMC/ipf-stateful.svg) |
| ipf-stateless        | 430 Kpps  | 5358999          | 69.2%       | `lock_delay`      | [svg](PMC/ipf-stateless.svg) |
| ipfw-stateful        | 1270 Kpps | 6025865          | 31.2%       | `ipfw_chk`        | [svg](PMC/ipfw-stateful.svg) |
| ipfw-stateless       | 1610 Kpps | 5824821          | 20.4%       | `ipfw_chk`        | [svg](PMC/ipfw-stateless.svg) |
| ipfw-stateless inet6 | 1490 Kpps | 6003234          | 20.2%       | `ipfw_chk`        | [svg](PMC/ipfw-stateless.inet6.svg) |
| pf-stateful          | 680 Kpps  | 5902851          | 54.6%       | `pf_find_state`   | [svg](PMC/pf-stateful.svg) |
| pf-stateless         | 550 Kpps  | 5534358          | 52.3%       | `pf_test`         | [svg](PMC/pf-stateless.svg) |
