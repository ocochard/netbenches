# Impact of firewalls on forwarding performance, function-ordered kernel

Same bench as [`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)
(same image, userland, config sets and generator); only the kernel differs. It
is the BSDRP-AMD64 kernel from the same sources, recompiled with
`-ffunction-sections` and linked with a generic, multi-platform function order
(see [Kernel](#kernel)). The iflib transmit path is the 2.4 default
(simple_tx); the same kernel with `net.iflib.prefer_mpring=1` is in
[`fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md).

  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel with a generic
    function order (`kern.build_id` 3f4d06bb7155768760e4330b93b1a071d8e68379,
    checked before each of the 70 runs, see `RAW/*.before`), no option RSS
  - Config sets: the unchanged [`configs/`](../../configs/)
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1, as for the other APU2 sets

The bench ran with a copy of
[`bench-lab-2nodes.config`](../../../bench-lab-2nodes.config) whose
`IS_DUT_ONLINE_CMD` checks the igb1/igb2 link state instead of pinging the
lab addresses: sm1 was carrying another lab's addresses at the time, so the
ping check could not work. Nothing else changed.

# Results

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428, function-ordered kernel](graph.png)

Median values (pps), against the stock 2.4 kernel
([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)), the
stock kernel with mp_ring
([`fbsd16-n316428.BSDRP.2.4.prefer_mpring`](../fbsd16-n316428.BSDRP.2.4.prefer_mpring/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | ordered | 2.4    | delta  | 2.4 mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|---------|--------|--------|-------------|--------|--------|--------|--------|
| forwarding     | inet4 | 872000  | 652436 | +33.7% | 846917      | +3.0%  | 965776 | -9.7%  | 2.3%   |
| forwarding     | inet6 | 786440  | 772946 | +1.7%  | 865237      | -9.1%  | 915611 | -14.1% | 1.4%   |
| ipf-stateful   | inet4 | 214554  | 212079 | +1.2%  | 244581      | -12.3% | 268170 | -20.0% | 1.6%   |
| ipf-stateful   | inet6 | 206597  | 212181 | -2.6%  | 252024      | -18.0% | 275307 | -25.0% | 8.8%   |
| ipf-stateless  | inet4 | 341955  | 324622 | +5.3%  | 390238      | -12.4% | 435643 | -21.5% | 14.6%  |
| ipf-stateless  | inet6 | 294366  | 275245 | +6.9%  | 333907      | -11.8% | 364259 | -19.2% | 2.4%   |
| ipfw-stateful  | inet4 | 371002  | 388302 | -4.5%  | 500180      | -25.8% | 566841 | -34.5% | 1.6%   |
| ipfw-stateful  | inet6 | 362678  | 355535 | +2.0%  | 417624      | -13.2% | 471844 | -23.1% | 7.5%   |
| ipfw-stateless | inet4 | 482496  | 449815 | +7.3%  | 605699      | -20.3% | 740992 | -34.9% | 1.2%   |
| ipfw-stateless | inet6 | 507427  | 454780 | +11.6% | 537989      | -5.7%  | 676658 | -25.0% | 4.4%   |
| pf-stateful    | inet4 | 252020  | 226989 | +11.0% | 275268      | -8.4%  | 304591 | -17.3% | 1.9%   |
| pf-stateful    | inet6 | 245083  | 221137 | +10.8% | 276914      | -11.5% | 309438 | -20.8% | 2.8%   |
| pf-stateless   | inet4 | 206631  | 205007 | +0.8%  | 258187      | -20.0% | 278955 | -25.9% | 0.5%   |
| pf-stateless   | inet6 | 203055  | 190952 | +6.3%  | 236337      | -14.1% | 268687 | -24.4% | 0.5%   |

Spread is (max-min) over median for this run.

Observations:

Plain inet4 forwarding gains 33.7% and reaches the mp_ring figure, but on the
simple_tx path the firewall configurations gain at most 11.6%, and
ipfw-stateful inet4 loses 4.5%. The mp_ring setting alone beats this kernel
on 13 of the 14 data points. The ordered kernel and mp_ring are
complementary, not alternatives: combined, they recover 2.3 throughput (see
the [prefer_mpring set](../fbsd16-n316428.BSDRP.2.4.function-ordering.prefer_mpring/README.md)).
One likely reason for the small gain here: the iflib functions in the order
list come from 2.3 profiles, which used mp_ring, so the simple_tx transmit
functions are not in the ordered block. This has not been verified.

# Why it helps: per-packet counters

Counting mode at line rate, stock 2.4 kernel against this kernel (simple_tx,
unchanged config sets). For each run the DUT counts the whole blast
system-wide with `pmcstat` (instructions, cycles, plus two events), started
while idle because at line rate the 4-core APU2 starves userland; per-packet
figures divide by the igb2 output counter read before and after. Two blasts
per run (event set A: `IC_MISS`, `IC_INSTRUCTION_FETCH_STALL`; set B: the two
ITLB events), 5 runs per kernel with a reboot each, so 10 cycle samples and 5
icache samples per point. Data and scripts are under [`counting/`](counting/)
(`STOCK-vs-GEN.txt` is the parsed output, `ms/` the ministat inputs).

Per forwarded packet, mean values; the delta is ministat's difference at 95%
confidence:

| configuration  | AF    | instructions stock / ordered | cycles stock / ordered | delta            | icache misses stock / ordered | delta            |
|----------------|-------|------------------------------|------------------------|------------------|-------------------------------|------------------|
| forwarding     | inet4 | 2971 / 2902                  | 5326 / 3984            | -25.2% +/- 0.5%  | 100.2 / 49.8                  | -50.3% +/- 1.2%  |
| forwarding     | inet6 | 3099 / 3074                  | 4534 / 4376            | -3.5% +/- 1.2%   | 66.3 / 57.4                   | -13.4% +/- 2.2%  |
| ipfw-stateless | inet4 | 4219 / 4182                  | 7823 / 7174            | -8.3% +/- 3.0%   | 149.1 / 139.0                 | -6.7% +/- 1.3%   |
| ipfw-stateless | inet6 | 4438 / 4392                  | 7609 / 6755            | -11.2% +/- 0.7%  | 146.0 / 116.1                 | -20.5% +/- 0.9%  |
| pf-stateless   | inet4 | 7012 / 6989                  | 16852 / 16571          | -1.7% +/- 0.3%   | 386.3 / 397.0                 | +2.8% +/- 0.7%   |
| pf-stateless   | inet6 | 7609 / 7568                  | 18011 / 16756          | -7.0% +/- 0.7%   | 417.5 / 389.4                 | -6.7% +/- 0.6%   |

The instruction count barely moves (-0.3% to -2.3%); the cycles saved come
from instruction fetch. On plain inet4 forwarding the icache misses per
packet are halved, and cycles per packet drop 25%, which matches the +33.7%
throughput. The firewall paths gain less: pf's hot code is much larger than
the 32 KB L1 instruction cache, so packing the shared forwarding path in
front of it removes few misses (pf-stateless inet4 even misses 2.8% more,
yet still spends 1.7% fewer cycles). One stock ipfw-stateless inet4 run is an
outlier (8907 cycles per packet), which widens that interval.

# Kernel

[`kernel/GEN`](kernel/GEN) is the kernel configuration: it includes the stock
BSDRP-AMD64 configuration (`BSDRP/kernels/amd64`) and only adds

```
makeoptions	CONF_CFLAGS=-ffunction-sections
makeoptions	LDFLAGS=--symbol-ordering-file=/path/to/gen-order.txt
```

`-ffunction-sections` (clang) puts each function in its own section so the
linker can move it; `--symbol-ordering-file` makes lld place the listed
functions first, in the listed order. The generated code is unchanged, only
addresses move. Modules (`ipfw.ko`, `pf.ko`, `ipl.ko`) are not reordered.

Unlike the [Atom C2758 profile-ordered kernel](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316428.BSDRP.2.4.function-ordering/README.md),
whose order came from that machine's own profiles, this order is meant to be
hardware-generic. [`kernel/gen-order.txt`](kernel/gen-order.txt) lists 119
functions in four groups:

1. 60 functions hot in all three of these profile sets, sorted by summed
   self share of non-idle cycles: Atom C2758 / Chelsio T520-SO 2.4
   ([`kernel/t520.w`](kernel/t520.w)), Atom C2758 / Intel 82599 2.3
   ([`kernel/ix.w`](kernel/ix.w)) and this APU2 2.3
   ([`kernel/apu.w`](kernel/apu.w)), each keeping functions above 0.02%
   (weights in percent, from the `PMC/*.folded.txt` files of those result
   sets). This is the shared forwarding core: `ip_tryforward`,
   `ether_output`, `ip_input`, `netisr_dispatch_src`, mbuf and UMA, locks,
   `fib4_lookup`, interrupt entry.
2. The `mem*` variants (`memcpy_erms`, `memmove_erms`, ...).
3. The IPv6 forwarding path (`ip6_tryforward`, `ip6_input`, `nd6_resolve`,
   `fib6_lookup`, ...), absent from the inet4-only profiles.
4. Functions hot on both iflib machines (82599 and i210), excluding NIC driver
   functions: iflib, busdma, taskqueue and sleepqueue functions.

Assembler functions move with their whole source file's section, so
`support.S` brings all its `mem*` variants and `exception.S` brings the
interrupt entry and `doreti` along; the ordered block spans about 87 KB.

The ordering is specific to these sources: functions renamed in later
sources silently drop out of the list.
