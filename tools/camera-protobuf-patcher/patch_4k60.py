import struct, os, sys

# Usage: python patch_4k60.py <libexynoscamera3.so> <output.so>
# Applies a single branch patch at VA 0x299074 (0x35000569 -> 0x1400004b).
src = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("CAMERA_HAL_IN", "libexynoscamera3.so")
dst = sys.argv[2] if len(sys.argv) > 2 else os.environ.get("CAMERA_HAL_OUT", "libexynoscamera3_4k60.so")
d = bytearray(open(src, "rb").read())

e_shoff, = struct.unpack_from("<Q", d, 40)
e_shentsize, e_shnum = struct.unpack_from("<HH", d, 58)
fo = None
target_va = 0x299074
for i in range(e_shnum):
    sh = struct.unpack_from("<IIQQQQIIQQ", d, e_shoff + i * e_shentsize)
    if sh[3] and sh[3] <= target_va < sh[3] + sh[5]:
        fo = sh[4] + (target_va - sh[3])
        break

orig, = struct.unpack_from("<I", d, fo)
assert orig == 0x35000569, f"Unexpected insn at {target_va:#x}: {orig:#010x}"

struct.pack_into("<I", d, fo, 0x1400004b)  # b 0x2991a0
open(dst, "wb").write(d)
print(f"PATCH OK: va={target_va:#x} file_off={fo:#x} {orig:#010x} -> 0x1400004b")
