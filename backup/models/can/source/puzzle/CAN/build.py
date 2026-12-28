"""build.py: the gas can of the light towers, from nothing. See ../group.py for the words it takes."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..')); sys.path.insert(0, HERE)
import group
import shape as sh, can
NAME, MOST, FLOOR = 'CAN', 6000, -.80
GLOW = {'PZ_CanBand': (255, 150, 44)}
HANDS = [((-.15, 0, .87), .30)]
CLAY = dict(panel=(.40, .030, .018, 0, .45), panelback=(.40, .030, .018, 0, .45), side=(.38, .028, .017, 0, .45))
CAMS = {'front': ((1.75, 5.5, 1.35), (.03, 0, .05), 62), 'back': ((-2.8, -5.0, 1.15), (0, 0, .05), 62), 'right': ((-4.6, 3.3, .6), (0, 0, .05), 62), 'spout': ((1.55, 1.9, 1.75), (.20, .05, .68), 58), 'face': ((.05, 6.4, .1), (0, 0, .08), 70), 'foot': ((-1.7, 2.3, -.35), (-.25, .2, -.52), 70)}


def shape():
    can.body(sh.Obj('PZ_Can')); can.lid(sh.Obj('PZ_CanCap')); can.band(sh.Obj('PZ_CanBand'))


if __name__ == '__main__':
    import looks; group.main(sys.modules['__main__'], looks.LOOKS)
