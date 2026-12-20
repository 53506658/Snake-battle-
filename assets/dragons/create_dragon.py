import json, struct, math
from pathlib import Path

OUT = Path("assets/dragons/snake_dragon.glb")
OUT.parent.mkdir(parents=True, exist_ok=True)

materials = [
    ("Dragon Purple", [0.38, 0.12, 0.78, 1]),
    ("Dragon Light",  [0.67, 0.30, 0.95, 1]),
    ("Belly Gold",    [1.00, 0.68, 0.20, 1]),
    ("Eye White",     [1.00, 1.00, 1.00, 1]),
    ("Eye Black",     [0.025, 0.015, 0.04, 1]),
    ("Horn Gold",     [1.00, 0.78, 0.28, 1]),
    ("Mouth",         [0.16, 0.025, 0.08, 1]),
]

meshes, nodes, binary = [], [], bytearray()

def add_shape(name, vertices, indices, material):
    global binary

    while len(binary) % 4:
        binary.append(0)

    pos_offset = len(binary)
    for v in vertices:
        binary.extend(struct.pack("<3f", *v))

    pos_length = len(binary) - pos_offset

    normals = []
    for x, y, z in vertices:
        length = math.sqrt(x*x + y*y + z*z) or 1
        normals.append((x/length, y/length, z/length))

    while len(binary) % 4:
        binary.append(0)

    normal_offset = len(binary)
    for n in normals:
        binary.extend(struct.pack("<3f", *n))

    normal_length = len(binary) - normal_offset

    while len(binary) % 4:
        binary.append(0)

    index_offset = len(binary)
    for i in indices:
        binary.extend(struct.pack("<I", i))

    index_length = len(binary) - index_offset

    minimum = [min(v[i] for v in vertices) for i in range(3)]
    maximum = [max(v[i] for v in vertices) for i in range(3)]

    accessors = [
        {"bufferView": len(views), "componentType": 5126,
         "count": len(vertices), "type": "VEC3",
         "min": minimum, "max": maximum},
        {"bufferView": len(views)+1, "componentType": 5126,
         "count": len(vertices), "type": "VEC3"},
        {"bufferView": len(views)+2, "componentType": 5125,
         "count": len(indices), "type": "SCALAR"}
    ]

    views.extend([
        {"buffer": 0, "byteOffset": pos_offset,
         "byteLength": pos_length, "target": 34962},
        {"buffer": 0, "byteOffset": normal_offset,
         "byteLength": normal_length, "target": 34962},
        {"buffer": 0, "byteOffset": index_offset,
         "byteLength": index_length, "target": 34963}
    ])

    mesh_index = len(meshes)
    meshes.append({
        "name": name,
        "primitives": [{
            "attributes": {"POSITION": len(accessors_all),
                           "NORMAL": len(accessors_all)+1},
            "indices": len(accessors_all)+2,
            "material": material
        }]
    })
    accessors_all.extend(accessors)

    nodes.append({"name": name, "mesh": mesh_index})

def sphere(name, center, scale, material, rings=12, sides=16):
    cx, cy, cz = center
    sx, sy, sz = scale
    vertices, indices = [], []

    for r in range(rings+1):
        phi = math.pi*r/rings
        for s in range(sides):
            theta = 2*math.pi*s/sides
            x = math.sin(phi)*math.cos(theta)
            y = math.cos(phi)
            z = math.sin(phi)*math.sin(theta)
            vertices.append((
                cx + x*sx,
                cy + y*sy,
                cz + z*sz
            ))

    for r in range(rings):
        for s in range(sides):
            a = r*sides+s
            b = r*sides+(s+1)%sides
            c = (r+1)*sides+s
            d = (r+1)*sides+(s+1)%sides
            indices.extend([a,c,b,b,c,d])

    add_shape(name, vertices, indices, material)

def cone(name, base, radius, height, material, sides=12):
    x, y, z = base
    vertices = [(x, y, z)]
    vertices += [
        (x+radius*math.cos(2*math.pi*i/sides),
         y,
         z+radius*math.sin(2*math.pi*i/sides))
        for i in range(sides)
    ]
    vertices.append((x, y+height, z))
    tip = len(vertices)-1
    indices = []

    for i in range(sides):
        j = (i+1)%sides
        indices.extend([0, j+1, i+1])
        indices.extend([i+1, j+1, tip])

    add_shape(name, vertices, indices, material)

views, accessors_all = [], []

# الرأس الكبير
sphere("Dragon_Head", (0, 0.95, -1.15), (0.82, 0.68, 0.82), 0)
sphere("Dragon_Snout", (0, 0.63, -1.82), (0.57, 0.35, 0.48), 1)
sphere("Dragon_Mouth", (0, 0.43, -1.91), (0.43, 0.09, 0.35), 6)

# العينان والبؤبؤان
for side, label in [(-1, "Left"), (1, "Right")]:
    sphere(label+"_Eye", (side*0.49, 1.16, -1.67),
           (0.23, 0.25, 0.16), 3)
    sphere(label+"_Pupil", (side*0.49, 1.16, -1.805),
           (0.105, 0.15, 0.07), 4)

# قرنا التنين
for side, label in [(-1, "Left"), (1, "Right")]:
    cone(label+"_Horn", (side*0.43, 1.43, -0.91),
         0.17, 0.48, 5)

# فتحات الأنف
for side, label in [(-1, "Left"), (1, "Right")]:
    sphere(label+"_Nostril", (side*0.25, 0.76, -2.22),
           (0.065, 0.045, 0.045), 4, 8, 10)

# 14 مقطعاً مستقلاً للجسم
for i in range(14):
    z = -0.05 + i*0.43
    radius = 0.48 - max(0, i-9)*0.025
    sphere(
        f"Body_Segment_{i+1:02d}",
        (0, 0.48, z),
        (radius, radius*0.91, radius),
        0 if i % 3 else 1
    )

# ذيل متدرج
for i in range(5):
    z = 6.05 + i*0.32
    radius = 0.40 - i*0.065
    sphere(
        f"Tail_Segment_{i+1:02d}",
        (0, 0.43-i*0.035, z),
        (radius, radius*0.9, radius),
        0
    )

cone("Tail_Tip", (0, 0.25, 7.55), 0.19, 0.58, 1)

# تعريف GLB
gltf = {
    "asset": {"version": "2.0", "generator": "Snake Dragon Procedural Builder"},
    "scene": 0,
    "scenes": [{"nodes": list(range(len(nodes)))}],
    "nodes": nodes,
    "meshes": meshes,
    "materials": [
        {
            "name": name,
            "pbrMetallicRoughness": {
                "baseColorFactor": color,
                "metallicFactor": 0.0,
                "roughnessFactor": 0.75
            },
            "doubleSided": True
        }
        for name, color in materials
    ],
    "accessors": accessors_all,
    "bufferViews": views,
    "buffers": [{"byteLength": len(binary)}]
}

json_bytes = json.dumps(gltf, separators=(",", ":")).encode()
while len(json_bytes) % 4:
    json_bytes += b" "

while len(binary) % 4:
    binary.append(0)

total = 12 + 8 + len(json_bytes) + 8 + len(binary)

with OUT.open("wb") as f:
    f.write(struct.pack("<4sII", b"glTF", 2, total))
    f.write(struct.pack("<I4s", len(json_bytes), b"JSON"))
    f.write(json_bytes)
    f.write(struct.pack("<I4s", len(binary), b"BIN\0"))
    f.write(binary)

print("CREATED:", OUT)
print("Body segments: 14")
print("Tail segments: 5")
print("Total objects:", len(nodes))
print("Size:", OUT.stat().st_size, "bytes")
