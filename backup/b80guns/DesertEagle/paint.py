import surface as su
L = su.look
LOOKS = dict(slide=L('stainless'), frame=L('stainless'), barrel=L('blued'), wood=L('walnut'))
S_=(.42,.41,.39,1,.34); D=(.035,.037,.042,1,.35); K=(.02,.02,.022,1,.4)
FLAT = {**{k:S_ for k in 'slide frame serr guard magfoot stop framein'.split()}, **{k:D for k in 'barrel barrelin rail muzzle crown breechring plug'.split()}, **{k:K for k in 'sight control button ring hammer trigger screw pin gripscrew washer spring slidein slotin well chamber bore cylin cut maginside mag'.split()}, 'bolt':(.6,.6,.58,1,.25),'piston':(.5,.5,.48,1,.3),'port':(.35,.35,.33,1,.35),'extractor':(.25,.25,.24,1,.3),'silver':(.6,.6,.58,1,.3),'stone':(.03,.33,.33,0,.25),'wood':(.16,.07,.03,0,.45),'woodfoot':(.12,.05,.025,0,.5),'dot':(.8,.8,.75,0,.5),'bead':(.7,.45,.15,1,.3),'case':(.6,.4,.15,1,.3),'bullet':(.55,.25,.13,1,.3)}
HANDS, ALONE = [((0,0,-.05),.17)], ('Slide',)
