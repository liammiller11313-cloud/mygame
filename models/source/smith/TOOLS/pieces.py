"""Every piece by its name: its objects, how sharp, what else pieces.json has to say."""
import small
def _s(f, weight=1., alone=False, **more): return lambda: _pack(f(), weight, alone, more)
def _pack(o, weight, alone, more):
    high = None
    if isinstance(o, tuple): o, high = o
    return dict(objects=o, high=high, weight=weight, alone=alone, more=more)
OWN = dict(alone=True, frame='own')
ALL = {
    'GS_Can': _s(small.can, 1.65, nozzle=[0, .902, .058], **OWN), 'GS_CanBand': _s(small.can_band, 1.1, on='GS_Can', **OWN), 'GS_LabelStrip': _s(small.strip, .7, open='below', **OWN), 'GS_HexKey': _s(small.hexkey, 1.1, arm=[1, 0, 0], **OWN),
    'GS_Mug': _s(small.mug, 1.2), 'GS_Oil': _s(small.oil, 1.), 'GS_Rag': _s(small.rag, .8), 'GS_Jar': _s(small.jar, 1.2), 'GS_Brushes': _s(small.brushes, 1.),
}
try:
    import big; ALL.update({'GS_Lamp': _s(big.lamp, .6, mouth=[-.4, 5.4, .3], bulb=[-.4, 5.58, .3], ball=[-.274, 4.76, .392]), 'GS_Vise': _s(big.vise, 1.), 'GS_ToolRoll': _s(big.roll, 1.), 'GS_Radio': _s(big.radio, 1.15), 'GS_LabelMaker': _s(big.labelmaker, 1.25, wheel=[2.8468, .952, -2.6588])})
except ImportError as e: print(e)
try:
    import wally; ALL.update({'GS_Wally': _s(wally.body, 1.3, neck=[round(float(x), 4) for x in wally.go(wally.AT @ wally.LEAN, wally.NECK)]), 'GS_WallyHead': _s(wally.head, 1.6, face=[0, 0, 1], **OWN)})
except ImportError as e: print(e)
# the place each was modeled at, in the bench's frame: to have it elsewhere, put it at bench * CFrame.new(there) * turn * CFrame.new(-at)
AT = {'GS_Mug': (-5.3, 0, -.9), 'GS_Oil': (-5.6, 0, .6), 'GS_Rag': (-4.9, 0, 1.5), 'GS_Jar': (4.5, 0, 1.6), 'GS_Brushes': (5.9, 0, 1.3), 'GS_Vise': (5.7, 0, -1.4), 'GS_ToolRoll': (5.0, 0, .1), 'GS_Radio': (5.3, .63, -2.75), 'GS_LabelMaker': (3.0, .63, -2.72), 'GS_Wally': (4.15, .63, -2.78), 'GS_Lamp': (-.4, 5.4, .3)}
def make(name):
    d = ALL[name]()
    if name in AT: d['more'] = dict(frame='bench', at=list(AT[name]), **d['more'])
    return d
