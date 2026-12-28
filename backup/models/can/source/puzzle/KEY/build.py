"""build.py: the key of the light towers, from nothing. See ../group.py for the words it takes."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..')); sys.path.insert(0, HERE)
import group
import shape as sh, key
NAME, MOST, FLOOR = 'KEY', 2500, -.09
GLOW = {'PZ_KeyTag': (255, 122, 36)}
HANDS = [((-.42, 0, 0), .24)]
CLAY = dict(letter=(.02, .012, .01, 0, .5), stripe=(.7, .66, .52, 0, .5), edge=(.30, .05, .015, 0, .5))
CAMS = {'top': ((-.22, .55, 3.3), (-.22, -.01, 0), 80), 'front': ((.25, 2.35, 1.55), (-.24, -.02, -.02), 74), 'bow': ((-.45, 1.05, 1.25), (-.50, -.02, 0), 62), 'under': ((-.3, 1.5, -2.0), (-.25, 0, 0), 70), 'bit': ((1.05, 1.15, .70), (.36, .10, 0), 70)}


def shape():
    key.key(sh.Obj('PZ_Key')); key.ring(sh.Obj('PZ_KeyRing')); key.plate(sh.Obj('PZ_KeyTag')); key.print_(sh.Obj('PZ_KeyPrint'))


if __name__ == '__main__':
    import looks; group.main(sys.modules['__main__'], looks.LOOKS)
