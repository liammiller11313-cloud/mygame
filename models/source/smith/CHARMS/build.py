"""build.py: the 8 charms of the gunsmith, from nothing: python build.py (see smith.py for the other words)."""
import sys, os
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import smith, charms
if __name__ == '__main__':
    try: import looks; LOOKS = looks.LOOKS
    except ImportError: LOOKS = None
    smith.main(H, 'CHARMS1', charms, LOOKS)
