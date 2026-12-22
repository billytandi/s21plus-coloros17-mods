import json, os, sys

# Usage: python patch_60fps_cfg.py [work_dir]
# Expected layout: <work_dir>/orig/{camera_unit_feature_config.protobuf,camera_unit_config}
# Output:          <work_dir>/cfgpatch/patch_{camera_unit_feature_config.protobuf,camera_unit_config}
base = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("CAMERA_WORK_DIR", "work/video_4k60")
orig_pb = os.path.join(base, "orig", "camera_unit_feature_config.protobuf")
orig_js = os.path.join(base, "orig", "camera_unit_config")
out_pb  = os.path.join(base, "cfgpatch", "patch_camera_unit_feature_config.protobuf")
out_js  = os.path.join(base, "cfgpatch", "patch_camera_unit_config")
os.makedirs(os.path.dirname(out_pb), exist_ok=True)

KEYS = [
    "com.oplus.feature.video.4k.60fps.support",
    "com.oplus.feature.video.1080p.60fps.support",
]

def enc_varint(v):
    out = bytearray()
    while True:
        b = v & 0x7F
        v >>= 7
        if v:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)

def enc_vi(f, v): return enc_varint((f << 3) | 0) + enc_varint(v)
def enc_ld(f, payload): return enc_varint((f << 3) | 2) + enc_varint(len(payload)) + payload

def read_varint(b, i):
    r = s = 0
    while True:
        c = b[i]; i += 1
        r |= (c & 0x7F) << s
        if not (c & 0x80): return r, i
        s += 7

def split_fields(b):
    i = 0; out = []
    while i < len(b):
        st = i
        key, i = read_varint(b, i)
        f, w = key >> 3, key & 7
        if w == 0: v, i = read_varint(b, i)
        elif w == 2:
            ln, i = read_varint(b, i); v = b[i:i+ln]; i += ln
        elif w == 5: v = b[i:i+4]; i += 4
        elif w == 1: v = b[i:i+8]; i += 8
        else: raise ValueError(f"bad wire {w}")
        out.append({"f": f, "w": w, "v": v, "raw": b[st:i]})
    return out

# --- 1. Patch protobuf ---
raw = open(orig_pb, "rb").read()
top = split_fields(raw)
pool = [x["v"].decode("utf-8") for x in top if x["f"] == 1 and x["w"] == 2]
for k in KEYS:
    assert k not in pool, f"Key already in orig protobuf: {k}"

name_idx = pool.index("com.oplus.configure.video.fps")
empty_idx = pool.index("")
true_idx = pool.index("true")
bool_idx = pool.index("boolean")
rear_main_idx = pool.index("rear_main")

new_feats = []
for offset, k in enumerate(KEYS):
    k_idx = len(pool) + offset
    feat = (enc_vi(1, name_idx) + enc_vi(2, k_idx) + enc_vi(3, empty_idx) +
            enc_vi(4, true_idx) + enc_vi(5, empty_idx) + enc_vi(6, bool_idx))
    new_feats.append(enc_ld(1, feat))

last_str_field = [z for z in top if z["f"] == 1 and z["w"] == 2][-1]
new_top = []
added_feat = False
for x in top:
    if x["f"] == 2 and x["w"] == 2:
        new_cft = []
        for e in split_fields(x["v"]):
            if e["f"] != 1 or e["w"] != 2:
                new_cft.append(e["raw"]); continue
            ent = split_fields(e["v"])
            mode = next((y["v"].decode() for y in ent if y["f"] == 1 and y["w"] == 2), None)
            mft_raw = next((y["v"] for y in ent if y["f"] == 2 and y["w"] == 2), None)
            if mode != "video_mode":
                new_cft.append(e["raw"]); continue
            new_mft = []
            for me in split_fields(mft_raw):
                if me["f"] != 1 or me["w"] != 2:
                    new_mft.append(me["raw"]); continue
                ment = split_fields(me["v"])
                ctype = next((y["v"] for y in ment if y["f"] == 1 and y["w"] == 0), None)
                if ctype != rear_main_idx:
                    new_mft.append(me["raw"]); continue
                new_ent = bytearray()
                for y in ment:
                    if y["f"] == 2 and y["w"] == 2:
                        ct_bytes = bytearray(y["v"])
                        for nf in new_feats: ct_bytes += nf
                        new_ent += enc_ld(2, bytes(ct_bytes))
                    else:
                        new_ent += y["raw"]
                new_mft.append(enc_ld(1, bytes(new_ent)))
                added_feat = True
            new_cft.append(enc_ld(1, enc_ld(1, mode.encode()) + enc_ld(2, b"".join(new_mft))))
        new_top.append(enc_ld(2, b"".join(new_cft)))
    else:
        new_top.append(x["raw"])
        if x is last_str_field:
            for k in KEYS:
                new_top.append(enc_ld(1, k.encode("utf-8")))

assert added_feat, "rear_main video_mode not found"
pb_out = b"".join(new_top)
open(out_pb, "wb").write(pb_out)

# Verify protobuf
v_pool = [x["v"].decode("utf-8") for x in split_fields(pb_out) if x["f"] == 1 and x["w"] == 2]
for k in KEYS:
    assert k in v_pool
print(f"PROTOBUF OK: {len(raw)} -> {len(pb_out)} B (pool={len(v_pool)})")

# --- 2. Patch camera_unit_config JSON ---
js_txt = open(orig_js, "r", encoding="utf-8").read()
pos = js_txt.find('"vendor_tag_type_values"')
assert pos != -1, "vendor_tag_type_values not found"
brace = js_txt.find("{", pos)
assert brace != -1
insert = "".join(f'\n    "{k}":"1",' for k in KEYS)
js_out = js_txt[:brace+1] + insert + js_txt[brace+1:]
parsed = json.loads(js_out)
for k in KEYS:
    assert parsed["vendor_tag_type_values"][k] == "1"
open(out_js, "w", encoding="utf-8", newline="\n").write(js_out)
print(f"JSON OK: {len(js_txt)} -> {len(js_out)} B")
