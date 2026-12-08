# Impact of firewalls on forwarding performance, FreeBSD n316981 with a regenerated hotness order list

On FreeBSD n316981 the BSDRP function order list
(`BSDRP/kernels/amd64.function-order`, built for n316428) is stale: three of
its functions were removed with mp_ring (`ifmp_ring_enqueue`,
`ifmp_ring_check_drainage`, `iflib_if_transmit`) and the new iflib transmit
functions are left at their default link position, about 9 MB away from the
ordered block (`iflib_transmit` at +0x8a9ae0). See
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

This set tests the obvious fix: regenerate the list with the same method as
the original (described in
[`fbsd16-n316428.BSDRP.2.4.function-ordering`](../fbsd16-n316428.BSDRP.2.4.function-ordering/README.md#kernel)),
using new APU2 profiles of the n316981 image kernel.

## Kernel

  - Profiles: the 7 firewall configurations, inet4, taken below saturation
    on the n316981 image kernel, archived in
    [`../fbsd16-n316981.BSDRP/PMC/`](../fbsd16-n316981.BSDRP/PMC/) with the
    driver script.
  - Weights: [`kernel/mkweights.py`](kernel/mkweights.py) with `MINW=0.02`
    (it reproduces the original `apu.w` byte for byte from the 2.3
    profiles). [`kernel/apu.w`](kernel/apu.w) comes from the n316981
    profiles; [`kernel/ix.w`](kernel/ix.w) and [`kernel/t520.w`](kernel/t520.w)
    are the original 82599 and Chelsio profiles, filtered to n316981 symbols.
  - List: [`kernel/gen-order.txt`](kernel/gen-order.txt), 121 functions in
    the same four groups as the original. The iflib group also takes the
    iflib functions hot on the APU2 alone, since the 82599 profile predates the
    new transmit path. Removed: `ifmp_ring_enqueue`,
    `ifmp_ring_check_drainage`, `iflib_if_transmit`, `if_altq_is_enabled`,
    `fpu_activate_sw`. Added: `iflib_transmit`, `iflib_transmit_locked`,
    `iflib_encap_locked`, `iflib_completed_tx_reclaim`, `lapic_handle_intr`,
    `intr_lookup_source`, `sleepq_resume_thread`. The listed functions cover
    62.0% of the APU2 non-idle cycles, against 55.9% for the old list.
  - Build: `make buildkernel` in the n316981 source tree the image was built
    from, BSDRP-AMD64 configuration with only the order file changed
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)); the kernel
    file alone was copied onto the image. `kern.build_id`
    31cf9baa1a06187b6d663bb599ee44961541dd76, recorded before traffic by all
    70 iterations (`RAW/*.before`).

The hand-build path is not a confound: the same build with the old list
places all 34148 text symbols at the same addresses as the image kernel.

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, regenerated hotness order list](graph.png)

Median values (pps):

| configuration  | AF    | this kernel | n316981 image (old list) | delta | 2.4 + mp_ring | delta | 2.3 | delta | spread |
|----------------|-------|-------------|--------------------------|-------|---------------|-------|-----|-------|--------|
| forwarding     | inet4 | 869299 | 947274 | -8.2% | 1074588 | -19.1% | 965776 | -10.0% | 0.8% |
| forwarding     | inet6 | 839714 | 866665 | -3.1% | 995980 | -15.7% | 915611 | -8.3% | 3.9% |
| ipf-stateful   | inet4 | 213377 | 232021 | -8.0% | 264383 | -19.3% | 268170 | -20.4% | 3.2% |
| ipf-stateful   | inet6 | 239447 | 233042 | +2.7% | 276960 | -13.5% | 275307 | -13.0% | 4.5% |
| ipf-stateless  | inet4 | 367558 | 406813 | -9.6% | 477697 | -23.1% | 435643 | -15.6% | 0.8% |
| ipf-stateless  | inet6 | 359793 | 339869 | +5.9% | 382603 | -6.0% | 364259 | -1.2% | 1.3% |
| ipfw-stateful  | inet4 | 351603 | 428014 | -17.9% | 589170 | -40.3% | 566841 | -38.0% | 0.7% |
| ipfw-stateful  | inet6 | 358091 | 381830 | -6.2% | 448559 | -20.2% | 471844 | -24.1% | 9.3% |
| ipfw-stateless | inet4 | 482701 | 564060 | -14.4% | 753135 | -35.9% | 740992 | -34.9% | 0.5% |
| ipfw-stateless | inet6 | 495753 | 566820 | -12.5% | 667606 | -25.7% | 676658 | -26.7% | 0.5% |
| pf-stateful    | inet4 | 255450 | 263856 | -3.2% | 307538 | -16.9% | 304591 | -16.1% | 0.9% |
| pf-stateful    | inet6 | 253806 | 248035 | +2.3% | 296323 | -14.3% | 309438 | -18.0% | 1.0% |
| pf-stateless   | inet4 | 219083 | 224441 | -2.4% | 268878 | -18.5% | 278955 | -21.5% | 1.8% |
| pf-stateless   | inet6 | 215126 | 202694 | +6.1% | 260787 | -17.5% | 268687 | -19.9% | 1.0% |

Spread is (max-min) over median for this run.

## Observations

Covering more of the hot cycles made the layout worse. Against the image
kernel with the old list, every inet4 data point is slower (-2.4% to -17.9%,
ipfw the most), while inet6 goes from -12.5% to +6.1%.

A list sorted by function hotness says nothing about which functions end up
in the same L1 instruction cache sets (32 KB, 2-way on this CPU: code 16 KB
apart competes for 2 lines). Inserting and removing a few functions shifts the
rest of the 88 KB block and reshuffles those conflicts, including with code
whose addresses do not move (`ipfw.ko`, `pf.ko`, `ipl.ko` and the `igb`
driver functions). That the same change helps some inet6 paths and hurts every
inet4 one fits this; a transmit path that is simply slower would hurt both
families.

The call-graph ordering in
[`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md),
built from the same profiles, is faster than both lists on most data points.

The bench log is [`../run-n316981-reorder.log`](../run-n316981-reorder.log).
