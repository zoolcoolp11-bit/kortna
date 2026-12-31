import json
import struct
import sys

path = sys.argv[1] if len(sys.argv) > 1 else "assets/models/footballer.glb"
data = open(path, "rb").read()
ln = struct.unpack("<I", data[12:16])[0]
j = json.loads(data[20:20 + ln])
print("GLB nodes:", [n.get("name") for n in j.get("nodes", [])][:50])
print("GLB materials:", [m.get("name") for m in j.get("materials", [])])
print("GLB meshes:", [(m.get("name"), len(m.get("primitives", []))) for m in j.get("meshes", [])])
print("GLB animations:", [a.get("name") for a in j.get("animations", [])])
for a in j.get("animations", []):
    print(" anim", a.get("name"), "channels", len(a.get("channels", [])))
for m in j.get("meshes", []):
    for p in m.get("primitives", []):
        print(" prim mat", p.get("material"), "attrs", list(p.get("attributes", {}).keys()))
