"""Builds SkyCore/Resources/sky.json from the d3-celestial data (BSD licence, see d3-celestial/LICENSE).

Run after changing the data:  python3 Tools/build_sky.py
Positions are J2000, in degrees.
"""
import json, math, pathlib

HERE = pathlib.Path(__file__).parent
FAINTEST = 5.5
FAINTEST_NAMED = 4.0

# Common names that replace or add to the source's.
STAR_NAMES = {71683: "Rigil Kentaurus", 68702: "Hadar", 59747: "Imai", 62434: "Mimosa", 60718: "Acrux", 61084: "Gacrux"}
# Double stars look brighter together than the source's single component.
MAGNITUDES = {71683: -0.27, 60718: 0.76, 36850: 1.58}
CONSTELLATIONS = {"Cru": "Southern Cross"}
DEEP_NAMES = {"Ptolemy´s Cluster": "Ptolemy’s Cluster", "Triangulum": "Triangulum Galaxy"}
DEEP = [("Pleiades", "Star cluster in Taurus", 56.75, 24.12, 1.6),
        ("Large Magellanic Cloud", "A small galaxy beside ours", 80.89, -69.76, 0.9),
        ("Small Magellanic Cloud", "A small galaxy beside ours", 13.19, -72.83, 2.7),
        ("Omega Centauri", "Ball of millions of stars", 201.70, -47.48, 3.9),
        ("47 Tucanae", "Ball of stars in Tucana", 6.02, -72.08, 4.1),
        ("Carina Nebula", "Vast cloud where stars form", 161.26, -59.87, 3.0),
        ("Orion Nebula", "Cloud where stars form", 83.82, -5.39, 4.0),
        ("Jewel Box", "Star cluster in the Southern Cross", 193.40, -60.36, 4.2),
        ("Andromeda Galaxy", "Our nearest large galaxy", 10.68, 41.27, 3.4)]
KINDS = {"oc": "Star cluster", "gc": "Ball of old stars", "g": "Galaxy", "s": "Galaxy", "sg": "Galaxy", "e": "Galaxy",
         "sd": "Galaxy", "i": "Galaxy", "pn": "Glowing shell from a dying star", "snr": "Remains of an exploded star",
         "bn": "Glowing cloud of gas", "en": "Glowing cloud of gas", "sfr": "Cloud where stars form"}


def features(name):
    return json.loads((HERE / "d3-celestial" / name).read_text())["features"]


def place(point):
    return [round(point[0] % 360, 4), round(point[1], 4)]


def apart(a, b):
    return math.hypot(((a[0] - b[0] + 180) % 360 - 180) * math.cos(math.radians(a[1])), a[1] - b[1])


names = json.loads((HERE / "d3-celestial/starnames.json").read_text())
info = {f["id"]: f for f in features("constellations.json")}
latin = {key: f["properties"]["name"] for key, f in info.items()}
latin.update({"Ser1": "Serpens", "Ser2": "Serpens", "Ser": "Serpens"})

stars, used = [], set()
for f in sorted(features("stars.6.json"), key=lambda f: MAGNITUDES.get(f["id"], f["properties"]["mag"])):
    hip, magnitude = f["id"], MAGNITUDES.get(f["id"], f["properties"]["mag"])
    if magnitude > FAINTEST:
        continue
    ra, dec = place(f["geometry"]["coordinates"])
    entry = names.get(str(hip), {})
    star = dict(ra=ra, dec=dec, mag=magnitude)
    name = STAR_NAMES.get(hip, entry.get("name", ""))
    # Faint stars carry obscure names, and a few names belong to two stars: the brighter one keeps it.
    if name and magnitude <= FAINTEST_NAMED and name not in used:
        used.add(name)
        star["n"] = name
        if entry.get("c") in latin:
            star["c"] = latin[entry["c"]]
    stars.append(star)

lines = {}
for f in features("constellations.lines.json"):
    lines.setdefault(f["id"], []).extend([[place(p) for p in run] for run in f["geometry"]["coordinates"]])
constellations = []
for key, runs in lines.items():
    ra, dec = place(info[key]["geometry"]["coordinates"])
    constellations.append(dict(n=CONSTELLATIONS.get(key, latin[key]), ra=ra, dec=dec, lines=runs))

deep = [dict(zip(("n", "d", "ra", "dec", "mag"), row)) for row in DEEP]
for f in features("messier.json"):
    p, position = f["properties"], place(f["geometry"]["coordinates"])
    if p["alt"] and p["mag"] <= 6.5 and p["type"] in KINDS and all(apart(position, (d["ra"], d["dec"])) > 0.7 for d in deep):
        deep.append(dict(n=DEEP_NAMES.get(p["alt"], p["alt"]), d=KINDS[p["type"]], ra=position[0], dec=position[1], mag=p["mag"]))

out = HERE.parent / "StarStageKit/Sources/SkyCore/Resources/sky.json"
out.write_text(json.dumps(dict(stars=stars, constellations=constellations, deepSky=deep),
                          ensure_ascii=False, separators=(",", ":")))
print(f"{len(stars)} stars, {sum('n' in s for s in stars)} named, {len(constellations)} constellations, "
      f"{len(deep)} deep sky, {out.stat().st_size // 1024} KB")
