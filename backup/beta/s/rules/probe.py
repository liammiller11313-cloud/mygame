import sys; sys.path.insert(0,'/tmp/claude-0/s/685061719814/scratchpad/beta/s/rules/')
from base import *
s=reset(); world((.5,.5,.55),1)
hc=bring('Cutscenes-2.glb',['HC_HullRing','HC_DoorSlidRing','HC_Cowling','HC_Glass','HC_Boom','HC_Skids','HC_MainRotor','HC_TailRotor','HC_Searchlight','HC_MainBlades','HC_TailBlades','HC_Cabin','HC_Seats','HC_Cockpit','HC_Panel','HC_KitGreen'])
for o in hc: print(o.name,[round(v,2) for v in bounds([o])[0]],[round(v,2) for v in bounds([o])[1]],[m.name for m in o.data.materials])
a=group(hc,(0,0,0),4); 
gt=bring('Gold-1.glb',['PT_UMP45_Gilt','PT_AKM_Gilt'])
for i,o in enumerate(gt): print(o.name,bounds([o])); group([o],(0,3+i*1.2,0),2.4)
t=bring('LivingRoom-1.glb',['LR_Torch','LR_Boots'])
for i,o in enumerate(t): print(o.name,bounds([o])); group([o],(2.5,3+i*1.4,0),1.2)
c=cam((7,-9,9),(0,1,0),35); shoot(W+'r/probe1.png',900,700,16)
c.location=(-7,-6,8); look(c,(0,1,0)); shoot(W+'r/probe2.png',900,700,16)
