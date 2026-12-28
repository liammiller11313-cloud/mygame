"""build.py: the case the main fuse lies in, from nothing. See ../group.py for the words it takes."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..')); sys.path.insert(0, HERE)
import group
import shape as sh, transit
NAME, MOST, FLOOR = 'CASE', 3500, 0
GLOW = {}
HANDS = [((1.0, 0, .25), .25), ((-1.0, 0, .25), .25)]
CLAY = dict(foam=(.045, .046, .048, 0, .9), pocket=(.03, .03, .032, 0, .9), floor=(.02, .02, .022, 0, .9), card=(.7, .64, .5, 0, .6))
CAMS = {'front': ((2.4, 5.6, 4.0), (0, -.1, .70), 58), 'top': ((-.7, 2.9, 4.4), (0, -.1, .55), 58), 'back': ((-3.0, -6.0, 2.9), (0, -.4, .85), 58), 'latch': ((1.9, 2.8, 1.35), (.62, .75, .35), 58), 'side': ((4.8, 1.2, 1.7), (.4, -.3, .7), 58)}


def shape(): transit.base(sh.Obj('PZ_Case')); transit.lid(sh.Obj('PZ_CaseLid'))


if __name__ == '__main__':
    import looks; group.main(sys.modules['__main__'], looks.LOOKS)
