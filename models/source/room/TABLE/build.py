"""The whole TABLE set from nothing: python build.py [1] [2]   (paint.py first, with a Python that has PIL: build.sh does both)."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import bake; from stuff import *
SETS = {'1': ['PizzaBox', 'PopcornBowl', 'Popcorn', 'Kernel', 'Remote', 'Cans', 'Magazine', 'Controller', 'Torch', 'Wally'], '2': ['CoffeeTable', 'Tv', 'TvBench', 'Cabinet']}
# Wally stands on the mat on the cabinet, a little turned to the couch; his cord goes over the edge to the socket.
WALLY_AT = C(5, 2.43, -10.03) @ R(0, math.pi - .16, 0)
CORD = [(5.20, 2.50, -10.72), (5.42, 2.455, -10.80), (5.75, 2.435, -10.79), (5.965, 2.425, -10.77), (6.03, 2.33, -10.765), (6.06, 1.95, -10.78), (6.10, 1.55, -10.74), (6.17, 1.32, -10.70), (6.2, 1.24, -10.74), (6.2, 1.24, -10.80)]
def main(which, samples=5):
    for w in which:
        bake.begin(); import things, wally; things._m.clear(); things._corn.clear(); B = bake.Set('TABLE' + w, os.path.join(H, 'final'))
        for n in SETS[w]:
            if n == 'Wally':
                a, b, g = wally.build(WALLY_AT, CORD); a.append(rbox('plug', (.21, .24, .17), C(6.2, 1.24, -10.83), plastic('plug', (222, 210, 182), .45, .3), .04, 2, off='z', weight=.5)); B.piece('LR_Wally', a, weight=1.25); B.piece('LR_WallyBelly', b, weight=.8); B.piece('LR_WallyShine', g, weight=.6); continue
            d = things.ALL[n](); B.piece('LR_' + n, d['objects'], weight=d.get('weight', 1.), high=d.get('high'), alone=d.get('alone', False), **d.get('more', {}))
        B.run(samples=samples, ao=.55, ao_far=1.0, cache=os.path.join(H, 'work', 'cache'))
if __name__ == '__main__': main([a for a in sys.argv[1:] if a in SETS] or ['1', '2'])
