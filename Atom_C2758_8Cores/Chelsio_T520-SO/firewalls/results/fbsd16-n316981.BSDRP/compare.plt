# Compare BSDRP 2.3, stock 2.4, the 2.4 image with mp_ring (425460b) and the n316981 image
# Usage: gnuplot compare.plt   (writes compare-inet4.png and compare-inet6.png)
set terminal png truecolor size 1920,1080 font "Gill Sans,22"
set style line 80 lt rgb "#808080"
set style line 81 lt rgb "#808080" lw 0.5
set grid back linestyle 81
set border 3 back linestyle 80
set tics nomirror
set style fill solid 1.0 border -1
set style histogram errorbars gap 2 lw 2
set style data histogram
set boxwidth 0.9 relative
set yrange [0:*]
set ytics format '%.1s%c'
set ylabel "Packets per second (minimum size, 2000 flows)\n minimum,median,maximum values of 5 benches"
set key on inside top right
do for [af in "inet4 inet6"] {
  set output 'compare-'.af.'.png'
  set title noenhanced "BSDRP 2.3 vs 2.4 vs 2.4 + mp_ring vs n316981 image, ".af." forwarding and firewalls\nSupermicro SYS-5018A-FTN4 (8 cores Intel Atom C2758, 10-Gigabit Chelsio T520-SO)"
  set xlabel noenhanced "2.3: n313366, 2.4: n316428 stock image, 2.4 + mp_ring: 425460b image, n316981: image (mp_ring removed)"
  plot 'compare-'.af.'.data' using 2:3:4:xticlabels(1) title "2.3" lc rgb "#808080", '' using 5:6:7 title "2.4 stock" lc rgb "#A00000", '' using 8:9:10 title "2.4 + mp_ring" noenhanced lc rgb "#00A000", '' using 11:12:13 title "n316981 image" lc rgb "#5060D0"
}
