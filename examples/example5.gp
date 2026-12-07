reset
set terminal windows size 1024, 750 enhanced
set xlabel 'x' font 'Sans,14' offset 0,0 textcolor rgb 'black'
unset xtics
unset ytics
unset xlabel
unset ylabel
unset border
unset xzeroaxis
unset yzeroaxis
set palette rgbformulae 33,13,10
set cbrange [-1:5.5]
set colorbox
unset key
set size ratio -1
$d0_0 << EOD
0 1 2 
3 4 5 
6 7 8 
9 10 11 
EOD
plot $d0_0 matrix with image notitle
