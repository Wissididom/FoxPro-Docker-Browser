@echo off
echo DOS printer test > LPT1
copy ff.txt LPT1
echo Second page > LPT1
echo done > result.txt
pause
