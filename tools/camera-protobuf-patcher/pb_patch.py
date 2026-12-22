"""Minimal reversible protobuf patch for camera_unit_feature_config.protobuf.
Adds feature key `com.oplus.feature.video.4k.60fps.support` = true into
FeatureTable.camera_feature_table["video_mode"].camera_type_feature_tables[rear_main].
Preserves all existing bytes/structure; only appends 1 string + 1 Feature.
Usage: python pb_patch.py <orig> <out> [--dry]
"""
import sys
sys.path.insert(0, '.')
from pbscan import read_varint

def enc_varint(n):
    out = bytearray()
    while True:
        b = n & 0x7f; n >>= 7
        if n: out.append(b | 0x80)
        else: out.append(b); break
    return bytes(out)

def enc_ld(field, payload):
    return enc_varint((field << 3) | 2) + enc_varint(len(payload)) + payload

def enc_vi(field, val):
    return enc_varint((field << 3) | 0) + enc_varint(val)

def split_fields(b):
    """Return list of dicts {f,w,val}: val=bytes for w2, int for w0, bytes raw for others."""
    out = []; i = 0
    while i < len(b):
        start = i
        tag, i = read_varint(b, i)
        f = tag >> 3; w = tag & 7
        if w == 0:
            v, i = read_varint(b, i); out.append({'f': f, 'w': w, 'v': v, 'raw': b[start:i]})
        elif w == 2:
            ln, i = read_varint(b, i); v = b[i:i+ln]; i += ln
            out.append({'f': f, 'w': w, 'v': v, 'raw': b[start:i]})
        elif w == 1:
            v = b[i:i+8]; i += 8; out.append({'f': f, 'w': w, 'v': v, 'raw': b[start:i]})
        elif w == 5:
            v = b[i:i+4]; i += 4; out.append({'f': f, 'w': w, 'v': v, 'raw': b[start:i]})
        else:
            raise ValueError(f'unsupported wire {w}')
    return out

def join_fields(fs):
    return b''.join(x['raw'] for x in fs)

def rebuild_with_payload(x, payload):
    """Return new raw bytes for a wire2 field x with new payload."""
    return enc_ld(x['f'], payload)

def patch(data, verbose=True):
    top = split_fields(data)
    pool = [x['v'].decode('utf-8') for x in top if x['f'] == 1 and x['w'] == 2]
    new_key = 'com.oplus.feature.video.4k.60fps.support'
    if new_key in pool:
        raise SystemExit('already present')
    name_idx = pool.index('com.oplus.configure.video.fps')
    key_idx = len(pool)  # appended at end
    empty_idx = pool.index('')
    true_idx = pool.index('true')
    bool_idx = pool.index('boolean')
    rear_main_idx = pool.index('rear_main')
    if verbose: print('indices: name', name_idx, 'key', key_idx, 'empty', empty_idx, 'true', true_idx, 'bool', bool_idx, 'rear_main', rear_main_idx)
    # sanity: template from eis.support
    feature = enc_vi(1, name_idx) + enc_vi(2, key_idx) + enc_vi(3, empty_idx) + enc_vi(4, true_idx) + enc_vi(5, empty_idx) + enc_vi(6, bool_idx)

    new_top = []
    added_str = False
    added_feat = False
    for x in top:
        if x['f'] == 1 and x['w'] == 2 and x['v'].decode('utf-8', 'replace') in ('com.oplus.feature.video.4k.60fps.support',):
            raise SystemExit('unexpected')
        if x['f'] == 2 and x['w'] == 2:
            # camera_feature_table
            cft = split_fields(x['v'])
            new_cft = []
            for e in cft:
                if e['f'] != 1 or e['w'] != 2:
                    new_cft.append(e['raw']); continue
                ent = split_fields(e['v'])
                mode = None; mft_raw = None
                for y in ent:
                    if y['f'] == 1 and y['w'] == 2: mode = y['v'].decode()
                    elif y['f'] == 2 and y['w'] == 2: mft_raw = y['v']
                if mode != 'video_mode':
                    new_cft.append(e['raw']); continue
                mft = split_fields(mft_raw)
                new_mft = []
                for me in mft:
                    if me['f'] != 1 or me['w'] != 2:
                        new_mft.append(me['raw']); continue
                    ment = split_fields(me['v'])
                    ctype = None; ctft_raw = None
                    for y in ment:
                        if y['f'] == 1 and y['w'] == 0: ctype = y['v']
                        elif y['f'] == 2 and y['w'] == 2: ctft_raw = y['v']
                    if ctype != rear_main_idx:
                        new_mft.append(me['raw']); continue
                    ctft = split_fields(ctft_raw)
                    # append new Feature as field 1
                    out_ct = bytearray()
                    for z in ctft: out_ct += z['raw']
                    out_ct += enc_ld(1, feature)
                    new_ent = bytearray()
                    for y in ment:
                        if y['f'] == 2 and y['w'] == 2:
                            new_ent += enc_ld(2, bytes(out_ct))
                        else:
                            new_ent += y['raw']
                    new_mft.append(enc_ld(1, bytes(new_ent)))
                    added_feat = True
                new_mft_raw = b''.join(new_mft)
                new_entry = enc_ld(1, mode.encode()) + enc_ld(2, new_mft_raw)
                new_cft.append(enc_ld(1, new_entry))
            new_top.append(enc_ld(2, b''.join(new_cft)))
        else:
            if x['f'] == 1 and x['w'] == 2 and not added_str and (x is [z for z in top if z['f'] == 1][-1]):
                new_top.append(x['raw'])
                new_top.append(enc_ld(1, new_key.encode()))
                added_str = True
            else:
                new_top.append(x['raw'])
    if not added_feat:
        raise SystemExit('rear_main video_mode not found')
    # if no field1 appended yet (edge), handle
    return b''.join(new_top)

if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    data = open(src, 'rb').read()
    out = patch(data)
    print('orig size', len(data), '-> new size', len(out), 'delta', len(out) - len(data))
    open(dst, 'wb').write(out)
