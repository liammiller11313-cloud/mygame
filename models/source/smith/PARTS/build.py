"""build.py: the 22 gun parts of the gunsmith, from nothing: python build.py (see smith.py for the other words)."""
import sys, os
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import smith, parts
if __name__ == '__main__':
    import looks
    smith.main(H, 'PARTS1', parts, looks.LOOKS)
