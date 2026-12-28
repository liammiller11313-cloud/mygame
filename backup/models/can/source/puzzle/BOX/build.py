"""build.py: the junction box at the foot of a light tower, from nothing. See ../group.py for the words it takes. Two of
its things are there twice, for the left and for the right (the door folds back away from the tower's own panel, the
conduit runs on the other side), and share their place in the picture; a box in the game has one of each."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..')); sys.path.insert(0, HERE)
import group
import shape as sh, box
NAME, MOST, FLOOR = 'BOX', 6000, -3.55
GLOW = {}
HANDS = [((2.7, .8, -.1), .3)]
CLAY = dict(sheet_=(.62, .235, .022, 0, .45))
CAMS = {'front': ((1.0, 7.4, 1.1), (.55, 0, -.25), 50), 'left': ((-5.2, 5.2, 1.6), (0, 0, .05), 58), 'near': ((-.5, 3.3, .75), (-.1, .4, .35), 50), 'back': ((4.6, -5.6, .8), (.6, 0, -.7), 46), 'pipe': ((-3.2, 2.0, -.1), (-1.1, 0, -.35), 60), 'door': ((1.4, 3.9, .3), (1.9, .8, .05), 55), 'lamp': ((-1.5, 2.6, 2.7), (.35, 0, 1.4), 60)}
# What a picture shows: the box of one side, on its stand.
HIDE = ('PZ_BoxDoorL', 'PZ_BoxPapersL', 'PZ_BoxPipeR')


def shape(): box.cabinet(sh.Obj('PZ_Box')); box.signs(sh.Obj('PZ_BoxSigns')); box.doors(sh.Obj('PZ_BoxDoorR'), sh.Obj('PZ_BoxDoorL')); box.papers(sh.Obj('PZ_BoxPapersR'), sh.Obj('PZ_BoxPapersL')); box.pipes(sh.Obj('PZ_BoxPipeL'), sh.Obj('PZ_BoxPipeR')); box.stand(sh.Obj('PZ_BoxStand'))


if __name__ == '__main__':
    import looks; group.main(sys.modules['__main__'], looks.LOOKS)
