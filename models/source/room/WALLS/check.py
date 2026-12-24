"""The check of the finished files by itself, without baking again."""
import os, sys; H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(H, 'tool')); import bake
for w in sys.argv[1:] or ['1', '2']: bake.begin(2); bake.check(os.path.join(H, 'final'), 'WALLS' + w)
