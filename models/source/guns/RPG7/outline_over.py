"""The outline tool of ref/, told that this launcher lies upside down in the sheet (its grips point up there): python -I outline_over.py <ref folder> <ID> <glb> <out.png>"""
import sys; REF = sys.argv.pop(1); sys.dont_write_bytecode = True; sys.path.insert(0, REF); import outline
outline.LAY['RPG7'] = 'over'; outline.main()
