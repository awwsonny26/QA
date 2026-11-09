set terminal pngcairo size 1080,540 font "DejaVu Sans,13"
set output 'evidence/tcp-trend.png'
set xlabel "Interval end (s)"
set ylabel "TCP sender bitrate (Mbit/s)"
set xrange [0:30.2]
set yrange [0:90]
set grid
set key bottom right
plot 'evidence/tcp-intervals.tsv' using 1:2 with linespoints lw 2 pt 7 ps 0.45 title "Measured", 72 with lines dt 2 title "Target"
