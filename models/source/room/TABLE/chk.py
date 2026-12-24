import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import bake; bake.begin(); [bake.check(os.path.join(H, 'final'), 'TABLE' + w) for w in sys.argv[1:] or '12']
