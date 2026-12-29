cd /tmp/claude-0/s/685061719814/scratchpad/beta/s/volt
echo "const CUT=$(cat $1.json),OFF=$(cat $2.json)" > data.js
node ../../kit/shot.js page.html volt.png && python3 -c "
from PIL import Image
i=Image.open('volt.png');i.resize((1600,1000),1).save('v1600.png');i.resize((420,262),1).save('v420.png')"
