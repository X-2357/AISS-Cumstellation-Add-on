"""Turn Skyrim overlay alphas into Starfield opacity masks by 2D landmark warp into vanilla UV space.

Why a warp and not a bake: the sources are painted in Skyrim head/CBBE body UV. Vanilla Starfield head UV is a
front-centred unwrap and the torso sits in two upright islands (front u~0.19, back u~0.58). Both Skyrim and Starfield
layouts are close to frontal there, so a per-island scale + offset, anchored on landmarks, keeps the stroke shapes.
No VCO file is read. Landmarks come from vanilla mesh UV rasters (donors/uv) and vanilla/VCO texture inspection.
"""
import os, sys, json
import numpy as np
from PIL import Image, ImageFilter
SRC = r'C:/Modding/AnimationSources/Overlay/ocum/base/Textures/CumOverlays/'
UV = r'C:/Modding/AnimationSources/Overlay/donors/uv/'
OUT = r'C:/Modding/AnimationSources/Overlay/build/masks/'
os.makedirs(OUT, exist_ok=True)
S = 2048

# placement number -> (source names for light, source names for heavy)
RECIPE = {
    'face1': (['Facial2'], ['Facial4']),
    'face2': (['Facial1'], ['Facial3']),
    'face3': (['Facial6'], ['Facial10']),
    'face4': (['Facial7'], ['Facial9']),
    'face5': (['Facial11'], ['Facial5']),
    'chest1': (['Breast1'], ['Breast3']),
    'chest2': (['Breast2'], ['Breast5']),
    'chest3': (['Breast7'], ['Breast7']),
    'lower1': (['Vaginal2'], ['Vaginal5']),
    'lower2': (['Butt2'], ['Butt5']),
    'lower3': (['Vaginal1', 'Butt1'], ['Vaginal7', 'Butt7']),
}
# strength: scales peak opacity, both are clipped to 1.
GAIN = {'light': 0.75, 'heavy': 1.0}


def alpha(name):
    im = Image.open(SRC + name + '.dds')
    im.load()
    a = np.asarray(im.convert('RGBA'))[..., 3].astype(np.float32) / 255.0
    return a


def bilinear(a, u, v):
    h, w = a.shape
    x = np.clip(u * w - .5, 0, w - 1.001)
    y = np.clip(v * h - .5, 0, h - 1.001)
    x0 = x.astype(np.int32)
    y0 = y.astype(np.int32)
    fx = x - x0
    fy = y - y0
    return (a[y0, x0] * (1 - fx) * (1 - fy) + a[y0, x0 + 1] * fx * (1 - fy) + a[y0 + 1, x0] * (1 - fx) * fy + a[y0 + 1, x0 + 1] * fx * fy)


yy, xx = np.meshgrid((np.arange(S) + .5) / S, (np.arange(S) + .5) / S, indexing='ij')


def up(mask):
    return np.asarray(Image.fromarray((mask * 255).astype(np.uint8)).resize((S, S), Image.BILINEAR)).astype(np.float32) / 255


head_k = up(np.load(UV + 'femalehead_p.npz')['mask'])
body_k = up(np.load(UV + 'naked_f_p.npz')['mask'])
# island split, read from the UV raster: front torso u<0.39, back torso 0.39<=u<0.76, both above v 0.67
front_k = body_k * (xx < .39) * (yy < .67)
back_k = body_k * (xx >= .39) * (xx < .76) * (yy < .67)


def face_map(a):
    # eyes (0.39/0.605, 0.25), nose 0.37, mouth (0.5, 0.465) in Starfield; mouth (0.5, 0.63) in the Skyrim head layout
    u = .5 + (xx - .5) / .75
    v = .63 + (yy - .465) / .95
    m = bilinear(a, u, v) * head_k
    # keep off the eye slits, soft edge. Eyes are separate meshes; the mask only stops streaks reading as eyelid paint.
    for cx in (.39, .605):
        d = np.sqrt(((xx - cx) / .062) ** 2 + ((yy - .25) / .026) ** 2)
        m *= np.clip((d - .8) / .4, 0, 1)
    return m


def body_map(a):
    # front: chest v~0.25 and tip v~0.62 in Starfield; chest v~0.63, front end v~0.98 in Skyrim
    uf = .5 + (xx - .193) / .9
    vf = .63 + (yy - .25) / 1.05
    # back: tip v~0.63 in Starfield, rear end v~0.0 in Skyrim, axis reversed
    ub = .5 + (xx - .578) / .9
    vb = (.63 - yy) / 1.05
    m = bilinear(a, uf, vf) * front_k * (vf > .4) + bilinear(a, ub, vb) * back_k * (vb < .4)
    return m


def build(names, gain, fn, mirror=False, thin=0.0):
    m = np.zeros((S, S), np.float32)
    for n in names:
        a = alpha(n)
        if mirror:
            a = a[:, ::-1]
        pk = max(float(np.percentile(a[a > .02], 99)) if (a > .02).any() else 1, .05)
        m = np.maximum(m, fn(np.clip(a / pk, 0, 1)))
    if thin:
        m = np.clip((m - thin) / (1 - thin), 0, 1)
    m = np.clip(m, 0, 1) ** .8 * gain
    return m


def normal_from(m, S2=1024, strength=6.0):
    im = Image.fromarray((m * 255).astype(np.uint8)).resize((S2, S2), Image.BILINEAR).filter(ImageFilter.GaussianBlur(3))
    h = np.asarray(im).astype(np.float32) / 255
    dx = np.gradient(h, axis=1) * strength
    dy = np.gradient(h, axis=0) * strength
    nz = 1 / np.sqrt(dx * dx + dy * dy + 1)
    nx = -dx * nz
    ny = -dy * nz
    rgb = np.stack([nx * .5 + .5, ny * .5 + .5, nz * .5 + .5], -1)
    return (rgb * 255).clip(0, 255).astype(np.uint8)


manifest = {}
for look, (lt, hv) in RECIPE.items():
    fn = face_map if look.startswith('face') else body_map
    for st, names in (('light', lt), ('heavy', hv)):
        m = build(names, GAIN[st], fn, mirror=look == 'chest2', thin=.45 if (look, st) == ('chest3', 'light') else 0.0)
        nm = f'{look}_{st}'
        Image.fromarray((m * 255).astype(np.uint8)).save(OUT + nm + '_opacity.png')
        Image.fromarray(normal_from(m)).save(OUT + nm + '_normal.png')
        manifest[nm] = dict(sources=names, coverage_pct=round(float((m > .1).mean()) * 100, 2), peak=round(float(m.max()), 3))
        print(nm, manifest[nm])
# test textures: one tiling patchy coat and one UV checker, neither from the Skyrim art
rng = np.random.default_rng(2357)
n = np.zeros((1024, 1024))
for sz in (8, 16, 32, 64):
    r = rng.random((sz, sz))
    r = np.asarray(Image.fromarray((r * 255).astype(np.uint8)).resize((1024, 1024), Image.BICUBIC)).astype(np.float32) / 255
    n += r * (64 / sz) ** .5 / 2.8
n = (n - n.min()) / (n.max() - n.min())
coat = np.clip((n - .52) / .1, 0, 1)
Image.fromarray((coat * 255).astype(np.uint8)).save(OUT + 'coat_opacity.png')
Image.fromarray(normal_from(coat)).save(OUT + 'coat_normal.png')
cells = 8
cx = (np.arange(1024) * cells // 1024)
chk = ((cx[None, :] + cx[:, None]) % 2).astype(np.float32)
Image.fromarray((chk * 255).astype(np.uint8)).save(OUT + 'uvtest_opacity.png')
Image.fromarray(normal_from(chk * 0)).save(OUT + 'uvtest_normal.png')
json.dump(manifest, open(OUT + 'manifest.json', 'w'), indent=1)
