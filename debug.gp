reset
set datafile separator ','
set terminal windows size 1024, 750 enhanced
plot 'test.csv' every ::1 using 1:2 with lines lw 1 dt 1 notitle
