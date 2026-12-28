import surface as su
LOOKS = {k: su.look('sheet', colour=(.40, .030, .018)) for k in ('panel', 'panelback', 'side', 'weld', 'foot')}
LOOKS.update(strap=su.look('rubber'), clamp=su.look('bright'), screw=su.look('bright'), bar=su.look('sheet', colour=(.40, .030, .018)), saddle=su.look('sheet', colour=(.40, .030, .018)), grip=su.look('rubber'), neck=su.look('bright'), cap=su.look('polymer', colour=(.70, .42, .03)), eye=su.look('bright'), cord=su.look('cord'), glow=su.look('white'))
