"""paint.py: what every part of the Crossbow is made of."""
import math, numpy as np, surface as su, marks as mk, gun
L = su.look
LOOKS = dict(stock=L('walnut'), thumbhole=L('walnut'), padseat=L('dark'), spacer=L('white'), pad=L('rubber'), tape=L('tape'), gripcap=L('rubber'), stud=L('blued'), screw=L('bright'), rail=L('anodized'), spine=L('anodized'), lock=L('blued'), lockin=L('dark'), claw=L('bright'), leaf=L('bright'), safety=L('bright'), dovetail=L('blued'), guard=L('blued'),
    riser=L('phosphate'), pocket=L('phosphate'), ribbon=L('sheet', colour=(.8, .16, .03)), pocketin=L('dark'), bolthead=L('bright'), stirrup=L('blued'), sleeve=L('rubber'), hood=L('anodized'), hoodin=L('dark'), leg=L('anodized'), pinrod=L('dark'), fibergreen=L('sheet', colour=(.05, .6, .08)), fiberyellow=L('sheet', colour=(.8, .6, .03)), fiberred=L('sheet', colour=(.8, .05, .03)),
    limb=L('laminated'), limbend=L('laminated'), fork=L('laminated'), axle=L('bright'), wheel=L('stainless'), wheel2=L('anodized'), wheelhole=L('stainless'), cord=L('cord'), serving=L('cord', colour=(.10, .012, .01)), cable=L('bright'), slide=L('polymer'),
    nock=L('sheet', colour=(.8, .2, .02)), shaftwrap=L('sheet', colour=(.5, .5, .45)), shaft=L('polymer'), vane=L('sheet', colour=(.8, .2, .02)), vanedark=L('polymer'), insert=L('bright'), ferrule=L('blued'), point=L('stainless'), blade=L('stainless'), hood2=L('polymer'), gripper=L('rubber'), qbar=L('polymer'), qarm=L('polymer'), knob=L('polymer'),
    ring=L('anodized'), ringin=L('dark'), foot=L('anodized'), post=L('anodized'), drum=L('blued'), trigger=L('bright'))
HANDS = [((0, 0, -.05), .20), ((0, 1.62, .25), .28)]
