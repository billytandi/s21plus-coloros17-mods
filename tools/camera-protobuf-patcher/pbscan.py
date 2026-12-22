import sys, struct

def read_varint(b, i):
    r = 0; s = 0
    while True:
        if i >= len(b): raise ValueError("eof varint")
        c = b[i]; i += 1
        r |= (c & 0x7f) << s
        if not (c & 0x80): return r, i
        s += 7
        if s > 70: raise ValueError("varint too long")

def try_parse(b, depth, maxdepth, out, path):
    """Try parsing bytes as protobuf message; return list of (field, wiretype, value/bytes) or None."""
    i = 0; fields = []
    try:
        while i < len(b):
            tag, i = read_varint(b, i)
            f = tag >> 3; w = tag & 7
            if f == 0 or f > 536870911: return None
            if w == 0:
                v, i = read_varint(b, i)
                fields.append((f, w, v))
            elif w == 1:
                if i + 8 > len(b): return None
                fields.append((f, w, b[i:i+8])); i += 8
            elif w == 2:
                ln, i = read_varint(b, i)
                if ln > len(b) - i: return None
                fields.append((f, w, b[i:i+ln])); i += ln
            elif w == 5:
                if i + 4 > len(b): return None
                fields.append((f, w, b[i:i+4])); i += 4
            else:
                return None
    except Exception:
        return None
    if not fields: return None
    return fields

def is_printable(bs):
    if not bs: return False
    try:
        s = bs.decode('utf-8')
    except Exception:
        return False
    return all(32 <= ord(c) < 127 or c in '\n\t' for c in s)

def dump(b, depth=0, maxdepth=6, path="", out=None):
    if out is None: out = []
    fields = try_parse(b, depth, maxdepth, out, path)
    if fields is None:
        out.append(f"{'  '*depth}<raw {len(b)}b>")
        return out
    for f, w, v in fields:
        if w == 0:
            out.append(f"{'  '*depth}{f}: varint {v}")
        elif w == 5:
            out.append(f"{'  '*depth}{f}: fixed32 {struct.unpack('<I', v)[0]}")
        elif w == 1:
            out.append(f"{'  '*depth}{f}: fixed64 {struct.unpack('<Q', v)[0]}")
        elif w == 2:
            if is_printable(v):
                s = v.decode('utf-8')
                if len(s) <= 160:
                    out.append(f"{'  '*depth}{f}: str {s!r}")
                else:
                    out.append(f"{'  '*depth}{f}: str({len(s)}) {s[:120]!r}...")
            else:
                sub = try_parse(v, depth+1, maxdepth, out, path + f".{f}")
                if sub is not None and depth < maxdepth:
                    out.append(f"{'  '*depth}{f}: msg({len(v)}b)")
                    dump(v, depth+1, maxdepth, path + f".{f}", out)
                else:
                    out.append(f"{'  '*depth}{f}: bytes({len(v)}) {v[:24].hex()}")
    return out

if __name__ == '__main__':
    data = open(sys.argv[1], 'rb').read()
    depth = int(sys.argv[2]) if len(sys.argv) > 2 else 2
    res = dump(data, 0, depth)
    lim = int(sys.argv[3]) if len(sys.argv) > 3 else 60
    print(f"TOTAL LINES: {len(res)}")
    for l in res[:lim]: print(l)
