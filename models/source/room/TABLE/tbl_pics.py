"""pics/: python tbl_pics.py room | alone [names]"""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import look; p = lambda n: 'out=' + os.path.join(H, 'pics', n + '.png'); F = [os.path.join(H, 'final')]; ALL = F + [os.path.join(H, '..', s, 'final') for s in ('CLOTH', 'WALLS')] + ['hide=CurtainLBlown,CurtainRBlown,Kernel']; g = lambda n: 'glass=' + os.path.join(H, 'work', n + '.png')
ROOM = {
 'table_from_the_couch': F + [g('news'), 'eye=0.1,4.0,2.4', 'look=0.2,1.5,-2.0', 'fov=42', 'samples=16', 'hide=Kernel'],
 'wally_alone_in_the_dark': ALL + ['dark', 'eye=3.6,3.9,-4.2', 'look=5,3.4,-10.2', 'fov=42', 'samples=20'],
 'wally_by_the_tv': ALL + [g('ad'), 'eye=2.6,4.0,-6.4', 'look=4.7,3.1,-10.2', 'fov=36', 'samples=16'],
 'screen': ALL + [g('news'), 'eye=0,4.2,-5.9', 'look=0,4.2,-10.2', 'fov=55', 'samples=12'],
 'over_the_couch': ALL + [g('ad'), 'eye=0.4,6.0,7.6', 'look=0.6,3.2,-10.2', 'fov=54', 'samples=16'],
 'dark_from_the_couch': ALL + ['dark', 'eye=0,4,2.5', 'look=3,3.6,-11', 'fov=62', 'samples=16'],
 'bench': F + [g('ad'), 'eye=-3.4,3.6,-5.2', 'look=-2.2,1.6,-10.2', 'fov=52', 'samples=12'],
}
ALONE = dict(Wally=(12, 12), Torch=(125, 22), Remote=(35, 48), PopcornBowl=(20, 32), PizzaBox=(12, 40), Cans=(10, 30), Magazine=(0, 55), Controller=(10, 45), CoffeeTable=(20, 28), Tv=(25, 14), TvBench=(18, 22), Cabinet=(20, 18), Kernel=(20, 20))
if sys.argv[1] == 'room': [look.main(ROOM[n] + [p(n)]) for n in sys.argv[2:] or ROOM]
else:
    for n in sys.argv[2:] or ALONE: t, u = ALONE[n]; look.main(F + ['studio', 'only=' + {'Wally': 'Wally,WallyBelly,WallyShine', 'PopcornBowl': 'PopcornBowl,Popcorn'}.get(n, n), 'turn=%d' % t, 'up=%d' % u, 'size=640x480', 'samples=12', 'far=.9', 'glow=.5', p('alone_' + n)])
