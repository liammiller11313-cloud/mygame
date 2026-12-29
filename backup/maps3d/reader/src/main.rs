//! mapread: a Roblox model file in, a plain list of everything in it that has a shape out.
//!
//!   mapread <file.rbxm|.rbxmx|.rbxl|.rbxlx> <out.json> [--map Zombieville] [--no-geometry]
//!   mapread <file> --names                      what the file holds, two levels deep
//!
//! The file comes from outside and is only read: nothing in it is run, no id in it is fetched, no name in it
//! becomes a path. The work is done in a second process with a ceiling on memory and time, so that a broken
//! or a wicked file ends in one plain line and not in a dead machine. If the shapes INSIDE the file (unions,
//! hulls) are what breaks it, it is read a second time without them.
use rbx_dom_weak::{types::*, Instance, WeakDom};
use serde_json::{json, Map, Value};
use std::collections::{BTreeMap, HashMap};
use std::io::{Cursor, Read};

const MAX_FILE: u64 = 700 << 20;
const MEMORY: u64 = 9 << 30;
const SECONDS: u64 = 400;
/// how deep unions inside unions are followed
const DEEP: u32 = 5;

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a.len() < 2 {
        eprintln!("mapread <file> <out.json> [--map Name] [--no-geometry]  |  mapread <file> --names");
        std::process::exit(2);
    }
    if a.iter().any(|x| x == "--inner") {
        let _ = rlimit::setrlimit(rlimit::Resource::AS, MEMORY, MEMORY);
        let _ = rlimit::setrlimit(rlimit::Resource::CPU, SECONDS, SECONDS + 5);
        std::panic::set_hook(Box::new(|p| {
            let s = p.payload().downcast_ref::<String>().cloned().or(p.payload().downcast_ref::<&str>().map(|s| s.to_string()));
            eprintln!("WHY {}", clean(&s.unwrap_or_default(), 300));
        }));
        // a deep tree and deep unions want a deep stack
        let r = std::thread::Builder::new().stack_size(512 << 20).spawn(move || work(&a)).unwrap().join();
        match r {
            Ok(Ok(())) => std::process::exit(0),
            Ok(Err(e)) => { eprintln!("WHY {}", clean(&e, 400)); std::process::exit(3) }
            Err(_) => std::process::exit(4),
        }
    }
    let me = std::env::current_exe().unwrap();
    let go = |more: &[&str]| std::process::Command::new(&me).args(&a).args(more).arg("--inner").output().unwrap();
    let show = |o: &std::process::Output| {
        print!("{}", String::from_utf8_lossy(&o.stdout));
        eprint!("{}", String::from_utf8_lossy(&o.stderr));
    };
    let o = go(&[]);
    if o.status.success() { show(&o); return }
    if o.status.code() != Some(3) && !a.iter().any(|x| x == "--no-geometry" || x == "--names") {
        // it died (memory, time or a panic) and did not say "this is no Roblox file": once more without the shapes
        let p = go(&["--no-geometry"]);
        if p.status.success() {
            show(&p);
            println!("NOTE the shapes stored in this file could not be read; unions and mesh parts are plain blocks");
            return;
        }
    }
    let t = String::from_utf8_lossy(&o.stderr).to_string();
    let why = t.lines().rev().find(|l| l.starts_with("WHY ")).map(|l| l[4..].to_string()).unwrap_or("it needs too much memory or time".into());
    println!("BAD {}: {}", clean(&a[0], 200), why);
    std::process::exit(1);
}

/// text that came out of the file, made safe to print
fn clean(s: &str, n: usize) -> String {
    s.chars().map(|c| if c.is_control() { ' ' } else { c }).take(n).collect()
}
fn squash(s: &str) -> String { s.chars().filter(|c| c.is_alphanumeric()).collect::<String>().to_lowercase() }

// ---------------------------------------------------------------- opening

fn open(bytes: &[u8]) -> Result<(WeakDom, &'static str, Vec<String>), String> {
    let head = &bytes[..bytes.len().min(600)];
    if head.starts_with(b"<roblox!") {
        let kinds = &bytes[..];
        if bytes.len() < 32 { return Err("the file ends before it begins (is it complete?)".into()) }
        let n = |i: usize| u32::from_le_bytes(kinds[i..i + 4].try_into().unwrap());
        if n(16) > 20_000 || n(20) > 8_000_000 { return Err("its first line says it holds more than any map can (broken file)".into()) }
        // the last chunk of every good file is END: without it the upload or the save stopped half way
        let first = match quiet(|| rbx_binary::from_reader(bytes)) {
            Ok(Ok(d)) => return Ok((d, "binary", vec![])),
            Ok(Err(e)) => e.to_string(),
            Err(e) => e,
        };
        // Something in it is newer than this reader. Keep only what a map needs to be drawn and try again.
        match slim(bytes).and_then(|(b, dropped)| match quiet(|| rbx_binary::from_reader(&b[..])) {
            Ok(Ok(d)) => Ok((d, dropped)),
            Ok(Err(e)) => Err(e.to_string()),
            Err(e) => Err(e),
        }) {
            Ok((d, dropped)) => Ok((d, "binary", vec![format!("read without {dropped} properties it did not need, because one could not be read: {first}")])),
            Err(second) => Err(if second.contains("ends too early") { second } else { first }),
        }
    } else {
        let t = String::from_utf8_lossy(head);
        let t = t.trim_start_matches('\u{feff}').trim_start();
        if t.starts_with("<roblox") || (t.starts_with("<?xml") && t.contains("<roblox")) {
            let o = rbx_xml::DecodeOptions::new().property_behavior(rbx_xml::DecodePropertyBehavior::ReadUnknown);
            match quiet(|| rbx_xml::from_reader(bytes, o)) {
                Ok(Ok(d)) => Ok((d, "xml", vec![])),
                Ok(Err(e)) => { let e = e.to_string(); Err(if e.contains("end of stream") { "the file ends too early: it is not complete, please save it again".into() } else { e }) }
                Err(e) => Err(e),
            }
        } else {
            Err("this is no Roblox model file (it should begin with <roblox)".into())
        }
    }
}
fn quiet<T>(f: impl FnOnce() -> T) -> Result<T, String> {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(f)).map_err(|p| {
        p.downcast_ref::<String>().cloned().or(p.downcast_ref::<&str>().map(|s| s.to_string())).unwrap_or("it cannot be read".into())
    })
}
/// the binary file again, with only those property chunks a map is drawn from
fn slim(b: &[u8]) -> Result<(Vec<u8>, usize), String> {
    const NEED: &[&str] = &["Name", "CFrame", "size", "Size", "Color3uint8", "Color", "BrickColor", "Material", "shape", "Shape", "Transparency",
        "Reflectance", "MeshType", "MeshId", "MeshID", "MeshContent", "TextureContent", "ColorMapContent", "TextureId", "TextureID", "Texture", "Face", "Scale", "Offset", "VertexColor", "InitialSize",
        "PhysicalConfigData", "PhysicsData", "MeshData", "MeshData2", "ChildData", "ChildData2", "AssetId", "Color3", "StudsPerTileU", "StudsPerTileV", "TopSurface",
        "BottomSurface", "LeftSurface", "RightSurface", "FrontSurface", "BackSurface", "MaterialVariantSerialized", "Tags", "Range", "Brightness", "UsePartColor", "Enabled", "Angle", "Anchored", "CanCollide"];
    let mut out = b[..32].to_vec();
    let (mut i, mut dropped, mut ended) = (32usize, 0usize, false);
    while i + 16 <= b.len() {
        let n = |k: usize| u32::from_le_bytes(b[k..k + 4].try_into().unwrap()) as usize;
        let (small, full) = (n(i + 4), n(i + 8));
        let len = if small == 0 { full } else { small };
        let end = i.checked_add(16 + len).filter(|&e| e <= b.len()).ok_or("the file ends too early: it is not complete, please save it again")?;
        let raw = &b[i + 16..end];
        let mut keep = true;
        if &b[i..i + 4] == b"PROP" {
            if full > 1 << 30 { return Err("a piece of it says it is bigger than a gigabyte (broken file)".into()) }
            // (a damaged piece reads as empty here and is left out: it costs one property, not the map)
            let data = if small == 0 { raw.to_vec() } else if raw.starts_with(&[0x28, 0xb5, 0x2f, 0xfd]) {
                zstd::bulk::decompress(raw, full).unwrap_or_default()
            } else { lz4_flex::block::decompress(raw, full).unwrap_or_default() };
            let l = if data.len() >= 8 { u32::from_le_bytes(data[4..8].try_into().unwrap()) as usize } else { 0 };
            let name = data.get(8..8 + l).map(|s| String::from_utf8_lossy(s).to_string()).unwrap_or_default();
            keep = NEED.contains(&name.as_str());
        }
        if &b[i..i + 4] == b"END\0" { ended = true }
        if keep { out.extend_from_slice(&b[i..end]) } else { dropped += 1 }
        i = end;
        if ended { break }
    }
    if !ended { return Err("the file ends too early: it is not complete, please save it again".into()) }
    Ok((out, dropped))
}

// ---------------------------------------------------------------- small readers

struct Ctx {
    db: &'static rbx_reflection_database_types::Db,
    materials: HashMap<u32, String>,
    geoms: Vec<Value>,
    seen: HashMap<Vec<u8>, Option<usize>>,
    geometry: bool,
    notes: BTreeMap<String, usize>,
}
/// the name of the database's type is private to its crate's dependency; this keeps it in one place
mod rbx_reflection_database_types { pub type Db = rbx_reflection::ReflectionDatabase<'static>; }

impl Ctx {
    fn new(geometry: bool) -> Self {
        let db = rbx_reflection_database::get_bundled();
        let materials = db.enums.get("Material").map(|e| e.items.iter().map(|(k, v)| (*v, k.to_string())).collect()).unwrap_or_default();
        Ctx { db, materials, geoms: vec![], seen: HashMap::new(), geometry, notes: BTreeMap::new() }
    }
    fn note(&mut self, s: impl Into<String>) { *self.notes.entry(s.into()).or_default() += 1 }
    fn is(&self, i: &Instance, class: &str) -> bool {
        let mut c = Some(i.class.as_str());
        while let Some(k) = c { if k == class { return true } c = self.db.classes.get(k).and_then(|d| d.superclass) }
        false
    }
    fn prop<'a>(&self, i: &'a Instance, names: &[&str]) -> Option<&'a Variant> where 'static: 'a {
        for n in names { if let Some(v) = i.properties.get(&(*n).into()) { return Some(v) } }
        // a file leaves out what nobody changed; the default is in the database
        let mut c = Some(i.class.as_str());
        while let Some(k) = c {
            let d = self.db.classes.get(k)?;
            for n in names { if let Some(v) = d.default_properties.get(*n) { return Some(v) } }
            c = d.superclass;
        }
        None
    }
    fn num(&self, i: &Instance, n: &[&str]) -> Option<f64> {
        Some(match self.prop(i, n)? { Variant::Float32(x) => *x as f64, Variant::Float64(x) => *x, Variant::Int32(x) => *x as f64, Variant::Int64(x) => *x as f64,
            Variant::Enum(e) => e.to_u32() as f64, Variant::EnumItem(e) => e.value as f64, _ => return None }).filter(|x| x.is_finite())
    }
    fn yes(&self, i: &Instance, n: &[&str]) -> Option<bool> { if let Some(Variant::Bool(b)) = self.prop(i, n) { Some(*b) } else { None } }
    fn vec(&self, i: &Instance, n: &[&str]) -> Option<[f32; 3]> { if let Some(Variant::Vector3(v)) = self.prop(i, n) { fin([v.x, v.y, v.z]) } else { None } }
    fn text(&self, i: &Instance, n: &[&str]) -> Option<String> {
        let s = match self.prop(i, n)? { Variant::String(s) => s.clone(), Variant::ContentId(c) => c.as_str().to_string(),
            Variant::Content(c) => c.as_uri().unwrap_or("").to_string(), _ => return None };
        let s = clean(&s, 400);
        if s.is_empty() { None } else { Some(s) }
    }
    fn color(&self, i: &Instance, n: &[&str]) -> Option<[u8; 3]> {
        Some(match self.prop(i, n)? { Variant::Color3uint8(c) => [c.r, c.g, c.b],
            Variant::Color3(c) => { let f = |x: f32| (x.clamp(0., 1.) * 255.).round() as u8; [f(c.r), f(c.g), f(c.b)] }
            Variant::BrickColor(b) => { let c = b.to_color3uint8(); [c.r, c.g, c.b] } _ => return None })
    }
    fn bytes<'a>(&self, i: &'a Instance, n: &str) -> Option<&'a [u8]> {
        let b = match i.properties.get(&n.into())? { Variant::SharedString(s) => s.data(), Variant::BinaryString(b) => b.as_ref(), Variant::NetAssetRef(s) => s.data(), _ => return None };
        if b.is_empty() { None } else { Some(b) }
    }
}
fn fin(v: [f32; 3]) -> Option<[f32; 3]> { if v.iter().all(|x| x.is_finite()) { Some(v) } else { None } }
fn r4(x: f32) -> Value { json!((x as f64 * 1e4).round() / 1e4) }
fn say(v: &Variant) -> Value {
    match v { Variant::Bool(b) => json!(b), Variant::String(s) => json!(clean(s, 200)), Variant::BinaryString(s) => json!(clean(&String::from_utf8_lossy(s.as_ref()), 200)),
        Variant::Float32(x) => json!(x), Variant::Float64(x) => json!(x), Variant::Int32(x) => json!(x), Variant::Int64(x) => json!(x),
        Variant::Vector3(v) => json!([v.x, v.y, v.z]), Variant::Color3(c) => json!([c.r, c.g, c.b]), Variant::BrickColor(c) => json!(c.to_string()), o => json!(format!("{:?}", o.ty())) }
}

// ---------------------------------------------------------------- shapes that are in the file

type Tri = (Vec<[f32; 3]>, Vec<[u32; 3]>);
/// the same with a color for every point, where the file has one
type Paint = (Tri, Vec<[u8; 4]>);
fn sane(t: Tri) -> Option<Tri> {
    let n = t.0.len() as u32;
    if n < 3 || t.1.is_empty() || n > 2_000_000 || t.0.iter().any(|v| !v.iter().all(|x| x.is_finite() && x.abs() < 1e6)) { return None }
    let f: Vec<_> = t.1.into_iter().filter(|f| f.iter().all(|&i| i < n) && f[0] != f[1] && f[1] != f[2] && f[0] != f[2]).collect();
    if f.is_empty() { None } else { Some((t.0, f)) }
}
/// the picture of a union, as Studio stores it for one that was never published
fn graphics(b: &[u8]) -> Result<Paint, String> {
    use rbx_mesh::union_graphics::UnionGraphics as U;
    let two = |m: rbx_mesh::union_graphics::Mesh2| (m.vertices.iter().map(|v| v.pos).collect(), m.faces.iter().map(|f| [f[0].0, f[1].0, f[2].0]).collect());
    match rbx_mesh::read_union_graphics_versioned(Cursor::new(b)).map_err(|_| "a form this reader does not know, or broken".to_string())? {
        U::V2(m) => { let c = m.mesh.vertices.iter().map(|v| v.color).collect(); Ok((two(m.mesh), c)) }
        U::V4(m) => {
            // behind the triangles stands a list of where each level of detail begins: only the first one is wanted
            let ends = m._unknown1_list.clone();
            let c = m.mesh.vertices.iter().map(|v| v.color).collect();
            let mut t: Tri = two(m.mesh);
            if ends.len() >= 2 && ends[1] % 3 == 0 && ends[1] > 0 && (ends[1] as usize / 3) <= t.1.len() { t.1.truncate(ends[1] as usize / 3) }
            Ok((t, c))
        }
        U::V5(m) => Ok(((m.positions, m.faces.indices.as_chunks::<3>().0.to_vec()), m.colors)),
        U::CSGK(_) => Err("only the key of a shape that lies at Roblox".into()),
    }
}
/// the solid pieces a mesh part or a union is felt with: coarser than its picture, but they are in every file
fn hulls(b: &[u8]) -> Result<Option<Tri>, String> {
    use rbx_mesh::union_physics::UnionPhysics as U;
    let mut t: Tri = (vec![], vec![]);
    let mut add = |p: &[[f32; 3]], f: Vec<[u32; 3]>| { let o = t.0.len() as u32; t.0.extend_from_slice(p); t.1.extend(f.into_iter().map(|x| [x[0].wrapping_add(o), x[1].wrapping_add(o), x[2].wrapping_add(o)])) };
    let mut old = |m: rbx_mesh::union_physics::Mesh| add(&m.positions, m.faces.iter().map(|f| [f[0].0, f[1].0, f[2].0]).collect());
    match rbx_mesh::read_union_physics_versioned(Cursor::new(b)).map_err(|_| "a form this reader does not know, or broken".to_string())? {
        U::Block(_) => return Ok(None),
        U::V3(m) => m.meshes.into_iter().for_each(&mut old),
        U::V5(m) => m.meshes.into_iter().for_each(&mut old),
        U::V6(m) => old(m.mesh),
        U::V7(m) => m.meshes.into_iter().for_each(&mut old),
        U::V8(m) => for h in m.mesh.hulls.iter_hulls() { add(h.positions, h.faces.to_vec()) },
        U::CSGK(_) => return Err("only the key of a shape that lies at Roblox".into()),
    }
    Ok(Some(t))
}
impl Ctx {
    fn geom(&mut self, kind: &str, b: &[u8]) -> Option<usize> {
        if !self.geometry { return None }
        let mut key = SharedString::new(b.to_vec()).hash().as_bytes().to_vec();
        key.extend(kind.as_bytes());
        if let Some(k) = self.seen.get(&key) { return *k }
        // which form it has: the letters and the number at its beginning (a picture's are hidden under a key)
        let key7 = [86u8, 46, 110, 88, 49, 32, 48];
        let head: Vec<u8> = b.iter().take(7).enumerate().map(|(i, x)| if kind == "picture" && !b.starts_with(b"CSG") { x ^ key7[i] } else { *x }).collect();
        let version: String = head.iter().take(6).filter(|c| c.is_ascii_alphanumeric()).map(|c| *c as char).collect::<String>() + " " + &head.get(6).map(|v| v.to_string()).unwrap_or_default();
        let got = quiet(|| if kind == "hulls" { hulls(b).map(|t| t.map(|t| (t, vec![]))) } else { graphics(b).map(Some) });
        let r = match got {
            Ok(Ok(Some((t, paint)))) => match sane(t) {
                Some((v, f)) => {
                    let mut flat = Vec::with_capacity(v.len() * 3);
                    for p in &v { for x in p { flat.push(r4(*x)) } }
                    let mut g = json!({"src": kind, "v": flat, "f": f.concat()});
                    if paint.len() == v.len() { g["c"] = json!(paint.iter().flat_map(|c| [c[0], c[1], c[2]]).collect::<Vec<u8>>()); }
                    self.geoms.push(g);
                    Some(self.geoms.len() - 1)
                }
                None => { self.note(format!("{kind}: empty or impossible shape")); None }
            },
            Ok(Ok(None)) => { self.note(format!("{kind}: a plain block")); None }
            Ok(Err(e)) => { self.note(format!("{kind}: not read ({e}) [{}]", clean(&version, 12))); None }
            Err(_) => { self.note(format!("{kind}: not read (broken) [{}]", clean(&version, 12))); None }
        };
        self.seen.insert(key, r);
        r
    }

    // ---------------------------------------------------------------- one part
    /// everything about one part that can be seen; None for what has no place or no size
    fn part(&mut self, dom: &WeakDom, i: &Instance, deep: u32) -> Option<Map<String, Value>> {
        let cf = match self.prop(i, &["CFrame"]) { Some(Variant::CFrame(c)) => *c, Some(Variant::OptionalCFrame(Some(c))) => *c, _ => return None };
        let size = self.vec(i, &["Size", "size"])?;
        let m = cf.orientation;
        let rot = [m.x.x, m.x.y, m.x.z, m.y.x, m.y.y, m.y.z, m.z.x, m.z.y, m.z.z];
        let pos = [cf.position.x, cf.position.y, cf.position.z];
        if !rot.iter().chain(&pos).all(|x| x.is_finite()) || pos.iter().any(|x| x.abs() > 1e6) || size.iter().any(|x| *x <= 0. || *x > 1e5) { self.note("a part without a real place or size"); return None }
        let mut o = Map::new();
        o.insert("class".into(), json!(clean(&i.class, 60)));
        o.insert("name".into(), json!(clean(&i.name, 120)));
        o.insert("pos".into(), json!(pos.map(r4)));
        o.insert("rot".into(), json!(rot.map(|x| json!((x as f64 * 1e6).round() / 1e6))));
        o.insert("size".into(), json!(size.map(r4)));
        o.insert("color".into(), json!(self.color(i, &["Color", "Color3uint8", "BrickColor"]).unwrap_or([163, 162, 165])));
        let mat = self.num(i, &["Material"]).unwrap_or(256.) as u32;
        o.insert("mat".into(), json!(self.materials.get(&mat).cloned().unwrap_or(format!("Material {mat}"))));
        if let Some(v) = self.text(i, &["MaterialVariantSerialized", "MaterialVariant"]) { o.insert("variant".into(), json!(v)); }
        for (k, n) in [("tr", "Transparency"), ("refl", "Reflectance")] { if let Some(x) = self.num(i, &[n]) { if x != 0. { o.insert(k.into(), json!(x)); } } }
        for (k, n) in [("anchored", "Anchored"), ("collide", "CanCollide")] { if let Some(x) = self.yes(i, &[n]) { o.insert(k.into(), json!(x)); } }
        let shape = match i.class.as_str() {
            "WedgePart" => "Wedge", "CornerWedgePart" => "CornerWedge", "TrussPart" => "Truss",
            c if c == "MeshPart" => "Mesh", c if c == "NegateOperation" => "Negative", _ if self.is(i, "PartOperation") => "Union",
            _ => match self.num(i, &["Shape", "shape"]).unwrap_or(1.) as i32 { 0 => "Ball", 2 => "Cylinder", 3 => "Wedge", 4 => "CornerWedge", _ => "Block" },
        };
        o.insert("shape".into(), json!(shape));
        // the bumps of the old levels
        let mut surf = Map::new();
        for f in ["Top", "Bottom", "Left", "Right", "Front", "Back"] {
            let s = self.num(i, &[&format!("{f}Surface")]).unwrap_or(0.) as i32;
            if let Some(n) = match s { 1 => Some("Glue"), 2 => Some("Weld"), 3 => Some("Studs"), 4 => Some("Inlet"), 5 => Some("Universal"), 6 | 7 | 8 => Some("Hinge"), _ => None } { surf.insert(f.into(), json!(n)); }
        }
        if !surf.is_empty() { o.insert("surf".into(), json!(surf)); }
        if shape == "Mesh" {
            if let Some(t) = self.text(i, &["MeshId", "MeshContent"]) { o.insert("meshid".into(), json!(t)); }
            if let Some(t) = self.text(i, &["TextureID", "TextureContent"]) { o.insert("texid".into(), json!(t)); }
        }
        if let Some(t) = self.text(i, &["AssetId"]) { o.insert("assetid".into(), json!(t)); }
        if let Some(v) = i.properties.get(&"InitialSize".into()) { if let Variant::Vector3(v) = v { o.insert("init".into(), json!([v.x, v.y, v.z])); } }
        if shape == "Mesh" || shape == "Union" {
            if shape == "Union" { o.insert("own".into(), json!(self.yes(i, &["UsePartColor"]).unwrap_or(false))); }
            let mut g = Map::new();
            for k in ["MeshData2", "MeshData"] { if g.is_empty() { if let Some(b) = self.bytes(i, k) { let b = b.to_vec(); if let Some(n) = self.geom("picture", &b) { g.insert("picture".into(), json!(n)); } } } }
            for k in ["PhysicalConfigData", "PhysicsData"] { if !g.contains_key("hulls") { if let Some(b) = self.bytes(i, k) { let b = b.to_vec(); if let Some(n) = self.geom("hulls", &b) { g.insert("hulls".into(), json!(n)); } } } }
            if !g.is_empty() { o.insert("geom".into(), json!(g)); }
            // what the union was made of is a small model file of its own, inside the file
            if self.geometry && deep < DEEP {
                for k in ["ChildData2", "ChildData"] {
                    let Some(b) = self.bytes(i, k) else { continue };
                    let Ok(Ok(d)) = quiet(|| rbx_binary::from_reader(b)) else { self.note("the pieces of a union could not be read"); continue };
                    let kids: Vec<_> = d.descendants().skip(1).filter(|c| self.is(c, "BasePart")).take(400).collect();
                    let inner: Vec<Value> = kids.into_iter().filter_map(|c| self.part(&d, c, deep + 1)).map(Value::Object).collect();
                    if !inner.is_empty() { o.insert("inner".into(), json!(inner)); break }
                }
            }
        }
        let (mut faces, mut lights, mut texts) = (vec![], vec![], vec![]);
        for c in i.children().iter().filter_map(|r| dom.get_by_ref(*r)) {
            if self.is(c, "DataModelMesh") {
                let ty = match c.class.as_str() { "BlockMesh" => "Brick", "CylinderMesh" => "Cylinder", _ => match self.num(c, &["MeshType"]).unwrap_or(5.) as i32 {
                    0 => "Head", 1 => "Torso", 2 => "Wedge", 3 => "Sphere", 4 => "Cylinder", 5 => "FileMesh", 6 => "Brick", 7 => "Prism", 8 => "Pyramid", 9 => "ParallelRamp", 10 => "RightAngleRamp", 11 => "CornerWedge", _ => "FileMesh" } };
                let ty = if c.class.as_str() == "FileMesh" { "FileMesh" } else { ty };
                let mut k = Map::new();
                k.insert("type".into(), json!(ty));
                k.insert("scale".into(), json!(self.vec(c, &["Scale"]).unwrap_or([1.; 3]).map(r4)));
                k.insert("offset".into(), json!(self.vec(c, &["Offset"]).unwrap_or([0.; 3]).map(r4)));
                if let Some(v) = self.vec(c, &["VertexColor"]) { if v != [1.; 3] { k.insert("vcolor".into(), json!(v)); } }
                if let Some(t) = self.text(c, &["MeshId", "MeshContent"]) { k.insert("id".into(), json!(t)); }
                if let Some(t) = self.text(c, &["TextureId", "TextureContent"]) { k.insert("tex".into(), json!(t)); }
                o.insert("mesh".into(), json!(k));
            } else if self.is(c, "Decal") {
                let face = ["Right", "Top", "Back", "Left", "Bottom", "Front"].get(self.num(c, &["Face"]).unwrap_or(5.) as usize).copied().unwrap_or("Front");
                let mut k = Map::new();
                k.insert("kind".into(), json!(clean(&c.class, 40)));
                k.insert("name".into(), json!(clean(&c.name, 80)));
                k.insert("face".into(), json!(face));
                if let Some(t) = self.text(c, &["Texture", "TextureContent", "ColorMapContent"]) { k.insert("id".into(), json!(t)); }
                if let Some(x) = self.num(c, &["Transparency"]) { if x != 0. { k.insert("tr".into(), json!(x)); } }
                if let Some(x) = self.color(c, &["Color3"]) { if x != [255; 3] { k.insert("color".into(), json!(x)); } }
                for (a, b) in [("u", "StudsPerTileU"), ("v", "StudsPerTileV")] { if let Some(x) = self.num(c, &[b]) { k.insert(a.into(), json!(x)); } }
                faces.push(Value::Object(k));
            } else if self.is(c, "SurfaceAppearance") {
                o.insert("appearance".into(), json!(self.text(c, &["ColorMap", "ColorMapContent"])));
            } else if self.is(c, "SurfaceGui") {
                let face = ["Right", "Top", "Back", "Left", "Bottom", "Front"].get(self.num(c, &["Face"]).unwrap_or(5.) as usize).copied().unwrap_or("Front");
                for d in dom.descendants_of(c.referent()).take(200) {
                    if let Some(t) = d.properties.get(&"Text".into()) { if let Variant::String(t) = t { if !t.trim().is_empty() {
                        texts.push(json!({"face": face, "text": clean(t, 80), "color": self.color(d, &["TextColor3"])})) } } }
                }
            }
        }
        // a light may hang in an attachment of the part
        for d in dom.descendants_of(i.referent()).skip(1).take(400) {
            if self.is(d, "Light") {
                let near = d.parent() == i.referent() || dom.get_by_ref(d.parent()).map(|p| p.class.as_str() == "Attachment" && p.parent() == i.referent()).unwrap_or(false);
                if near { lights.push(json!({"kind": clean(&d.class, 40), "color": self.color(d, &["Color"]), "bright": self.num(d, &["Brightness"]), "range": self.num(d, &["Range"]), "angle": self.num(d, &["Angle"]), "on": self.yes(d, &["Enabled"])})) }
            }
        }
        if !faces.is_empty() { o.insert("faces".into(), json!(faces)); }
        if !lights.is_empty() { o.insert("lights".into(), json!(lights)); }
        if !texts.is_empty() { o.insert("texts".into(), json!(texts)); }
        extras(i, &mut o);
        Some(o)
    }
}
fn extras(i: &Instance, o: &mut Map<String, Value>) {
    if let Some(Variant::Attributes(a)) = i.properties.get(&"Attributes".into()) { if !a.is_empty() {
        o.insert("attrs".into(), Value::Object(a.iter().take(60).map(|(k, v)| (clean(k, 100), say(v))).collect())); } }
    if let Some(Variant::Tags(t)) = i.properties.get(&"Tags".into()) { if !t.is_empty() {
        o.insert("tags".into(), json!(t.iter().take(60).map(|s| clean(s, 100)).collect::<Vec<_>>())); } }
}

// ---------------------------------------------------------------- the whole file

fn work(a: &[String]) -> Result<(), String> {
    let f = std::fs::File::open(&a[0]).map_err(|e| format!("cannot open it: {e}"))?;
    if f.metadata().map(|m| m.len()).unwrap_or(0) > MAX_FILE { return Err("bigger than 700 MB: this is not one map".into()) }
    let mut b = vec![];
    f.take(MAX_FILE).read_to_end(&mut b).map_err(|e| e.to_string())?;
    let (dom, format, mut notes) = open(&b)?;
    let mut x = Ctx::new(!a.iter().any(|s| s == "--no-geometry"));
    let count = |x: &Ctx, r: Ref| dom.descendants_of(r).filter(|i| x.is(i, "BasePart")).count();
    if a.iter().any(|s| s == "--names") {
        println!("{} file, {} things in it", format, dom.descendants().count() - 1);
        for r in dom.root().children() {
            let i = dom.get_by_ref(*r).unwrap();
            println!("  {} ({}), {} parts", clean(&i.name, 80), clean(&i.class, 40), count(&x, *r));
            for c in i.children().iter().take(40) { let j = dom.get_by_ref(*c).unwrap(); println!("     {} ({}), {} parts", clean(&j.name, 80), clean(&j.class, 40), count(&x, *c)); }
        }
        return Ok(());
    }
    // which of it: the model that carries the map's name, wherever it lies; else all of the file
    let mut roots: Vec<Ref> = dom.root().children().to_vec();
    if let Some(k) = a.iter().position(|s| s == "--map") {
        let want = squash(a.get(k + 1).map(|s| s.as_str()).unwrap_or(""));
        let best = dom.descendants().skip(1).filter(|i| squash(&i.name) == want && !i.children().is_empty()).map(|i| (count(&x, i.referent()), i.referent())).max_by_key(|p| p.0);
        match best { Some((n, r)) if n > 0 => roots = vec![r], _ => return Err(format!("nothing in it is called {}", clean(&a[k + 1], 60))) }
    }
    let (mut nodes, mut parts, mut classes): (Vec<Value>, Vec<Value>, BTreeMap<String, usize>) = (vec![], vec![], BTreeMap::new());
    let mut sounds = vec![];
    // depth first with a list of its own: a file may nest deeper than any stack
    let mut todo: Vec<(Ref, i64)> = roots.iter().rev().map(|r| (*r, -1)).collect();
    while let Some((r, up)) = todo.pop() {
        let Some(i) = dom.get_by_ref(r) else { continue };
        *classes.entry(clean(&i.class, 60)).or_default() += 1;
        let mut here = up;
        let part = x.is(i, "BasePart") && i.class.as_str() != "Terrain";
        if part { if let Some(mut o) = x.part(&dom, i, 0) { o.insert("up".into(), json!(up)); parts.push(Value::Object(o)); } }
        if i.class.as_str() == "Terrain" || i.class.as_str() == "TerrainRegion" { x.note("Terrain is in the file: it is made of voxels and is not drawn"); }
        if i.class.as_str() == "Sound" { sounds.push(json!({"name": clean(&i.name, 80), "id": x.text(i, &["SoundId", "AudioContent"])})) }
        if !i.children().is_empty() || !part {
            if x.is(i, "Model") || i.class.as_str() == "Folder" || part || !i.children().is_empty() {
                let mut o = Map::new();
                o.insert("name".into(), json!(clean(&i.name, 120))); o.insert("class".into(), json!(clean(&i.class, 60))); o.insert("up".into(), json!(up));
                extras(i, &mut o);
                nodes.push(Value::Object(o));
                here = nodes.len() as i64 - 1;
            }
        }
        for c in i.children().iter().rev() { todo.push((*c, here)) }
    }
    if parts.is_empty() { return Err("there is not one part in it".into()) }
    notes.extend(x.notes.iter().map(|(k, n)| if *n == 1 { k.clone() } else { format!("{k} ({n} times)") }));
    let name = std::path::Path::new(&a[0]).file_name().map(|s| clean(&s.to_string_lossy(), 120));
    println!("OK {}: {} parts, {} models and folders, {} shapes stored in the file", clean(&a[0], 200), parts.len(), nodes.len(), x.geoms.len());
    for n in &notes { println!("NOTE {}", clean(n, 300)) }
    let out = json!({"file": name, "format": format, "bytes": b.len(), "roots": roots.iter().filter_map(|r| dom.get_by_ref(*r)).map(|i| clean(&i.name, 100)).collect::<Vec<_>>(),
        "notes": notes, "classes": classes, "nodes": nodes, "parts": parts, "geoms": x.geoms, "sounds": sounds});
    std::fs::write(&a[1], serde_json::to_vec(&out).unwrap()).map_err(|e| format!("cannot write the list: {e}"))
}
