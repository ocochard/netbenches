Impact of enabling firewalls on forwarding performance, iflib mp_ring transmit path
  - PC Engines APU2C4 (quad core AMD GX-412T Processor 1 GHz)
  - 3 Intel i210AT Gigabit Ethernet ports
  - FreeBSD 16-CURRENT n316428 (BSDRP 2.4), BSDRP-AMD64 kernel, no option RSS
  - `net.iflib.prefer_mpring="1"` added to every config set's
    `boot/loader.conf.local`, so the `tx_abdicate=1` lines in `sysctl.conf`
    apply again: the transmit path of BSDRP 2.3
    (example set archived in [`configs/`](configs/))
  - 2000 flows of smallest UDP packets
  - Traffic load at 1.489Mpps inet4 / 1.453Mpps inet6 (Gigabit line-rate)
  - 5 iterations per data point, reboot between each
  - Generator: sm1, as for the other APU2 sets

Every one of the 70 iterations recorded `net.iflib.prefer_mpring: 1` on the
DUT before traffic (`RAW/*.before`).

![Impact of enabling firewalls on forwarding performance on FreeBSD 16-CURRENT n316428 with prefer_mpring](graph.png)

Median values (pps), against the same image with its default transmit path
([`fbsd16-n316428.BSDRP.2.4`](../fbsd16-n316428.BSDRP.2.4/README.md)) and
against [`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md):

| configuration  | AF    | prefer_mpring | 2.4 default | delta  | 2.3    | delta  | spread |
|----------------|-------|---------------|-------------|--------|--------|--------|--------|
| forwarding     | inet4 | 846917        | 652436      | +29.8% | 965776 | -12.3% | 4.2%   |
| forwarding     | inet6 | 865237        | 772946      | +11.9% | 915611 | -5.5%  | 5.1%   |
| ipf-stateful   | inet4 | 244581        | 212079      | +15.3% | 268170 | -8.8%  | 1.5%   |
| ipf-stateful   | inet6 | 252024        | 212181      | +18.8% | 275307 | -8.5%  | 3.9%   |
| ipf-stateless  | inet4 | 390238        | 324622      | +20.2% | 435643 | -10.4% | 1.8%   |
| ipf-stateless  | inet6 | 333907        | 275245      | +21.3% | 364259 | -8.3%  | 4.2%   |
| ipfw-stateful  | inet4 | 500180        | 388302      | +28.8% | 566841 | -11.8% | 4.5%   |
| ipfw-stateful  | inet6 | 417624        | 355535      | +17.5% | 471844 | -11.5% | 11.4%  |
| ipfw-stateless | inet4 | 605699        | 449815      | +34.7% | 740992 | -18.3% | 0.9%   |
| ipfw-stateless | inet6 | 537989        | 454780      | +18.3% | 676658 | -20.5% | 2.2%   |
| pf-stateful    | inet4 | 275268        | 226989      | +21.3% | 304591 | -9.6%  | 1.6%   |
| pf-stateful    | inet6 | 276914        | 221137      | +25.2% | 309438 | -10.5% | 1.1%   |
| pf-stateless   | inet4 | 258187        | 205007      | +25.9% | 278955 | -7.4%  | 1.1%   |
| pf-stateless   | inet6 | 236337        | 190952      | +23.8% | 268687 | -12.0% | 0.7%   |

Spread is (max-min) over median for this run.

Observations:

On this hardware the mp_ring transmit path beats the new simple_tx default on
every configuration, by 12% to 35%. The gain is not limited to plain
forwarding: every firewall configuration gains at least 15%. Until the
simple_tx regression is fixed upstream, `net.iflib.prefer_mpring="1"` is the
faster setting for an APU2.

Even with the BSDRP 2.3 transmit path restored, n316428 stays 5 to 20% below
n313366 on every configuration. ipfw loses the most (-11.5% to -20.5%), then
pf (-7.4% to -12.0%) and ipf (-8.3% to -10.4%); plain forwarding loses 12.3%
on inet4 and 5.5% on inet6. On the two Atom C2758 machines with the same image
([Intel 82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md),
[Chelsio T520-SO](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316428.BSDRP.2.4/README.md)),
plain forwarding gained and ipfw and pf lost 6 to 16%, so the ipfw/pf part of
this remainder is consistent across platforms. The APU2 also loses on plain
forwarding and on ipf, which the Atoms do not; the cause of either loss has
not been traced.

This run measures `net.iflib.prefer_mpring=1` on igb with this CPU only; it
says nothing about other iflib drivers.
