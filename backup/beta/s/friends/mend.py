F='/tmp/claude-0/s/685061719814/scratchpad/beta/s/friends/'
def sub(n,rs):
    s=open(F+n).read()
    for a,b in rs:
        assert s.count(a)==1,(n,a,s.count(a)); s=s.replace(a,b)
    open(F+n,'w').write(s)
sub('places.luau',[('Widgets.grime(box)','Widgets.grime(box)\nif tablet then\n\tlocal big = Instance.new("UIScale")\n\tbig.Scale = 1.6\n\tbig.Parent = box\n\tbox.Position = UDim2.fromOffset(50, 150)\nend')])
sub('sketch9.html',[("K.arrow([722,738],p(924,514),{bend:-46});","""{const o={stroke:'#eeaa4a',strokeWidth:3.4,roughness:1.1,bowing:1};K.path('M722 736 C790 660 800 566 962 553',o);K.line([962,553],[943,545],o);K.line([962,553],[945,565],o)}"""),
("K.arrow([590,872],p(840,612),{bend:60});","K.arrow([640,868],p(838,612),{bend:46});"),
('left:150px;top:830px','left:290px;top:830px')])
sub('sketch11.html',[('left:-1015.3px;top:-209.4px','left:-1015.3px;top:-162.5px'),('<div class="tag" style="left:1040px;top:176px">AFTER','<div class="tag" style="left:1040px;top:126px">AFTER'),
("K.arrow([984,400],[1034,400],{bend:0","K.arrow([986,414],[1034,414],{bend:0"),
("K.arrow(p(1350,500),p(1236,500),{bend:-46,strokeWidth:4.5,head:15,roughness:.8,stroke:'#ffb042'});","for(const[a,b,k]of[[p(1352,500),p(1232,503),-52],[p(1232,503),p(1352,500),52]])K.arrow(a,b,{bend:k,strokeWidth:4.5,head:15,roughness:.4,seed:3,stroke:'#ffb042'});"),
('left:56px;top:690px;width:366px;height:254px','left:56px;top:640px;width:440px;height:306px'),('r5/','t5/'),
('left:400px;top:622px">no dragging, so nothing gets lost','left:528px;top:636px">no dragging,<br>so nothing gets lost'),
('left:452px;top:730px;width:390px">a tablet: all of them, higher or lower','left:528px;top:752px">on a tablet:<br>higher or lower'),
('left:452px;top:856px;width:390px">one choice for phone, one for tablet','left:528px;top:868px">one choice for phone,<br>one for tablet'),
('top:640px;width:672px;height:304px;background','top:664px;width:672px;height:282px;background'),
('height:304px;width:276px;object-fit:cover;object-position:50% 52%','height:282px;width:290px;object-fit:cover;object-position:50% 60%;filter:brightness(1.25);-webkit-mask:linear-gradient(90deg,#000 78%,transparent)'),
('.card .f{position:absolute;left:226px;top:0;width:52px;height:304px;background:linear-gradient(90deg,transparent,#17150f)}\n',''),('<div class="f"></div>',''),
('top:44px;font','top:34px;font'),('top:92px;font','top:82px;font'),('top:156px','top:144px'),('top:226px;font:700 38px','top:212px;font:700 36px'),
('<div class="card">','<div class="tag" style="left:872px;top:622px">BRING A FRIEND</div><div class="card">'),
("K.arrow([986","""// the tablet's pad: where it stands, and where HIGHER takes it
const t=440/1180,m=(x,y)=>[56+x*t,640+y*t];for(const[x,y,r]of[[976,441,31],[903,527,31],[1043,527,31],[1111,527,31],[896,616,29],[961,607,31],[1036,607,39],[1121,604,42]])dash(m(x,y-215),r*t,2,.95);
K.arrow([m(976,0)[0]-46,m(0,600)[1]],[m(976,0)[0]-46,m(0,330)[1]],{strokeWidth:4,head:14,roughness:.6});
K.arrow([986""")])
