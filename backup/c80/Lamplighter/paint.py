import surface as su
L = su.look
F=lambda c,m=0,r=.5:(lambda f:(setattr(f,'kind','sheet'),setattr(f,'colour',c),f)[2])(lambda g,k:su.Mat(len(k),c,m,r))
br,db,ir,gr=L('brass'),L('copper'),L('blued'),F((.022,.060,.045))
LOOKS=dict(stock=L('walnut'),forearm=L('walnut'),butt=br,screw=L('bright'),block=br,plate=br,gaugecase=br,rim=br,dial=F((.7,.6,.4)),needle=F((.4,.03,.01)),needlepin=ir,knurled=br,lid=br,collar=br,nut=br,neck=br,guard=br,trigger=L('bright'),stem=br,hub=br,wheel=ir,spoke=ir,thread=br,steelnut=L('bright'),bottle=db,hoop=br,cord=L('tape',colour=(.5,.42,.28)),link=br,tag=br,pole=br,jet=br,iron=ir,strap=ir,bolt=L('bright'),hook=L('bright'),frame=gr,ceiling=gr,roof=gr,vent=F((.02,.02,.02)),brass=br,ring=br,floorlow=gr,floor=gr,burner=br,tip=F((.7,.65,.5)),pipe=db,mouthin=ir,mouth=br,four=F((.75,.68,.5)),glass=F((.6,.5,.35)),glassedge=F((.3,.4,.3)),flame=F((1,.30,.04)),heart=F((1,.75,.35)))
HANDS=[]
