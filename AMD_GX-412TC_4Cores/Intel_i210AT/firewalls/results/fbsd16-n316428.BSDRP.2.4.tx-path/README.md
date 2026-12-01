# iflib transmit path on APU2: simple_tx (new default) versus mp_ring

Same-session A/B on FreeBSD 16-CURRENT n316428 (BSDRP 2.4) explaining most of
the forwarding loss measured in
[`../fbsd16-n316428.BSDRP.2.4/`](../fbsd16-n316428.BSDRP.2.4/README.md).

Since FreeBSD main 29fcb855668, iflib transmits through its simple path by
default (`net.iflib.prefer_mpring=0`, so `dev.igb.N.iflib.simple_tx=1`), and
that path ignores `tx_abdicate`. BSDRP 2.3 (n313366) ran the mp_ring path with
`tx_abdicate=1`.

Lab:
  - PC Engines APU2C4 (quad core AMD GX-412T 1 GHz), Intel i210AT (igb)
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), no option RSS
  - 2000 flows of smallest UDP packets, Gigabit line rate offered
  - 5 iterations per data point, reboot between each
  - Generator sm1, as for the firewalls sets

Two config sets, identical except one loader tunable:
  - `forwarding`: the firewalls `forwarding` set, unchanged (simple_tx)
  - `forwarding-mpring`: the same plus `net.iflib.prefer_mpring="1"` in
    `boot/loader.conf.local`, so the `tx_abdicate=1` already in `sysctl.conf`
    applies again (archived in [`configs/`](configs/))

Every iteration records the transmit path the DUT actually ran before traffic
(`RAW/*.before`) and the per-queue transmit counters of the egress port after
traffic (`RAW/*.after`). The `.before` files read `prefer_mpring: 0` /
`simple_tx: 1` for the 10 `forwarding` runs and `prefer_mpring: 1` /
`simple_tx: 0` for the 10 `forwarding-mpring` runs. The `.after` files show
egress spread evenly over the four transmit queues of igb2 with no ring drops
on mp_ring.

## Results

Median values (pps):

| transmit path              | inet4  | inet6  |
|----------------------------|--------|--------|
| simple_tx (default)        | 651687 | 752448 |
| mp_ring + tx_abdicate      | 845480 | 861853 |
| n313366 reference (mp_ring)| 965776 | 915611 |

ministat, mp_ring versus simple_tx:

```
inet4: Difference at 95.0% confidence  176922 +/- 27137.6  (27.2% +/- 4.2%)
inet6: Difference at 95.0% confidence  102063 +/- 15690.7  (13.5% +/- 2.2%)
```

The mp_ring inet4 set is the noisier one (min 788682, max 846885, one low
iteration); the other three sets have a spread (max-min over median) of 3.7%
or less.

## Observations

On this 1 GHz APU2 the new default transmit path is the slower one: switching
back to mp_ring with `tx_abdicate=1` gains 27% on inet4 and 14% on inet6. It
recovers about two thirds of the n313366 to n316428 forwarding loss (194k of
314k pps on inet4, 109k of 163k on inet6).

This is not a property of simple transmit as such. On the same box, the
pre-29fcb855668 simple_tx forwarded 1,001,291 pps, faster than mp_ring
([`../../../simple_tx/results/fbsd16-n311215.D58513/`](../../../simple_tx/results/fbsd16-n311215.D58513/README.md)).
The regression comes with the reworked simple path that became the default.

With the old transmit path restored, n316428 still forwards 12.5% (inet4) and
6% (inet6) less than n313366; that remainder has another cause.

Until this is resolved upstream, `net.iflib.prefer_mpring="1"` (with
`tx_abdicate=1` in `sysctl.conf`) is the faster setting on this hardware. It
has only been measured on igb with this CPU: the Atom C2758 with an Intel
82599 (also iflib) forwards slightly faster on n316428 than on n313366 with
the new default.
