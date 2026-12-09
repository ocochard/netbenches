# Impact of firewalls on forwarding performance, FreeBSD n316981 with a call-graph (cdsort) function order

Same profiles as
[`fbsd16-n316981.BSDRP.hotness-reorder`](../fbsd16-n316981.BSDRP.hotness-reorder/README.md),
but instead of a list of functions sorted by hotness, the linker receives the
call graph and computes the layout itself, placing callers and callees so the
per-packet path is contiguous in execution order.

## Kernel

  - Call graph: [`kernel/callgraph.txt`](kernel/callgraph.txt), 186
    `caller callee weight` arcs, built by
    [`kernel/mkcallgraph.py`](kernel/mkcallgraph.py) from the 7 APU2
    n316981 profiles in [`../fbsd16-n316981.BSDRP/PMC/`](../fbsd16-n316981.BSDRP/PMC/).
    Weighting follows hfsort: each non-idle sample adds to the arc from the
    leaf's nearest kernel caller to the leaf (walking through module frames
    such as `ipfw.ko`), normalised per profile. Inclusive stack weights were
    rejected: they overweight once-per-batch frames like
    `gtaskqueue_run_locked`.
  - Link: lld 21 `--call-graph-ordering-file` with
    `--call-graph-profile-sort=cdsort` (cache-directed sort, from BOLT's
    ext-TSP), replacing `--symbol-ordering-file`
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)). The first
    300 functions of the resulting `.text` are in
    [`kernel/resulting-order.txt`](kernel/resulting-order.txt).
  - Build as for the hotness set; `kern.build_id`
    297cb0966b40e4af0667fc5ef375fdf2f61d4fca, recorded before traffic by all
    70 iterations (`RAW/*.before`).

The receive, IP and transmit chain, including the `igb` driver, lands within
the first 36 KB of `.text`:

| layout                 | ip_tryforward | iflib_transmit | iflib_rxeof | igb_isc_txd_encap |
|------------------------|---------------|----------------|-------------|-------------------|
| image (old list)       | +0x0          | +0x8a9ae0      | +0x11bd0    | +0x2e2c60         |
| cdsort                 | +0x1ae0       | +0x2d40        | +0x5f30     | +0x4a40           |

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md).

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, cdsort call-graph order](graph.png)

All n316981 layouts against 2.3 and the 2.4 image with mp_ring (data in
`compare-inet4.data` / `compare-inet6.data`, plot with `gnuplot compare.plt`):

![inet4: n316981 kernel layouts vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 kernel layouts vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps):

| configuration  | AF    | this kernel | n316981 image (old list) | delta | hotness list | delta | 2.4 + mp_ring | delta | 2.3 | delta | spread |
|----------------|-------|-------------|--------------------------|-------|--------------|-------|---------------|-------|-----|-------|--------|
| forwarding     | inet4 | 974700 | 947274 | +2.9% | 869299 | +12.1% | 1074588 | -9.3% | 965776 | +0.9% | 3.2% |
| forwarding     | inet6 | 944144 | 866665 | +8.9% | 839714 | +12.4% | 995980 | -5.2% | 915611 | +3.1% | 2.4% |
| ipf-stateful   | inet4 | 248522 | 232021 | +7.1% | 213377 | +16.5% | 264383 | -6.0% | 268170 | -7.3% | 3.9% |
| ipf-stateful   | inet6 | 244714 | 233042 | +5.0% | 239447 | +2.2% | 276960 | -11.6% | 275307 | -11.1% | 0.5% |
| ipf-stateless  | inet4 | 439185 | 406813 | +8.0% | 367558 | +19.5% | 477697 | -8.1% | 435643 | +0.8% | 1.2% |
| ipf-stateless  | inet6 | 345492 | 339869 | +1.7% | 359793 | -4.0% | 382603 | -9.7% | 364259 | -5.2% | 2.3% |
| ipfw-stateful  | inet4 | 488364 | 428014 | +14.1% | 351603 | +38.9% | 589170 | -17.1% | 566841 | -13.8% | 1.6% |
| ipfw-stateful  | inet6 | 429522 | 381830 | +12.5% | 358091 | +19.9% | 448559 | -4.2% | 471844 | -9.0% | 11.4% |
| ipfw-stateless | inet4 | 658973 | 564060 | +16.8% | 482701 | +36.5% | 753135 | -12.5% | 740992 | -11.1% | 2.7% |
| ipfw-stateless | inet6 | 625183 | 566820 | +10.3% | 495753 | +26.1% | 667606 | -6.4% | 676658 | -7.6% | 3.9% |
| pf-stateful    | inet4 | 275925 | 263856 | +4.6% | 255450 | +8.0% | 307538 | -10.3% | 304591 | -9.4% | 0.8% |
| pf-stateful    | inet6 | 253774 | 248035 | +2.3% | 253806 | -0.0% | 296323 | -14.4% | 309438 | -18.0% | 1.6% |
| pf-stateless   | inet4 | 263803 | 224441 | +17.5% | 219083 | +20.4% | 268878 | -1.9% | 278955 | -5.4% | 0.7% |
| pf-stateless   | inet6 | 218661 | 202694 | +7.9% | 215126 | +1.6% | 260787 | -16.2% | 268687 | -18.6% | 1.2% |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread
comes from the first iteration (472904 pps); the other four are within 1.5%.

## Observations

Call-graph ordering beats hotness ordering on this platform. Against the
image kernel with the old list, every data point is faster (+1.7% to +17.5%),
ipfw the most (+10.3% to +16.8%). Against the regenerated hotness list from
the same profiles it is faster on 12 of 14 points (up to +38.9%),
level on pf-stateful inet6 and 4.0% slower on ipf-stateless inet6.

The gap to the 2.4 image with mp_ring narrows from -11.2% to -27.4% (old
list) to -1.9% to -17.1%, but does not close. This comparison is not like for
like: 425460b uses the hotness list, and an mp_ring kernel with a cdsort
layout might gain as well, so the remaining gap is an upper bound on the
layout-independent cost of the new transmit path, not a measure of it.

Forwarding is back to the 2.3 level (+0.9% inet4, +3.1% inet6) and
ipf-stateless inet4 too (+0.8%); the firewall configurations stay 5% to 19%
below 2.3.

Limits:

  - The call graph comes from APU2 inet4 profiles only. A graph merged with
    82599 and T520 profiles was tested in
    [`fbsd16-n316981.BSDRP.cdsort-generic`](../fbsd16-n316981.BSDRP.cdsort-generic/README.md):
    it helps the 10G machines a little but costs the APU2 up to 21.6%
    against this kernel. This kernel benched on the 10G machines stays
    within -6.6% to +6.1% of the image there
    ([82599](../../../../../Atom_C2758_8Cores/Intel_82599/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md),
    [T520](../../../../../Atom_C2758_8Cores/Chelsio_T520-SO/firewalls/results/fbsd16-n316981.BSDRP.cdsort/README.md)),
    below the merged graph on 10 and 9 of 14 points, by up to 10.8%.
  - The firewall modules (`ipfw.ko`, `pf.ko`, `ipl.ko`) are outside the
    kernel link, so their arcs cannot be used; `ipfw_chk` is the top function
    of the ipfw profiles.
  - Whole functions move; their cold paths stay inside the hot block.

The pf part of the module limit is addressed in
[`fbsd16-n316981.BSDRP.cdsort-pf`](../fbsd16-n316981.BSDRP.cdsort-pf/README.md)
(pf built in) and
[`fbsd16-n316981.BSDRP.cdsort-pf-inet6`](../fbsd16-n316981.BSDRP.cdsort-pf-inet6/README.md)
(pf built in, inet6 profiles added).

The bench log is [`../run-n316981-cdsort.log`](../run-n316981-cdsort.log).
