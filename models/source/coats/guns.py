"""guns.py: the guns as the game has them: read out of the published models/Guns-*.glb and Sawn-Off.glb (what the owner imported), not out of the work folders."""
import glob, io, json, os, struct
import numpy as np
MODELS = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
FILES = [*sorted(glob.glob(MODELS + '/Guns-*.glb')), MODELS + '/Sawn-Off.glb']
_docs = {}
def _doc(f):
    if f not in _docs:
        b = open(f, 'rb').read(); n, = struct.unpack_from('<I', b, 12); _docs[f] = json.loads(b[20:20 + n]), b[28 + n:]
    return _docs[f]
def ids():
    return sorted({n['name'].split('_')[0] for f in FILES for n in _doc(f)[0]['nodes'] if 'mesh' in n and '_' in n['name']})
def where(gun):
    return next(f for f in FILES if any(n['name'].startswith(gun + '_') and 'mesh' in n for n in _doc(f)[0]['nodes']))
def _view(j, b, i): v = j['bufferViews'][i]; o = v.get('byteOffset', 0); return b[o:o + v['byteLength']]
def _acc(j, b, i):
    a = j['accessors'][i]; w = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]; t = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']]
    return np.frombuffer(_view(j, b, a['bufferView']), t, a['count'] * w, a.get('byteOffset', 0)).reshape(-1, w)
def load(gun):
    """names of the pieces, P (n, 3, 3), N (n, 3, 3), U (n, 3, 2), which piece each triangle is of; barrel -Z, top +Y, right +X, studs"""
    j, b = _doc(where(gun)); names, P, N, U, I = [], [], [], [], []
    for n in j['nodes']:
        if 'mesh' not in n or not n['name'].startswith(gun + '_'): continue
        m = j['meshes'][n['mesh']]['primitives'][0]; A = m['attributes']; k = _acc(j, b, m['indices']).reshape(-1, 3).astype(int)
        P.append((_acc(j, b, A['POSITION']) + np.array(n.get('translation', (0, 0, 0)), 'f4'))[k]); N.append(_acc(j, b, A['NORMAL'])[k]); U.append(_acc(j, b, A['TEXCOORD_0'])[k]); I += [len(names)] * len(k); names.append(n['name'].split('_', 1)[1])
    return names, *(np.concatenate(q).astype('f4') for q in (P, N, U)), np.array(I, 'i4')
def pictures(gun):
    """{'color': PNG bytes, 'normal': ..., 'rough': ...} as they lie in the file"""
    j, b = _doc(where(gun)); m = next(m for m in j['materials'] if m['name'].split('.')[0] == gun); q = m['pbrMetallicRoughness']
    get = lambda t: bytes(_view(j, b, j['images'][j['textures'][t['index']]['source']]['bufferView']))
    return {'color': get(q['baseColorTexture']), 'normal': get(m['normalTexture']), 'rough': get(q['metallicRoughnessTexture'])}
