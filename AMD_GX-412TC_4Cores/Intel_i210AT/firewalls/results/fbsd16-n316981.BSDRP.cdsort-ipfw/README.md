# Impact of firewalls on forwarding performance, FreeBSD n316981 with pf and ipfw built in and a cdsort order including ipfw, pf and inet6

Third step after
[`fbsd16-n316981.BSDRP.cdsort-pf`](../fbsd16-n316981.BSDRP.cdsort-pf/README.md)
and
[`fbsd16-n316981.BSDRP.cdsort-pf-inet6`](../fbsd16-n316981.BSDRP.cdsort-pf-inet6/README.md):
ipfw is built into the kernel too, and its profiles taken on that kernel
replace the `ipfw.ko` ones in the call graph.

## ipfw built in

Unlike pf, a built-in ipfw is enabled at boot (`net.inet.ip.fw.enable`
defaults to 1, read as a tunable in `ipfw_attach_hooks()`), and its default
rule denies everything. Two settings keep it inert until it is configured:

  - `options IPFIREWALL_DEFAULT_TO_ACCEPT` in the kernel config, so that a
    boot without rules does not cut traffic;
  - `net.inet.ip.fw.enable="0"` and `net.inet6.ip6.fw.enable="0"` in the
    image's `/boot/loader.conf` (the config sets replace only
    `/boot/loader.conf.local`), so that no ipfw hook is attached.

`rc.d/ipfw` (`firewall_enable="YES"`) finds the built-in module, does not
load `ipfw.ko`, and sets both sysctls to 1, which attaches the hooks. Every
iteration recorded the state before traffic (`RAW/*.before`):
`fw.enable: 1` and the `ipfw:default` / `ipfw:default6` hooks in the 20
ipfw iterations, `fw.enable: 0` and no ipfw hook in the 50 others.

## Kernel

  - Step 1, profiling kernel: the pf and inet6 call graph of
    `fbsd16-n316981.BSDRP.cdsort-pf-inet6` plus ipfw built in
    (`kern.build_id` 0f78dd44a5a90ec3cb12fadaf88293d230b1908c).
    ipfw-stateful, ipfw-stateless and ipfw-stateless inet6 profiles taken on
    it at 300 Kpps, the rate of the image profiles, with
    [`PMC/profile.sh`](PMC/profile.sh); the receiver got the offered rate
    (299987, 299999 and 299998 pps median). `ipfw_chk` takes 26.0%, 16.5% and
    19.3% of the non-idle cycles (25.3%, 17.9% and 15.5% with `ipfw.ko` on the
    image). Folded stacks and flamegraphs are in [`PMC/`](PMC/).
  - Step 2, this kernel: call graph [`kernel/callgraph.txt`](kernel/callgraph.txt),
    233 arcs, built by
    [`mkcallgraph.py`](../fbsd16-n316981.BSDRP.cdsort/kernel/mkcallgraph.py)
    from the same 9 profiles as the pf and inet6 graph, with the 3 ipfw
    profiles of the image replaced by those of step 1:

        mkcallgraph.py kern-text.txt <image: forwarding, ipf-stateful, ipf-stateless, forwarding.inet6> \
            <step 1: ipfw-stateful, ipfw-stateless, ipfw-stateless.inet6> \
            <pf built in: pf-stateful, pf-stateless> > callgraph.txt

    `kern-text.txt` is the `.text` symbol list of the step 1 kernel. The same
    command with the image ipfw profiles reproduces the pf and inet6 graph
    byte for byte.
  - Link: lld 21 `--call-graph-ordering-file` with
    `--call-graph-profile-sort=cdsort`, plus `device pf`, `options
    IPFIREWALL` and `options IPFIREWALL_DEFAULT_TO_ACCEPT`
    ([`kernel/amd64.config-change`](kernel/amd64.config-change)). The first
    300 functions of the resulting `.text` are in
    [`kernel/resulting-order.txt`](kernel/resulting-order.txt).
  - `kern.build_id` 8873f2818ba56f539ef91cf534ddd8e811f5cfe8, recorded
    before traffic by all 70 iterations.

Offset from the start of `.text`:

| function            | pf and inet6 graph | this kernel |
|---------------------|--------------------|-------------|
| ipfw_check_packet   | (ipfw.ko)          | +0x3c0      |
| iflib_transmit      | +0x770             | +0xab0      |
| igb_isc_txd_encap   | +0x2010            | +0x27b0     |
| iflib_rxeof         | +0x3960            | +0x3cb0     |
| ether_input         | +0x4c00            | +0x51b0     |
| ip_tryforward       | +0x63f0            | +0x6960     |
| pf_test             | +0xa8b0            | +0xadb0     |
| ip6_tryforward      | +0x12f00           | +0x134c0    |
| ipfw_chk (18 KB)    | (ipfw.ko)          | +0x13bf0    |

Everything else (hardware, generator, configs, load, 5 iterations) is as in
[`fbsd16-n316981.BSDRP`](../fbsd16-n316981.BSDRP/README.md). The kernel was
installed on the n316981 image partition.

## Results

![Impact of enabling firewalls on forwarding performance on FreeBSD n316981, pf and ipfw built in, cdsort order with ipfw, pf and inet6 profiles](graph.png)

Against 2.3, the 2.4 image with mp_ring and the other n316981 kernels (data
in `compare-inet4.data` / `compare-inet6.data`, plot with
`gnuplot compare.plt`):

![inet4: n316981 kernels with pf and ipfw built in vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet4.png)

![inet6: n316981 kernels with pf and ipfw built in vs BSDRP 2.3 and 2.4 + mp_ring](compare-inet6.png)

Median values (pps), against the pf and inet6 kernel
([`fbsd16-n316981.BSDRP.cdsort-pf-inet6`](../fbsd16-n316981.BSDRP.cdsort-pf-inet6/README.md)),
the APU2-only cdsort kernel
([`fbsd16-n316981.BSDRP.cdsort`](../fbsd16-n316981.BSDRP.cdsort/README.md)),
the n316981 image, the 2.4 image with mp_ring
([`fbsd16-n316428.BSDRP.2.4-425460b`](../fbsd16-n316428.BSDRP.2.4-425460b/README.md))
and 2.3 ([`fbsd16-n313366.BSDRP.2.3`](../fbsd16-n313366.BSDRP.2.3/README.md)):

| configuration  | AF    | this kernel | cdsort + pf + inet6 | delta  | cdsort APU2-only | delta  | n316981 image | delta  | 2.4 + mp_ring | delta  | 2.3    | delta  | spread |
|----------------|-------|-------------|---------------------|--------|------------------|--------|---------------|--------|---------------|--------|--------|--------|--------|
| forwarding     | inet4 | 1053546     | 1120229  | -6.0% | 974700   | +8.1% | 947274   | +11.2% | 1074588  | -2.0% | 965776   | +9.1% | 2.0% |
| forwarding     | inet6 | 977863      | 1019102  | -4.0% | 944144   | +3.6% | 866665   | +12.8% | 995980   | -1.8% | 915611   | +6.8% | 1.7% |
| ipf-stateful   | inet4 | 239916      | 239487   | +0.2% | 248522   | -3.5% | 232021   | +3.4% | 264383   | -9.3% | 268170   | -10.5% | 4.3% |
| ipf-stateful   | inet6 | 247244      | 261664   | -5.5% | 244714   | +1.0% | 233042   | +6.1% | 276960   | -10.7% | 275307   | -10.2% | 1.9% |
| ipf-stateless  | inet4 | 413860      | 397716   | +4.1% | 439185   | -5.8% | 406813   | +1.7% | 477697   | -13.4% | 435643   | -5.0% | 2.7% |
| ipf-stateless  | inet6 | 357521      | 343340   | +4.1% | 345492   | +3.5% | 339869   | +5.2% | 382603   | -6.6% | 364259   | -1.8% | 4.4% |
| ipfw-stateful  | inet4 | 560290      | 532447   | +5.2% | 488364   | +14.7% | 428014   | +30.9% | 589170   | -4.9% | 566841   | -1.2% | 1.1% |
| ipfw-stateful  | inet6 | 462025      | 421344   | +9.7% | 429522   | +7.6% | 381830   | +21.0% | 448559   | +3.0% | 471844   | -2.1% | 12.3% |
| ipfw-stateless | inet4 | 705864      | 697215   | +1.2% | 658973   | +7.1% | 564060   | +25.1% | 753135   | -6.3% | 740992   | -4.7% | 1.3% |
| ipfw-stateless | inet6 | 671487      | 615431   | +9.1% | 625184   | +7.4% | 566820   | +18.5% | 667606   | +0.6% | 676658   | -0.8% | 1.5% |
| pf-stateful    | inet4 | 273549      | 290857   | -6.0% | 275925   | -0.9% | 263856   | +3.7% | 307538   | -11.1% | 304591   | -10.2% | 2.1% |
| pf-stateful    | inet6 | 264602      | 278347   | -4.9% | 253774   | +4.3% | 248036   | +6.7% | 296324   | -10.7% | 309438   | -14.5% | 4.8% |
| pf-stateless   | inet4 | 229012      | 245536   | -6.7% | 263803   | -13.2% | 224441   | +2.0% | 268878   | -14.8% | 278955   | -17.9% | 2.2% |
| pf-stateless   | inet6 | 213761      | 250345   | -14.6% | 218661   | -2.2% | 202694   | +5.5% | 260788   | -18.0% | 268687   | -20.4% | 1.4% |

Spread is (max-min) over median for this run. The ipfw-stateful inet6 spread
comes from two iterations (516937 and 507728 pps); the other three are
between 460292 and 462025 pps.

## Observations

ipfw gains, pf and forwarding pay for it. Against the pf and inet6 kernel:

  - ipfw is faster on all 4 data points, +1.2% to +9.7%. Against the n316981
    image ipfw gains 18.5% to 30.9%, and two ipfw inet6 points reach the 2.4
    image with mp_ring (ipfw-stateful +3.0%, ipfw-stateless +0.6%), the first
    n316981 firewall results to do so.
  - pf is slower on all 4 points, -4.9% to -14.6%, and forwarding by 6.0%
    (inet4) and 4.0% (inet6), although ipfw is disabled and has no hook in
    these configurations: only the layout changed for them.
  - ipf moves both ways (-5.5% to +4.1%).

Over the 14 points the mean delta is -1.0%: adding ipfw to the hot block
mostly moves performance from one configuration to another. With the 18 KB
`ipfw_chk` in front of it, the hot code no longer fits the 32 KB, 2-way L1
instruction cache of the APU2 alongside pf and both address families. This
is the likely cause; it was not measured with cache counters.

The kernel is faster than the n316981 image on all 14 points (+1.7% to
+30.9%), as the pf and inet6 kernel is on 13. Which of the two suits BSDRP
better depends on which firewall is used more; these data do not decide it.

Limits:

  - Built-in ipfw and its place in the call graph change together, as for pf.
  - Each layout was benched once; single points move by about 5% between
    layouts on this CPU.

The bench log is [`../run-n316981-cdsort-ipfw.log`](../run-n316981-cdsort-ipfw.log).
