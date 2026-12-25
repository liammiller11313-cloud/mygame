#!/usr/bin/env python3
"""
modelkit: the shared half of the game's code-built models.

A model script (scripts/light_tower_model.py, scripts/helicopter_model.py)
describes geometry with a Kit, then calls emit_luau() to write the Luau
builder and render() to draw preview sheets. The preview is drawn from the
same rows the Luau is written from, so what the sheet shows is the model.

Roblox conventions mirrored exactly:
  * CFrame.Angles(rx, ry, rz) == Rx @ Ry @ Rz
  * a Cylinder part's axis is its local X; diameter = min(Size.Y, Size.Z)
  * a Ball part's diameter = min(Size)
  * a "round" part is a Block with a Sphere SpecialMesh: an ellipsoid that
    fills its Size and still collides as the box
  * LookVector is -Z; a light's Face picks the face it shines from

Rendering needs numpy and pillow. Writing Luau needs nothing but Python 3.
"""
import math
import os
import shutil
import subprocess

D = math.radians


# ── CFrame ────────────────────────────────────────────────────────────────
def mat_mul(a, b):
    return [[sum(a[i][k] * b[k][j] for k in range(3)) for j in range(3)] for i in range(3)]


def mat_vec(a, v):
    return [sum(a[i][k] * v[k] for k in range(3)) for i in range(3)]


def rx(t):
    c, s = math.cos(t), math.sin(t)
    return [[1, 0, 0], [0, c, -s], [0, s, c]]


def ry(t):
    c, s = math.cos(t), math.sin(t)
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def rz(t):
    c, s = math.cos(t), math.sin(t)
    return [[c, -s, 0], [s, c, 0], [0, 0, 1]]


IDENTITY = [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


class CF:
    def __init__(self, R=None, p=(0.0, 0.0, 0.0)):
        self.R = R if R is not None else IDENTITY
        self.p = list(p)

    def __mul__(self, o):
        if isinstance(o, CF):
            q = mat_vec(self.R, o.p)
            return CF(mat_mul(self.R, o.R), [q[i] + self.p[i] for i in range(3)])
        q = mat_vec(self.R, o)
        return [q[i] + self.p[i] for i in range(3)]

    def axis(self, local):
        return mat_vec(self.R, local)


def at(x, y, z):
    return CF(None, (x, y, z))


def ang(ax=0.0, ay=0.0, az=0.0):
    return CF(mat_mul(mat_mul(rx(D(ax)), ry(D(ay))), rz(D(az))))


def axis_z():
    """A cylinder lying along Z."""
    return ang(0, 90, 0)


def axis_y():
    """A cylinder standing up."""
    return ang(0, 0, 90)


def along(p0, p1):
    """A frame at the midpoint of p0-p1 whose local Y runs along the segment, and its length."""
    d = [p1[i] - p0[i] for i in range(3)]
    n = math.sqrt(sum(v * v for v in d))
    y = [v / n for v in d]
    ref = [0.0, 0.0, 1.0] if abs(y[2]) < 0.9 else [1.0, 0.0, 0.0]
    x = [y[1] * ref[2] - y[2] * ref[1], y[2] * ref[0] - y[0] * ref[2], y[0] * ref[1] - y[1] * ref[0]]
    xn = math.sqrt(sum(v * v for v in x))
    x = [v / xn for v in x]
    z = [x[1] * y[2] - x[2] * y[1], x[2] * y[0] - x[0] * y[2], x[0] * y[1] - x[1] * y[0]]
    R = [[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]]
    mid = [(p0[i] + p1[i]) / 2 for i in range(3)]
    return CF(R, mid), n


def euler_xyz(R):
    """Inverse of Rx(a) Ry(b) Rz(c): degrees (a, b, c)."""
    s = max(-1.0, min(1.0, R[0][2]))
    b = math.asin(s)
    if abs(s) < 0.999999:
        a = math.atan2(-R[1][2], R[2][2])
        c = math.atan2(-R[0][1], R[0][0])
    else:
        a = math.atan2(R[2][1], R[1][1])
        c = 0.0
    return math.degrees(a), math.degrees(b), math.degrees(c)


FACES = {
    "Front": (0, 0, -1),
    "Back": (0, 0, 1),
    "Top": (0, 1, 0),
    "Bottom": (0, -1, 0),
    "Right": (1, 0, 0),
    "Left": (-1, 0, 0),
}


class Ref:
    """A light property written as a Luau expression, previewed as a value."""

    def __init__(self, lua, value):
        self.lua = lua
        self.value = value


def value_of(v):
    return v.value if isinstance(v, Ref) else v


# ── The kit ─────────────────────────────────────────────────────────────────
class Kit:
    def __init__(self):
        self.parts = []
        self.palette = {}  # rgb tuple -> Luau local name, in declaration order
        self.lights = {}  # key -> {"cls": str, "props": {name: value}}
        self.submodels = []  # (name, pivot CF, primary part name or None)
        self.labels = {}  # key -> {"face", "text", "color", "font"}: lettering on a part's side face
        self._group = ""

    def color(self, name, rgb):
        rgb = tuple(rgb)
        self.palette[rgb] = name
        return rgb

    def group(self, title):
        self._group = title

    def light(self, key, cls, **props):
        assert key.isalnum(), key
        self.lights[key] = {"cls": cls, "props": props}

    def submodel(self, name, pivot, primary=None):
        self.submodels.append((name, pivot, primary))

    def label(self, key, face, text, color, font="Oswald"):
        """Lettering a row can carry ("labels=[key]"): a SurfaceGui on the row's
        Left or Right face, the text scaled to fill it. Only side faces, so the
        text's up is the part's +Y and it reads left to right from outside."""
        assert key.isalnum() and face in ("Left", "Right"), (key, face)
        self.labels[key] = {"face": face, "text": text, "color": tuple(color), "font": font}

    def part(self, name, size, frame, color, material="SmoothPlastic", shape="Block", **kw):
        assert shape in ("Block", "Cylinder", "Ball", "Ellipsoid"), shape
        row = dict(
            name=name,
            size=tuple(float(v) for v in size),
            cf=frame,
            color=tuple(color),
            material=material,
            shape=shape,
            group=self._group,
        )
        row.update(kw)
        for key in row.get("lights", ()):
            assert key in self.lights, key
        for key in row.get("labels", ()):
            assert key in self.labels, key
        self.parts.append(row)
        return row

    def corners(self, row):
        sx, sy, sz = row["size"]
        for cx in (-sx / 2, sx / 2):
            for cy in (-sy / 2, sy / 2):
                for cz in (-sz / 2, sz / 2):
                    yield row["cf"] * [cx, cy, cz]

    def bounds(self, include_base=False):
        pts = [p for r in self.parts if include_base or not r.get("base") for p in self.corners(r)]
        xs, ys, zs = zip(*pts)
        return min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)


# ── Luau ────────────────────────────────────────────────────────────────────
def fmt(v):
    r = round(v, 3)
    if abs(r) < 0.0005:
        r = 0.0
    s = ("%.3f" % r).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def fmt_deg(v):
    r = round(v, 2)
    if abs(r) < 0.005:
        return "0"
    return ("%.2f" % r).rstrip("0").rstrip(".")


def lua_cframe(frame):
    x, y, z = frame.p
    a, b, c = euler_xyz(frame.R)
    chk = mat_mul(mat_mul(rx(D(round(a, 2))), ry(D(round(b, 2)))), rz(D(round(c, 2))))
    err = max(abs(chk[i][j] - frame.R[i][j]) for i in range(3) for j in range(3))
    assert err < 1e-3, err
    if fmt_deg(a) == "0" and fmt_deg(b) == "0" and fmt_deg(c) == "0":
        return "at(%s, %s, %s)" % (fmt(x), fmt(y), fmt(z))
    return "at(%s, %s, %s, %s, %s, %s)" % (fmt(x), fmt(y), fmt(z), fmt_deg(a), fmt_deg(b), fmt_deg(c))


def lua_value(kit, v):
    if isinstance(v, Ref):
        return v.lua
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return fmt(v)
    if isinstance(v, tuple) and len(v) == 3:
        return kit.palette.get(v) or "rgb(%d, %d, %d)" % v
    if isinstance(v, str) and v in FACES:
        return "Enum.NormalId.%s" % v
    raise ValueError(v)


TEMPLATE = '''--!strict
--[[
{doc}
]]

local {module} = {{}}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function V(x: number, y: number, z: number): Vector3
	return Vector3.new(x, y, z)
end

--[[ Position, then rotation in DEGREES, applied as CFrame.Angles does. ]]
local function at(x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
	local frame = CFrame.new(x, y, z)
	if rx or ry or rz then
		frame *= CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0))
	end
	return frame
end

{palette}
{constants}
--[[ The lights a row can carry, by key: "light=<key>" in its flags. Every one
     is built in the state written here; turning them on is somebody else's job. ]]
local LIGHTS: {{ [string]: {{ class: string, props: {{ [string]: any }} }} }} = {{
{lights}
}}

--[[ Child models, each with the pivot it turns about and the part it is
     anchored by: name, pivot, primary part. ]]
local SUBMODELS: {{ {{ any }} }} = {{
{submodels}
}}

--[[ One row per part: name, size, where, colour, material, flags, child model.
       cyl / ball   the part's shape (a Cylinder lies along its own X axis)
       round        an ellipsoid: a Sphere mesh filling the Size, colliding as the box
       solid        it collides; trim does not
       shadow       it casts one; only the big pieces do
       tint / glaze / faint / clear  0.2 / 0.6 / 0.8 / 1 transparency
       shine        a Reflectance of 0.3, for glass
       detail       close-up dressing only: a lean build leaves it out
       ghost        not queryable: rays and bullets pass through it
       light=<key>  carries that light from LIGHTS ]]
local M = Enum.Material

{labels_decl}local PARTS: {{ {{ any }} }} = {{
{rows}
}}
{pivot_decl}
--[[ A fresh, unparented copy. A lean one (build(true)) leaves out the rows
     flagged "detail", for a small screen that would not show them. ]]
function {module}.build(lean: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "{model_name}"

	local groups: {{ [string]: Model }} = {{}}
	for _, spec in SUBMODELS do
		local group = Instance.new("Model")
		group.Name = spec[1] :: string
		group.Parent = model
		groups[group.Name] = group
	end

	local base: BasePart? = nil
	for _, row in PARTS do
		local name = row[1] :: string
		local flags = " " .. ((row[6] or "") :: string) .. " "
		local function has(flag: string): boolean
			return string.find(flags, " " .. flag .. " ", 1, true) ~= nil
		end
		if lean and has("detail") then
			continue
		end

		local part = Instance.new("Part")
		part.Name = name
		part.Shape = if has("cyl")
			then Enum.PartType.Cylinder
			elseif has("ball") then Enum.PartType.Ball
			else Enum.PartType.Block
		part.Size = row[2] :: Vector3
		part.CFrame = row[3] :: CFrame
		part.Color = row[4] :: Color3
		part.Material = row[5] :: Enum.Material
		part.Transparency = if has("clear")
			then 1
			elseif has("faint") then 0.8
			elseif has("glaze") then 0.6
			elseif has("tint") then 0.2
			else 0
		if has("shine") then
			part.Reflectance = 0.3
		end
		part.Anchored = true
		part.CanCollide = has("solid")
		part.CanTouch = false
		part.CastShadow = has("shadow")
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if has("round") then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
		end
		for key in string.gmatch(flags, "light=(%w+)") do
			local spec = LIGHTS[key]
			if spec then
				local light = Instance.new(spec.class)
				for property, value in spec.props do
					(light :: any)[property] = value
				end
				light.Parent = part
			end
		end
{labels_loop}		if has("ghost") then
			part.CanQuery = false
		end
		if name == "Base" then
			part.CanQuery = false
			base = part
		end
		local parentName = row[7] :: string?
		part.Parent = if parentName then groups[parentName] or model else model
	end

	--[[ A Model with a primary part has that part's pivot, and its own
	     WorldPivot counts for nothing: there the pivot goes onto the part. ]]
	for _, spec in SUBMODELS do
		local group = groups[spec[1] :: string]
		local pivot = spec[2] :: CFrame
		local primary = spec[3] :: string?
		local found = if primary then group:FindFirstChild(primary) else nil
		if found and found:IsA("BasePart") then
			group.PrimaryPart = found
			found.PivotOffset = found.CFrame:ToObjectSpace(pivot)
		else
			group.WorldPivot = pivot
		end
	end

	if base then
		model.PrimaryPart = base
{pivot_set}	end
	return model
end

return {module}
'''


def emit_luau(kit, path, *, module, model_name, doc, constants="", pivot=None):
    """Write the Luau builder. `pivot` is a CF, relative to the Base part's
    centre, that becomes Base.PivotOffset; None leaves the pivot on the Base."""
    rows = []
    last = None
    for row in kit.parts:
        if row["group"] != last:
            last = row["group"]
            rows.append("\t-- %s" % last)
        flags = []
        shape = row["shape"]
        if shape == "Cylinder":
            flags.append("cyl")
        elif shape == "Ball":
            flags.append("ball")
        elif shape == "Ellipsoid":
            flags.append("round")
        if row.get("solid"):
            flags.append("solid")
        if row.get("shadow"):
            flags.append("shadow")
        t = row.get("transparency") or 0
        if t >= 0.999:
            flags.append("clear")
        elif abs(t - 0.8) < 1e-9:
            flags.append("faint")
        elif abs(t - 0.6) < 1e-9:
            flags.append("glaze")
        elif t > 0:
            assert abs(t - 0.2) < 1e-9, (row["name"], t)
            flags.append("tint")
        reflectance = row.get("reflectance") or 0
        if reflectance:
            assert abs(reflectance - 0.3) < 1e-9, (row["name"], reflectance)
            flags.append("shine")
        if row.get("detail"):
            flags.append("detail")
        if row.get("ghost"):
            flags.append("ghost")
        for key in row.get("lights", ()):
            flags.append("light=%s" % key)
        for key in row.get("labels", ()):
            flags.append("label=%s" % key)
        sx, sy, sz = row["size"]
        fields = [
            '"%s"' % row["name"],
            "V(%s, %s, %s)" % (fmt(sx), fmt(sy), fmt(sz)),
            lua_cframe(row["cf"]),
            lua_value(kit, row["color"]),
            "M.%s" % row["material"],
        ]
        if flags or row.get("parent"):
            fields.append('"%s"' % " ".join(flags))
        if row.get("parent"):
            fields.append('"%s"' % row["parent"])
        rows.append("\t{ %s }," % ", ".join(fields))

    used = set()
    for row in kit.parts:
        used.add(row["color"])
    for spec in kit.lights.values():
        for v in spec["props"].values():
            if isinstance(v, tuple):
                used.add(v)
    for spec in kit.labels.values():
        used.add(spec["color"])
    palette = ["local %s = rgb(%d, %d, %d)" % ((name,) + rgb) for rgb, name in kit.palette.items() if rgb in used]

    lights = []
    for key, spec in kit.lights.items():
        props = ", ".join("%s = %s" % (k, lua_value(kit, v)) for k, v in spec["props"].items())
        lights.append('\t%s = { class = "%s", props = { %s } },' % (key, spec["cls"], props))

    subs = []
    for name, frame, primary in kit.submodels:
        subs.append(
            '\t{ "%s", %s%s },' % (name, lua_cframe(frame), (', "%s"' % primary) if primary else "")
        )

    if pivot is not None:
        pivot_decl = "\n--[[ The model's pivot, relative to the Base plate's centre. ]]\nlocal PIVOT_OFFSET = %s\n" % (
            lua_cframe(pivot)
        )
        pivot_set = "\t\tbase.PivotOffset = PIVOT_OFFSET\n"
    else:
        pivot_decl = ""
        pivot_set = ""

    # Lettering is written only for a kit that has some, so a model without
    # any comes out exactly as it did before labels existed.
    labels_decl = labels_loop = ""
    if kit.labels:
        entries = [
            '\t%s = { face = Enum.NormalId.%s, text = "%s", color = %s, font = Enum.Font.%s },'
            % (key, spec["face"], spec["text"], lua_value(kit, spec["color"]), spec["font"])
            for key, spec in kit.labels.items()
        ]
        labels_decl = (
            "--[[ Lettering a row can carry, by key: \"label=<key>\" in its flags. Each is a\n"
            "     SurfaceGui on that side face of its (invisible) part, the text scaled to\n"
            "     fill it, lit by the scene. ]]\n"
            "local LABELS: { [string]: { face: Enum.NormalId, text: string, color: Color3, font: Enum.Font } } = {\n"
            + "\n".join(entries)
            + "\n}\n\n"
        )
        # MaxDistance past the escape's long-lens shots (the Sighting's, and the
        # fly-off's, out to about 560 studs), so no lettering pops in or out mid-shot.
        labels_loop = """\t\tfor key in string.gmatch(flags, "label=(%w+)") do
\t\t\tlocal spec = LABELS[key]
\t\t\tif spec then
\t\t\t\tlocal gui = Instance.new("SurfaceGui")
\t\t\t\tgui.Name = "Lettering"
\t\t\t\tgui.Face = spec.face
\t\t\t\tgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
\t\t\t\tgui.PixelsPerStud = 40
\t\t\t\tgui.LightInfluence = 1
\t\t\t\tgui.MaxDistance = 1000
\t\t\t\tlocal text = Instance.new("TextLabel")
\t\t\t\ttext.Size = UDim2.fromScale(1, 1)
\t\t\t\ttext.BackgroundTransparency = 1
\t\t\t\ttext.Text = spec.text
\t\t\t\ttext.TextColor3 = spec.color
\t\t\t\ttext.Font = spec.font
\t\t\t\ttext.TextScaled = true
\t\t\t\ttext.Parent = gui
\t\t\t\tgui.Parent = part
\t\t\tend
\t\tend
"""
    out = TEMPLATE.format(
        doc=doc.rstrip("\n"),
        module=module,
        model_name=model_name,
        palette="\n".join(palette) + "\n",
        constants=(constants.strip("\n") + "\n") if constants.strip() else "",
        lights="\n".join(lights),
        submodels="\n".join(subs),
        rows="\n".join(rows),
        pivot_decl=pivot_decl,
        pivot_set=pivot_set,
        labels_decl=labels_decl,
        labels_loop=labels_loop,
    )
    with open(path, "w") as fh:
        fh.write(out)
    stylua = shutil.which("stylua") or ("/root/.cargo/bin/stylua" if os.path.exists("/root/.cargo/bin/stylua") else None)
    if stylua:
        subprocess.run([stylua, path], check=True)
    return out


# ── Preview renderer ────────────────────────────────────────────────────────
def render(kit, path, views, *, lit_color=(255, 224, 172), tile=(960, 760)):
    """views: (lit, camera, target, fov, label). Lit views switch every light on
    and make every row with lamp=True glow; Neon rows always glow."""
    render_frames([(kit,) + tuple(view) for view in views], path, lit_color=lit_color, tile=tile)


def render_frames(frames, path, *, lit_color=(255, 224, 172), tile=(960, 760), cols=2, ground=None, letterbox=0.0,
                  fog=None, labels=True):
    """Like render, but each frame brings its own kit: (kit, lit, camera, target,
    fov, label). For storyboards, where the model moves between panels.

    ground: (x0, x1, z0, z1, step) rectangles of asphalt tiles; by default the
    small lot the model previews stand on. letterbox: the fraction of each
    panel's height blacked out top and bottom, as a cutscene frames it. fog:
    the night fog's density per stud (0.03 by default, thick enough to hide a
    lot's edges; a storyboard of a whole map wants far less). labels=False
    leaves off each panel's caption bar, for animation frames."""
    ground_rects = ground or [(-40, 46, -40, 40, 2.0)]
    night_fog = 0.030 if fog is None else fog
    import numpy as np
    from PIL import Image, ImageDraw, ImageFilter, ImageFont

    def srgb_to_lin(c):
        c = np.asarray(c, dtype=float) / 255.0
        return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)

    def lin_to_srgb(c):
        c = np.clip(c, 0, 1)
        return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)

    def tess(row):
        sx, sy, sz = row["size"]
        tris = []
        shape = row["shape"]
        if shape == "Block":
            hx, hy, hz = sx / 2, sy / 2, sz / 2
            faces = [
                ((1, 0, 0), [(hx, -hy, -hz), (hx, hy, -hz), (hx, hy, hz), (hx, -hy, hz)]),
                ((-1, 0, 0), [(-hx, -hy, hz), (-hx, hy, hz), (-hx, hy, -hz), (-hx, -hy, -hz)]),
                ((0, 1, 0), [(-hx, hy, -hz), (-hx, hy, hz), (hx, hy, hz), (hx, hy, -hz)]),
                ((0, -1, 0), [(-hx, -hy, hz), (-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz)]),
                ((0, 0, 1), [(hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz), (-hx, -hy, hz)]),
                ((0, 0, -1), [(-hx, -hy, -hz), (-hx, hy, -hz), (hx, hy, -hz), (hx, -hy, -hz)]),
            ]
            for n, q in faces:
                tris.append((q[0], q[1], q[2], n, n, n))
                tris.append((q[0], q[2], q[3], n, n, n))
        elif shape == "Cylinder":
            r = min(sy, sz) / 2
            h = sx / 2
            seg = 24
            for i in range(seg):
                a0 = 2 * math.pi * i / seg
                a1 = 2 * math.pi * (i + 1) / seg
                y0, z0 = r * math.cos(a0), r * math.sin(a0)
                y1, z1 = r * math.cos(a1), r * math.sin(a1)
                n0 = (0, math.cos(a0), math.sin(a0))
                n1 = (0, math.cos(a1), math.sin(a1))
                tris.append(((-h, y0, z0), (h, y0, z0), (h, y1, z1), n0, n0, n1))
                tris.append(((-h, y0, z0), (h, y1, z1), (-h, y1, z1), n0, n1, n1))
                tris.append(((h, 0, 0), (h, y0, z0), (h, y1, z1), (1, 0, 0), (1, 0, 0), (1, 0, 0)))
                tris.append(((-h, 0, 0), (-h, y1, z1), (-h, y0, z0), (-1, 0, 0), (-1, 0, 0), (-1, 0, 0)))
        else:  # Ball or Ellipsoid
            if shape == "Ball":
                a = b = c = min(sx, sy, sz) / 2
            else:
                a, b, c = sx / 2, sy / 2, sz / 2
            st, sl = 12, 20

            def pt(i, j):
                th = math.pi * i / st
                ph = 2 * math.pi * j / sl
                u = (math.sin(th) * math.cos(ph), math.cos(th), math.sin(th) * math.sin(ph))
                p = (a * u[0], b * u[1], c * u[2])
                n = (u[0] / a, u[1] / b, u[2] / c)
                nn = math.sqrt(sum(v * v for v in n)) or 1
                return p, (n[0] / nn, n[1] / nn, n[2] / nn)

            for i in range(st):
                for j in range(sl):
                    (p00, n00), (p10, n10) = pt(i, j), pt(i + 1, j)
                    (p11, n11), (p01, n01) = pt(i + 1, j + 1), pt(i, j + 1)
                    tris.append((p00, p10, p11, n00, n10, n11))
                    tris.append((p00, p11, p01, n00, n11, n01))
        out = []
        for va, vb, vc, na, nb, nc in tris:
            out.append(
                (
                    row["cf"] * list(va),
                    row["cf"] * list(vb),
                    row["cf"] * list(vc),
                    mat_vec(row["cf"].R, na),
                    mat_vec(row["cf"].R, nb),
                    mat_vec(row["cf"].R, nc),
                )
            )
        return out

    lit_rgb = srgb_to_lin(lit_color)

    def scene(kit, lit, W, H, cam, target, fov):
        cam = np.array(cam, float)
        target = np.array(target, float)
        fwd = target - cam
        fwd /= np.linalg.norm(fwd)
        right = np.cross(fwd, [0, 1, 0])
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        f = 1 / math.tan(math.radians(fov) / 2)
        aspect = W / H
        depth = np.full((H, W), np.inf)
        albedo = np.zeros((H, W, 3))
        normal = np.zeros((H, W, 3))
        pos = np.zeros((H, W, 3))
        emis = np.zeros((H, W, 3))
        spec = np.zeros((H, W))
        refl = np.zeros((H, W))

        def raster(tri, col, em, sp, rf=0.0):
            P = np.array(tri[:3], float)
            N = np.array(tri[3:], float)
            d = P - cam
            z = d @ fwd
            if np.any(z < 0.3):
                return
            x = d @ right
            y = d @ up
            sx = (x / z * f / aspect * 0.5 + 0.5) * W
            sy = (0.5 - y / z * f * 0.5) * H
            x0 = max(int(math.floor(sx.min())), 0)
            x1 = min(int(math.ceil(sx.max())), W - 1)
            y0 = max(int(math.floor(sy.min())), 0)
            y1 = min(int(math.ceil(sy.max())), H - 1)
            if x0 > x1 or y0 > y1:
                return
            area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
            if abs(area) < 1e-9:
                return
            px, py = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            w0 = ((sx[1] - px) * (sy[2] - py) - (sx[2] - px) * (sy[1] - py)) / area
            w1 = ((sx[2] - px) * (sy[0] - py) - (sx[0] - px) * (sy[2] - py)) / area
            w2 = 1 - w0 - w1
            inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
            if not inside.any():
                return
            iz = w0 / z[0] + w1 / z[1] + w2 / z[2]
            zp = 1 / np.where(iz > 0, iz, 1e-9)
            sub = depth[y0 : y1 + 1, x0 : x1 + 1]
            m = inside & (zp < sub)
            if not m.any():
                return
            sub[m] = zp[m]
            k0 = (w0 / z[0] * zp)[m][:, None]
            k1 = (w1 / z[1] * zp)[m][:, None]
            k2 = (w2 / z[2] * zp)[m][:, None]
            pos[y0 : y1 + 1, x0 : x1 + 1][m] = k0 * P[0] + k1 * P[1] + k2 * P[2]
            nn = k0 * N[0] + k1 * N[1] + k2 * N[2]
            nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
            normal[y0 : y1 + 1, x0 : x1 + 1][m] = nn
            albedo[y0 : y1 + 1, x0 : x1 + 1][m] = col
            emis[y0 : y1 + 1, x0 : x1 + 1][m] = em
            spec[y0 : y1 + 1, x0 : x1 + 1][m] = sp
            refl[y0 : y1 + 1, x0 : x1 + 1][m] = rf

        # the ground: asphalt with painted lines, tiled so near tiles can be clipped
        ground = srgb_to_lin((52, 52, 55))
        line = srgb_to_lin((150, 140, 110))
        for x0, x1, z0, z1, g in ground_rects:
            for gx in np.arange(x0, x1, g):
                for gz in np.arange(z0, z1, g):
                    col = line if (abs((gz + 17) % 10 - 5) < 0.12 or abs(gx - 18) < 0.12) else ground
                    q = [(gx, 0, gz), (gx + g, 0, gz), (gx + g, 0, gz + g), (gx, 0, gz + g)]
                    n = (0, 1, 0)
                    raster((q[0], q[1], q[2], n, n, n), col, (0, 0, 0), 0.05)
                    raster((q[0], q[2], q[3], n, n, n), col, (0, 0, 0), 0.05)

        shine = {"Metal": 0.35, "Glass": 0.6, "SmoothPlastic": 0.25, "DiamondPlate": 0.3, "Rubber": 0.03,
                 "CorrodedMetal": 0.08}
        lights = []
        for row in kit.parts:
            if row.get("base") or (row.get("transparency") or 0) >= 0.999:
                continue  # invisible in the game, so invisible here
            col = srgb_to_lin(row["color"])
            em = np.zeros(3)
            sp = shine.get(row["material"], 0.15)
            if row.get("lamp"):
                if lit:
                    col = lit_rgb
                    em = lit_rgb * 9.0
                else:
                    col = srgb_to_lin((60, 64, 70))
                    sp = 0.9
            elif row["material"] == "Neon" or (lit and row.get("glow")):
                em = srgb_to_lin(row["color"]) * 5.0
            if lit:
                for key in row.get("lights", ()):
                    spec_l = kit.lights[key]
                    props = {k: value_of(v) for k, v in spec_l["props"].items()}
                    colour = srgb_to_lin(props.get("Color", lit_color))
                    rng_l = float(props.get("Range", 16))
                    bright = float(props.get("Brightness", 1))
                    if spec_l["cls"] == "SpotLight":
                        d = np.array(row["cf"].axis(FACES[props.get("Face", "Front")]), float)
                        lights.append(("spot", np.array(row["cf"].p), d, float(props.get("Angle", 90)), rng_l, bright, colour))
                    elif spec_l["cls"] == "PointLight":
                        lights.append(("point", np.array(row["cf"].p), None, 0.0, rng_l, bright, colour))
            for tri in tess(row):
                raster(tri, col, em, sp, float(row.get("reflectance") or 0.0))

        def letter(row, lab):
            """A label as its SurfaceGui draws it: the text, as big as fits
            (TextScaled), on the carrier's side face, upright (the part's +Y)
            and reading left to right from outside the face."""
            n = FACES[lab["face"]]
            text_up = (0.0, 1.0, 0.0)
            looking = (-n[0], -n[1], -n[2])  # at the face, from outside it
            across = (looking[1] * text_up[2] - looking[2] * text_up[1], looking[2] * text_up[0] - looking[0] * text_up[2],
                      looking[0] * text_up[1] - looking[1] * text_up[0])
            half = [v / 2 for v in row["size"]]
            hn = sum(abs(n[i]) * half[i] for i in range(3))
            ha = sum(abs(across[i]) * half[i] for i in range(3))
            hu = sum(abs(text_up[i]) * half[i] for i in range(3))

            def corner(a, b):
                return row["cf"] * [n[i] * (hn + 0.004) + across[i] * a * ha + text_up[i] * b * hu for i in range(3)]

            quad = [corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1)]
            uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
            per_stud = 90
            tw, th = max(int(2 * ha * per_stud), 8), max(int(2 * hu * per_stud), 8)
            mask = Image.new("L", (tw, th), 0)
            pen = ImageDraw.Draw(mask)
            size = th
            while True:
                try:
                    fnt = ImageFont.truetype("DejaVuSansCondensed-Bold.ttf", size)
                except Exception:
                    fnt = ImageFont.truetype("DejaVuSans-Bold.ttf", size)
                box = pen.textbbox((0, 0), lab["text"], font=fnt)
                if size <= 6 or (box[2] - box[0] <= tw * 0.98 and box[3] - box[1] <= th * 0.9):
                    break
                size -= 2
            pen.text(((tw - (box[2] - box[0])) / 2 - box[0], (th - (box[3] - box[1])) / 2 - box[1]), lab["text"],
                     fill=255, font=fnt)
            ink = np.asarray(mask) > 110
            nrm = np.array(row["cf"].axis(n), float)
            col = srgb_to_lin(lab["color"])
            for tri in ((0, 1, 2), (0, 2, 3)):
                P3 = np.array([quad[i] for i in tri], float)
                UV = np.array([uvs[i] for i in tri], float)
                d = P3 - cam
                z = d @ fwd
                if np.any(z < 0.3):
                    continue
                sx = (d @ right / z * f / aspect * 0.5 + 0.5) * W
                sy = (0.5 - d @ up / z * f * 0.5) * H
                x0, x1 = max(int(math.floor(sx.min())), 0), min(int(math.ceil(sx.max())), W - 1)
                y0, y1 = max(int(math.floor(sy.min())), 0), min(int(math.ceil(sy.max())), H - 1)
                if x0 > x1 or y0 > y1:
                    continue
                area = (sx[1] - sx[0]) * (sy[2] - sy[0]) - (sx[2] - sx[0]) * (sy[1] - sy[0])
                if abs(area) < 1e-9:
                    continue
                px, py = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
                w0 = ((sx[1] - px) * (sy[2] - py) - (sx[2] - px) * (sy[1] - py)) / area
                w1 = ((sx[2] - px) * (sy[0] - py) - (sx[0] - px) * (sy[2] - py)) / area
                w2 = 1 - w0 - w1
                inside = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
                iz = w0 / z[0] + w1 / z[1] + w2 / z[2]
                zp = 1 / np.where(iz > 0, iz, 1e-9)
                k0, k1, k2 = w0 / z[0] * zp, w1 / z[1] * zp, w2 / z[2] * zp
                u = np.clip(k0 * UV[0, 0] + k1 * UV[1, 0] + k2 * UV[2, 0], 0, 0.9999)
                v = np.clip(k0 * UV[0, 1] + k1 * UV[1, 1] + k2 * UV[2, 1], 0, 0.9999)
                on = ink[(v * th).astype(int), (u * tw).astype(int)]
                sub = depth[y0 : y1 + 1, x0 : x1 + 1]
                m = inside & on & (zp < sub + 0.02)
                if not m.any():
                    continue
                sub[m] = zp[m]
                albedo[y0 : y1 + 1, x0 : x1 + 1][m] = col
                normal[y0 : y1 + 1, x0 : x1 + 1][m] = nrm
                pos[y0 : y1 + 1, x0 : x1 + 1][m] = (k0[..., None] * P3[0] + k1[..., None] * P3[1]
                                                    + k2[..., None] * P3[2])[m]
                emis[y0 : y1 + 1, x0 : x1 + 1][m] = 0
                spec[y0 : y1 + 1, x0 : x1 + 1][m] = 0.1
                refl[y0 : y1 + 1, x0 : x1 + 1][m] = 0

        lettering = getattr(kit, "labels", {})
        for row in kit.parts:
            for key in row.get("labels", ()):
                if key in lettering:
                    letter(row, lettering[key])

        hit = np.isfinite(depth)
        if lit:
            sun_dir = np.array([-0.35, 0.8, 0.5])
            sun_col = np.array([0.12, 0.14, 0.24]) * 0.9
            sky = np.array([0.035, 0.042, 0.070])
            gnd = np.array([0.012, 0.010, 0.010])
        else:
            sun_dir = np.array([-0.45, 0.62, 0.65])
            sun_col = np.array([1.00, 0.72, 0.48]) * 1.25
            sky = np.array([0.30, 0.34, 0.46])
            gnd = np.array([0.10, 0.08, 0.06])
        sun_dir = sun_dir / np.linalg.norm(sun_dir)
        ndl = np.clip(np.einsum("ijk,k->ij", normal, sun_dir), 0, 1)
        hemi = 0.5 + 0.5 * normal[..., 1]
        amb = gnd[None, None, :] * (1 - hemi[..., None]) + sky[None, None, :] * hemi[..., None]
        view = cam[None, None, :] - pos
        view /= np.linalg.norm(view, axis=2, keepdims=True) + 1e-9
        half = view + sun_dir[None, None, :]
        half /= np.linalg.norm(half, axis=2, keepdims=True) + 1e-9
        spec_term = np.clip(np.einsum("ijk,ijk->ij", normal, half), 0, 1) ** 40 * spec
        color = albedo * (amb + sun_col[None, None, :] * ndl[..., None]) + sun_col[None, None, :] * spec_term[..., None]

        def cone_of(dirn, d, angle):
            cos_out = math.cos(math.radians(angle / 2))
            cos_in = math.cos(math.radians(angle / 2 * 0.55))
            ca = np.einsum("ijk,k->ij", dirn, d)
            c = np.clip((ca - cos_out) / (cos_in - cos_out), 0, 1)
            return c * c * (3 - 2 * c)

        for kind, lp, d, angle, rng_l, bright, colour in lights:
            vec = pos - lp[None, None, :]
            dist = np.linalg.norm(vec, axis=2) + 1e-9
            dirn = vec / dist[..., None]
            att = np.clip(1 - dist / rng_l, 0, 1) ** 2
            nl = np.clip(np.einsum("ijk,ijk->ij", normal, -dirn), 0, 1)
            cone = cone_of(dirn, d, angle) if kind == "spot" else 1.0
            color += albedo * colour[None, None, :] * (bright * 2.2 * cone * att * nl)[..., None]
        color += emis
        # Reflectance: the sky (or the ground) mirrored, more of it at a glancing angle
        if refl.any():
            nv = np.clip(np.einsum("ijk,ijk->ij", normal, view), 0, 1)
            mirrored = 2 * nv[..., None] * normal - view
            if lit:
                s_top, s_bot, s_gnd = np.array([0.004, 0.006, 0.014]), np.array([0.030, 0.034, 0.050]), np.array(
                    [0.01, 0.01, 0.012])
            else:
                s_top, s_bot, s_gnd = np.array([0.18, 0.24, 0.40]), np.array([0.95, 0.62, 0.38]), np.array(
                    [0.06, 0.06, 0.065])
            upward = np.clip(mirrored[..., 1], 0, 1)[..., None]
            env = np.where(mirrored[..., 1:2] >= 0, s_top * upward + s_bot * (1 - upward), s_gnd)
            fresnel = refl + (1 - refl) * (1 - nv) ** 5
            fresnel = np.where(refl > 0, fresnel, 0.0)[..., None]
            color = color * (1 - fresnel) + env * fresnel

        yy = np.linspace(0, 1, H)[:, None]
        if lit:
            top, bot = np.array([0.004, 0.006, 0.014]), np.array([0.030, 0.034, 0.050])
            fog_col, fog_k = np.array([0.020, 0.024, 0.036]), night_fog
        else:
            top, bot = np.array([0.18, 0.24, 0.40]), np.array([0.95, 0.62, 0.38])
            fog_col, fog_k = np.array([0.55, 0.45, 0.40]), 0.016
        bg = top[None, :] * (1 - yy) + bot[None, :] * yy
        bg = np.broadcast_to(bg[:, None, :], (H, W, 3)).copy()
        dz = np.where(hit, depth, 200.0)
        fog = 1 - np.exp(-fog_k * np.clip(dz - 6, 0, None))
        color = np.where(hit[..., None], color * (1 - fog[..., None]) + fog_col * fog[..., None], bg)

        spots = [l for l in lights if l[0] == "spot"]
        if lit and spots:
            px, py = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
            dx = (px / W - 0.5) * 2 * aspect / f
            dy = (0.5 - py / H) * 2 / f
            rays = fwd[None, None, :] + dx[..., None] * right[None, None, :] + dy[..., None] * up[None, None, :]
            rays /= np.linalg.norm(rays, axis=2, keepdims=True)
            tmax = np.minimum(np.where(hit, depth, 80.0), 80.0)
            steps = 40
            for _, lp, d, angle, rng_l, bright, colour in spots:
                shaft = np.zeros((H, W))
                for s in range(steps):
                    t = tmax * (s + 0.5) / steps
                    p = cam[None, None, :] + rays * t[..., None]
                    vec = p - lp[None, None, :]
                    dist = np.linalg.norm(vec, axis=2) + 1e-9
                    cone = cone_of(vec / dist[..., None], d, angle)
                    att = np.clip(1 - dist / rng_l, 0, 1) ** 2
                    shaft += cone * att * (tmax / steps)
                color += colour[None, None, :] * shaft[..., None] * 0.0025 * bright

        lum = np.clip(color - 1.0, 0, None)
        glow = lum + emis * 0.08
        g8 = np.clip(glow / 4.0, 0, 1)
        img = Image.fromarray((g8 * 255).astype(np.uint8))
        b1 = np.asarray(img.filter(ImageFilter.GaussianBlur(6))).astype(float) / 255 * 4.0
        b2 = np.asarray(img.filter(ImageFilter.GaussianBlur(22))).astype(float) / 255 * 4.0
        color = color + b1 * 0.55 + b2 * 0.45
        exposure = 1.6 if lit else 1.0
        mapped = 1 - np.exp(-color * exposure)
        return Image.fromarray((lin_to_srgb(mapped) * 255).astype(np.uint8))

    W, H = tile
    tiles = []
    for kit, lit, cam, target, fov, label in frames:
        im = scene(kit, lit, W, H, cam, target, fov)
        d = ImageDraw.Draw(im)
        if letterbox > 0:
            bar = int(round(H * letterbox))
            d.rectangle([0, 0, W, bar], fill=(0, 0, 0))
            d.rectangle([0, H - bar, W, H], fill=(0, 0, 0))
        if labels:
            try:
                font = ImageFont.truetype("DejaVuSans-Bold.ttf", 26)
            except Exception:
                font = ImageFont.load_default()
            d.rectangle([0, H - 46, W, H], fill=(11, 10, 8))
            d.text((18, H - 40), label, fill=(255, 176, 66), font=font)
        tiles.append(im)
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGB", (W * cols, H * rows), (11, 10, 8))
    for i, im in enumerate(tiles):
        sheet.paste(im, ((i % cols) * W, (i // cols) * H))
    sheet.save(path)
    if labels:
        print("rendered", path)
