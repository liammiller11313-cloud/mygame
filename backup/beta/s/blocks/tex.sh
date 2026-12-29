mk(){ cat > tx_$1.html <<H
<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="../../kit/sheet.css"><style>html,body{width:$2px;height:$3px;background:$5;background-image:none}$6</style>$4
H
node ../../kit/shot.js tx_$1.html tx_$1.png scale=1 w=$2 h=$3; }
for n in 25 50 100; do mk $n 600 300 "<div style='position:absolute;inset:14px;border:8px solid #eeaa4a;font:700 230px/262px Oswald;text-align:center;color:#eeaa4a;letter-spacing:8px'>$n</div>" "#17130f"; done
D="font:700 235px/1 Oswald;color:#ffb23e;text-shadow:0 0 26px rgba(255,150,30,.65);letter-spacing:6px"
mk board 1200 760 "<div style='position:absolute;inset:16px;border:6px solid #5c4a30'></div><div style='position:absolute;left:70px;top:112px;font:500 104px/1 Oswald;color:#efe6d4;letter-spacing:3px'>DAMAGE</div><div style='position:absolute;right:80px;top:66px;$D'>14</div><div style='position:absolute;left:60px;right:60px;top:378px;height:5px;background:#5c4a30'></div><div style='position:absolute;left:70px;top:450px;font:500 104px/1.16 Oswald;color:#efe6d4;letter-spacing:3px'>TIME<br>TO KILL</div><div style='position:absolute;right:80px;top:450px;$D'>1.4</div>" "#0d0a07"
