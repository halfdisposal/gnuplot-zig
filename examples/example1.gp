reset
set terminal windows size 1024, 750 enhanced
set xlabel 'x labeling with font' font 'FiraCode Nerd Font Mono,14' offset 0,0 textcolor rgb '#0000ff'
set ylabel 'y' font 'Sans,12' offset 1,1 textcolor rgb 'black'
set xrange [0:6]
set yrange [1:9]
set grid
set cbrange [*:*]
set style data boxes
set boxwidth 0.5
set style fill solid 0.5 
$d0_0 << EOD
1 2
2 3
3 7
4 5
5 4
EOD
$d0_1 << EOD
1 4
2 7
3 3
4 2
5 8
EOD
$d2 << EOD
1 4
2 7
3 3
4 2
5 8
EOD
plot $d0_0 using 1:2 with lines lw 3 dt 3 lc rgb '#4000ff' title 'Line Plot', $d0_1 using 1:2 with linespoints lw 3 dt 2 lc rgb '#ff0040' pt 7 ps 1 pointinterval 1 title 'Line Plot', $d2 using 1:2 with boxes notitle
