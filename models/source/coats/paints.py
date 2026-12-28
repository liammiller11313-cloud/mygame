"""paints.py: what is painted, and the paints. The same table as in src/shared/Util/GunPaint.lua and DESIGN.md chapter 2 / GunsmithConfig.Paints."""
KEEP = {'Bolt', 'Trigger', 'Triggers', 'Hammer', 'HammerR', 'HammerL', 'Charge', 'Rounds', 'Belt', 'Shell', 'Loader', 'Cartridges', 'Rod', 'Flare', 'Rocket', 'Charm', 'Grip', 'Foregrip', 'Bipod', 'Muzzle', 'Sight', 'SightRear', 'SightFront', 'Cylinder', 'Ramrod', 'Frizzen',
        'Lever', 'Arrow', 'String', 'StringShot', 'Quiver', 'Strap'}
ALSO = {'M4A1': {'Sight'}, 'M16A4': {'Sight'}}                                                     # the carry handle is a piece of the gun
NOT = {**{g: {'Mag'} for g in ('DualBerettasL', 'DualBerettasR', 'Glock18', 'M1911A1', 'M9', 'DesertEagle')},     # only the foot of it is seen
       'P90': {'Mag'}}                                                                             # one looks into it
GILT = {'Bolt', 'Trigger', 'Triggers', 'Hammer', 'HammerR', 'HammerL', 'Charge', 'Muzzle', 'Cylinder', 'Bipod', 'Lever'}      # gold goes over these as well
def painted(gun, piece, pattern='Solid'):
    if piece in ALSO.get(gun, ()): return True
    if piece in NOT.get(gun, ()): return pattern == 'Gold'
    return piece not in KEEP or pattern == 'Gold' and piece in GILT
P = lambda pattern, first, second=(0, 0, 0): {'pattern': pattern, 'first': first, 'second': second}
PAINTS = {
    'Bone': P('Solid', (232, 222, 200)), 'Sand': P('Solid', (196, 164, 116)), 'Moss': P('Solid', (92, 108, 70)), 'Rust': P('Solid', (158, 78, 44)), 'Night': P('Solid', (40, 46, 58)), 'Brick': P('Solid', (142, 50, 42)),
    'Ice': P('Solid', (176, 206, 220)), 'Amber': P('Solid', (226, 148, 44)),
    'Woodland': P('Blotch', (98, 112, 66), (58, 42, 28)), 'Desert': P('Blotch', (206, 178, 130), (128, 90, 56)), 'Snowfall': P('Blotch', (236, 238, 240), (128, 136, 144)), 'NightShift': P('Blotch', (66, 76, 94), (24, 27, 34)),
    'Tiger': P('Tiger', (226, 138, 40), (26, 22, 18)), 'Ghost': P('Tiger', (206, 210, 214), (58, 62, 68)), 'Toxic': P('Tiger', (170, 206, 52), (24, 28, 20)),
    'WallyPrint': P('Wally', (230, 216, 184), (112, 74, 48)), 'WallyNight': P('Wally', (44, 50, 66), (196, 176, 140)), 'Gold': P('Gold', (232, 182, 72)),
    'RainPaint': P('Rain', (126, 148, 166), (34, 42, 54)), 'StaticPaint': P('Static', (214, 218, 220), (38, 40, 44)), 'CrackedPaint': P('Cracks', (176, 92, 62), (40, 26, 22)),
    'EditionPaint': P('Edition', (222, 212, 186), (52, 46, 40)), 'WaxPaint': P('Drips', (238, 220, 176), (96, 48, 40)), 'LampsPaint': P('Pools', (250, 198, 96), (26, 30, 44)),
}
