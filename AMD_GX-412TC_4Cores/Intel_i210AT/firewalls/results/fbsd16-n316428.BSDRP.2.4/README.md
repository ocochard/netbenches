Impact of enabling firewalls on forwarding performance
  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel, no option RSS
  - iflib simple_tx transmit path (the new FreeBSD default, see below)
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1 (Supermicro, i350 igb1/igb2), the same node as the
    n313366 baseline; its configuration is archived in
    [`../../lab/generator/`](../../lab/generator/)

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428](graph.png)

Median values (pps):

| configuration  | inet4  | inet6  |
|----------------|--------|--------|
| forwarding     | 652436 | 772946 |
| ipf-stateful   | 212079 | 212181 |
| ipf-stateless  | 324622 | 275245 |
| ipfw-stateful  | 388302 | 355535 |
| ipfw-stateless | 449815 | 454780 |
| pf-stateful    | 226989 | 221137 |
| pf-stateless   | 205007 | 190952 |

Spread (max-min over median) is at most 2.5% on every data point except
ipfw-stateful inet6 (9.1%) and ipfw-stateless inet6 (3.4%).

Version delta against [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)
(same board, same generator, same config sets):

| configuration  | n313366 inet4 | n316428 inet4 | delta  | n313366 inet6 | n316428 inet6 | delta  |
|----------------|---------------|---------------|--------|---------------|---------------|--------|
| forwarding     | 965776        | 652436        | -32.4% | 915611        | 772946        | -15.6% |
| ipf-stateful   | 268170        | 212079        | -20.9% | 275307        | 212181        | -22.9% |
| ipf-stateless  | 435643        | 324622        | -25.5% | 364259        | 275245        | -24.4% |
| ipfw-stateful  | 566841        | 388302        | -31.5% | 471844        | 355535        | -24.6% |
| ipfw-stateless | 740992        | 449815        | -39.3% | 676658        | 454780        | -32.8% |
| pf-stateful    | 304591        | 226989        | -25.5% | 309438        | 221137        | -28.5% |
| pf-stateless   | 278955        | 205007        | -26.5% | 268687        | 190952        | -28.9% |

Observations:

Every configuration lost 16 to 39%. The sender always offered full line rate
(sender median 1,488,852 pps on forwarding inet4) and the receiver held a
steady rate through each blast, so these are DUT ceilings, not generator or
measurement artifacts.

The main cause is a change of transmit path, not of tuning. Since FreeBSD
main 29fcb855668, iflib uses its simple transmit path by default
(`net.iflib.prefer_mpring=0`, `dev.igb.N.iflib.simple_tx=1`), and that path
ignores `tx_abdicate`. The config sets still set
`dev.igb.N.iflib.tx_abdicate=1`, exactly as for n313366, but on this kernel
the line has no effect: n313366 ran mp_ring with tx_abdicate, this run ran
simple_tx. Verified live on the DUT:

```
net.iflib.prefer_mpring: 0
dev.igb.1.iflib.simple_tx: 1
dev.igb.2.iflib.simple_tx: 1
dev.igb.2.iflib.tx_abdicate: 1
```

A same-session A/B on this kernel, with `net.iflib.prefer_mpring="1"` restoring
the n313366 transmit path, recovers about two thirds of the forwarding loss
(+29.7% inet4, +14.5% inet6). See
[`../fbsd16-n316428.BSDRP.2.4.tx-path/`](../fbsd16-n316428.BSDRP.2.4.tx-path/README.md).
All seven configurations re-run with that tunable gain 12 to 35%, see
[`../fbsd16-n316428.BSDRP.2.4.prefer_mpring/`](../fbsd16-n316428.BSDRP.2.4.prefer_mpring/README.md).

The rest of the loss (about -12.5% inet4 and -6% inet6 on forwarding, with the
old transmit path restored) is not explained yet. The two Atom C2758 sets
measured with the same image
([Intel 82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md),
[Chelsio T520-SO](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md))
forward slightly faster than on n313366, while their ipfw and pf sets lose 6
to 16% and ipf stays flat. That points to a separate ipfw/pf cost on top of
the igb transmit path change, but this has not been traced.
