"""build.py: the main fuse of the light towers, from nothing. See ../group.py for the words it takes."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..')); sys.path.insert(0, HERE)
import group
import shape as sh, fuse
NAME, MOST, FLOOR = 'FUSE', 2000, -.24
GLOW, GLASS = {'PZ_FuseWire': (255, 170, 60)}, {'PZ_FuseGlass': (214, 158, 74)}
HANDS = [((.1, 0, .2), .20)]
CLAY = dict(cap=(.60, .60, .58, 1, .35), blade=(.45, .19, .09, 1, .35), label=(.70, .62, .46, 0, .6), post=(.5, .35, .13, 1, .3))
CAMS = {'front': ((.55, 2.7, 1.15), (0, 0, .0), 74), 'top': ((-.5, 1.0, 2.6), (0, 0, 0), 74), 'end': ((1.7, 1.15, .65), (.28, 0, 0), 74), 'label': ((-.35, 1.7, .9), (-.17, 0, .02), 80)}


def shape(): fuse.metal(sh.Obj('PZ_Fuse')); fuse.glass(sh.Obj('PZ_FuseGlass')); fuse.wire(sh.Obj('PZ_FuseWire'))


if __name__ == '__main__':
    import looks; group.main(sys.modules['__main__'], looks.LOOKS)
