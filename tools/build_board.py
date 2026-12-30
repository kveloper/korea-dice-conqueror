"""Rebuild with Python, shapely >= 2.1 and pyproj."""
import json
from pathlib import Path
from collections import defaultdict
import shapely as sh
from pyproj import Transformer

base = Path(__file__).resolve().parents[1]
raw = json.loads((base / "gametable.geojson").read_text(encoding="utf8"))["features"]
project = Transformer.from_crs(4326, 5186, always_xy=True)
names = [f["properties"]["NAME"].replace("영얌", "영암") for f in raw]
groups = [f["properties"]["GROUP"] for f in raw]
geo = [sh.transform(sh.geometry.shape(f["geometry"]), project.transform, interleaved=False) for f in raw]
adj = [set() for _ in geo]
tree = sh.STRtree(geo)
def link(i,j):
    adj[i].add(int(j))
    adj[j].add(int(i))

for i, p in enumerate(geo):
    for j in tree.query(p, predicate="dwithin", distance=10):
        if j >= i: continue
        q = geo[j]
        # A shared edge, excluding point contacts. Allow for rounded source coordinates.
        if p.boundary.intersection(q.boundary).length > 50 or p.boundary.intersection(q.buffer(10)).length > 150:
            link(i,j)

sea = []
for a, b in [("제주","해남"),("진도","해남"),("완도","해남"),("남해","하동"),
             ("거제","통영"),("울릉","포항"),("울릉","강릉")]:
    i,j = names.index(a),names.index(b)
    link(i,j)
    sea.append([i,j])

visited = set()
stack = [0]
while stack:
    v = stack.pop()
    if v not in visited:
        visited.add(v)
        stack.extend(adj[v] - visited)
assert len(visited) == len(set(names)) == 328

def point(x,y):
    return [round((x+41271)/1000,2),round((1160069-y)/1000,2)]

tiles = []
dokdo = []
for i, g in enumerate(geo):
    pieces = sorted(g.geoms, key=lambda p:-p.area)
    anchor = sh.maximum_inscribed_circle(pieces[0], tolerance=50).coords[0]
    rings = []
    for k, part in enumerate(pieces):
        # Preserve Dongdo and Seodo separately for a legible minimum screen size.
        if names[i] == "울릉" and part.centroid.x > 610000 and part.area > 10000:
            dokdo.append([[round((x+41271)/1000,4),round((1160069-y)/1000,4)]
                          for x,y in list(part.exterior.coords)[:-1]])
            continue
        if k and part.area < 500000: continue
        # Snap to output precision before simplification, retaining simple rings.
        for simp in sh.get_parts(sh.set_precision(part, 10).simplify(160)):
            ring = [point(x,y) for x,y in list(simp.exterior.coords)[:-1]]
            if len(ring) >= 3 and simp.area >= 10000:
                assert sh.Polygon(ring).is_valid
                rings.append(ring)
    tiles.append(dict(name=names[i], group=groups[i], pos=point(*anchor), near=sorted(adj[i]), rings=rings))
print(len(tiles),sum(map(len,adj))//2, sum(len(t["rings"]) for t in tiles))
assert len(dokdo)==2 and all(sh.Polygon(r).is_valid for r in dokdo)
(base / "board.json").write_text(json.dumps(dict(tiles=tiles, sea=sea, dokdo=dokdo), ensure_ascii=False, separators=(",",":")),encoding="utf8")
