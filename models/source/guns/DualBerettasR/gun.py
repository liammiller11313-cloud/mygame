"""gun.py: the shape of the DualBerettasR, the right one of the owner's two steel pistols. A prop for a video game: the outside, and what a moved piece lets one see.
Both have the same parts and the same measures; they are written once, in families/pair.py. What tells them apart is in paint.py."""
import pair
from pair import *
NAME, CLASS, MORE = 'DualBerettasR', 'Pistol', {}
def shape(folder): return pair.shape(folder, NAME)
