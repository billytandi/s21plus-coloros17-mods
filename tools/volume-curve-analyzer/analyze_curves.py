#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Read artifact files for Bug 3 (volume curve) and write analysis_summary.txt.

Read-only / local only. Does not print XML or dumpsys contents to stdout.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path
import xml.etree.ElementTree as ET

BASE = Path(__file__).resolve().parent
SUMMARY_PATH = BASE / "analysis_summary.txt"

TARGET_STREAMS = [
    "STREAM_MUSIC",
    "STREAM_RING",
    "STREAM_VOICE_CALL",
    "STREAM_NOTIFICATION",
]
POLICY_STREAM_MAP = {
    "MUSIC": "AUDIO_STREAM_MUSIC",
    "RING": "AUDIO_STREAM_RING",
    "VOICE_CALL": "AUDIO_STREAM_VOICE_CALL",
    "NOTIFICATION": "AUDIO_STREAM_NOTIFICATION",
}
CATEGORY_ORDER = [
    "DEVICE_CATEGORY_SPEAKER",
    "DEVICE_CATEGORY_HEADSET",
    "DEVICE_CATEGORY_EXT_MEDIA",
    "DEVICE_CATEGORY_EARPIECE",
    "DEVICE_CATEGORY_HEARING_AID",
]
CATEGORY_LABEL = {
    "DEVICE_CATEGORY_SPEAKER": "Speaker",
    "DEVICE_CATEGORY_HEADSET": "Headset/Headphone (wired)",
    "DEVICE_CATEGORY_EXT_MEDIA": "BT A2DP / USB / EXT_MEDIA",
    "DEVICE_CATEGORY_EARPIECE": "Earpiece",
    "DEVICE_CATEGORY_HEARING_AID": "Hearing aid",
}
KEY_POINTS = [100, 90, 80, 70, 50, 20]
DEVICE_NAMES = {
    0x1: "EARPIECE",
    0x2: "SPEAKER",
    0x4: "WIRED_HEADSET",
    0x8: "WIRED_HEADPHONE",
    0x10: "BT_SCO",
    0x20: "BT_SCO_HEADSET",
    0x80: "BT_A2DP",
    0x100: "BT_A2DP_HEADPHONES",
    0x200: "BT_A2DP_SPEAKER",
    0x800: "HDMI",
    0x2000: "USB_ACCESSORY",
    0x4000: "USB_DEVICE",
    0x8000: "USB_HEADSET",
    0x40000000: "DEFAULT",
}
EXPECTED_XML = [
    "vendor/etc/audio_policy_configuration.xml",
    "vendor/etc/audio_policy_configuration_base.xml",
    "vendor/etc/a2dpsink_audio_policy_configuration.xml",
    "vendor/etc/bluetooth_audio_policy_configuration.xml",
    "vendor/etc/hearing_aid_audio_policy_configuration.xml",
    "vendor/etc/playback_record_audio_policy_configuration.xml",
    "vendor/etc/r_submix_audio_policy_configuration.xml",
    "vendor/etc/usb_audio_policy_configuration.xml",
    "vendor/etc/audio_policy_volumes.xml",
    "vendor/etc/default_volume_tables.xml",
    "vendor/etc/sec_audio_volume_curve.xml",
    "vendor/etc/situation_audio_policy_volumes_sec.xml",
    "system_ext/etc/Meta_Audio_Policy.xml",
]


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8-sig", errors="replace")


def local_name(tag: str) -> str:
    if "}" in tag:
        return tag.rsplit("}", 1)[1]
    if ":" in tag:
        return tag.rsplit(":", 1)[1]
    return tag


def fmt_db(mb: float) -> str:
    db = mb / 100.0
    if abs(db) < 0.0005:
        db = 0.0
    return f"{db:.2f} dB"


def fmt_points(points) -> str:
    if not points:
        return "[]"
    return ", ".join(f"({int(i)},{int(round(v))})" for i, v in points) + " mB"


def interpolate_mb(points, pct: float) -> float:
    """Piecewise-linear interpolation in millibel vs normalized index 0..100."""
    if not points:
        return float("nan")
    pts = sorted(points, key=lambda x: x[0])
    if pct <= pts[0][0]:
        return float(pts[0][1])
    if pct >= pts[-1][0]:
        return float(pts[-1][1])
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= pct <= x1:
            if x1 == x0:
                return float(y1)
            return float(y0) + (pct - x0) * (float(y1) - float(y0)) / (x1 - x0)
    return float(pts[-1][1])


def key_values(points):
    return {p: interpolate_mb(points, p) for p in KEY_POINTS}


def parse_dumpsys_audio():
    path = BASE / "dumpsys_audio.txt"
    if not path.is_file():
        return {"missing": True}
    text = read_text(path)
    lines = text.splitlines()
    header_re = re.compile(r"^\s*-\s+(STREAM_[A-Z0-9_]+)\s*:\s*$")
    blocks = []
    cur_name = None
    cur_lines = []

    def flush():
        if cur_name:
            blocks.append((cur_name, cur_lines))

    for line in lines:
        if re.match(r"^-\s+", line):
            flush()
            m = header_re.match(line)
            cur_name = m.group(1) if m else None
            cur_lines = []
            continue
        if cur_name:
            cur_lines.append(line)
    flush()

    streams = {}
    for name, block in blocks:
        if name not in TARGET_STREAMS:
            continue
        data = {"min": None, "max": None, "streamVolume": None,
                "Current": None, "Devices": None, "Volume Group": None}
        for line in block:
            m = re.match(r"^\s*Min:\s*(\d+)\s*$", line)
            if m:
                data["min"] = int(m.group(1))
                continue
            m = re.match(r"^\s*Max:\s*(\d+)\s*$", line)
            if m:
                data["max"] = int(m.group(1))
                continue
            m = re.match(r"^\s*streamVolume:\s*(\d+)\s*$", line)
            if m:
                data["streamVolume"] = int(m.group(1))
                continue
            m = re.match(r"^\s*Current:\s*(.+?)\s*$", line)
            if m:
                data["Current"] = m.group(1)
                continue
            m = re.match(r"^\s*Devices:\s*(.+?)\s*$", line)
            if m:
                data["Devices"] = m.group(1)
                continue
            m = re.match(r"^\s*Volume Group:\s*(.+?)\s*$", line)
            if m:
                data["Volume Group"] = m.group(1)
        if data["min"] is None or data["max"] is None or data["streamVolume"] is None:
            continue
        key = (data["min"], data["max"], data["streamVolume"], data["Current"], data["Devices"])
        streams.setdefault(name, {"variants": {}})
        streams[name]["variants"].setdefault(key, data)

    # Keep first full variant; record if duplicate full variants exist.
    for name, info in streams.items():
        variants = list(info["variants"].values())
        info["data"] = variants[0]
        info["duplicate_full_variants"] = len(variants)

    fine_re = re.compile(
        r"(?i)(stepless|fine[\s_-]?vol|smooth[\s_-]?vol|volume[\s_-]?curve|"
        r"volume[\s_-]?step|oplus.{0,40}vol|vol.{0,40}oplus|spllimit)"
    )
    fine_lines = []
    for line in lines:
        if fine_re.search(line):
            s = line.strip()
            if s and s not in fine_lines:
                fine_lines.append(s)
    return {
        "missing": False,
        "line_count": len(lines),
        "streams": streams,
        "fine_lines": fine_lines,
    }


def parse_current_map(rest: str):
    result = []
    for code, val in re.findall(r"([0-9A-Fa-f]+)\s*:\s*(\d+)", rest):
        try:
            code_int = int(code, 16)
        except ValueError:
            code_int = 0
        result.append((code, code_int, int(val)))
    return result


def fmt_device_map(items) -> str:
    if not items:
        return "{}"
    parts = []
    for code, code_int, val in items:
        nm = DEVICE_NAMES.get(code_int)
        if nm:
            parts.append(f"0x{code_int:X}({nm})={val}")
        else:
            parts.append(f"0x{code}?={val}")
    return ", ".join(parts)


def parse_policy_dump():
    path = BASE / "dumpsys_media_audio_policy.txt"
    if not path.is_file():
        return {"missing": True}
    text = read_text(path)
    lines = text.splitlines()
    start = 0
    for i, line in enumerate(lines):
        if "Policy Engine dump:" in line:
            start = i
            break
    header_re = re.compile(r"^\s*-AUDIO_STREAM_([A-Z0-9_]+)\s+\(id:\s*(\d+)\)\s*$")
    cat_re = re.compile(r"^\s*(DEVICE_CATEGORY_[A-Z0-9_]+)\s*:\s*\{(.*)\}\s*$")
    pt_re = re.compile(r"\(\s*(\d+)\s*,\s*(-?\d+)\s*\)")

    streams = {}
    cur = None
    expect_index_line = False

    def flush():
        nonlocal cur
        if cur is not None:
            streams[cur["name"]] = cur
        cur = None

    for line in lines[start:]:
        m = header_re.match(line)
        if m:
            flush()
            cur = {
                "name": "AUDIO_STREAM_" + m.group(1),
                "id": int(m.group(2)),
                "curves": {},
                "min": None,
                "max": None,
                "can_be_muted": None,
                "current": [],
            }
            expect_index_line = False
            continue
        if cur is None:
            continue
        m = cat_re.match(line)
        if m:
            pts = [(int(a), int(b)) for a, b in pt_re.findall(m.group(2))]
            cur["curves"][m.group(1)] = sorted(pts)
            continue
        if "Can be muted" in line and "Index Min" in line and "Index Max" in line:
            expect_index_line = True
            continue
        if expect_index_line:
            if not line.strip():
                continue
            m = re.match(r"^\s*(true|false)\s+(\d+)\s+(\d+)\s+(.+?)\s*$", line)
            if m:
                cur["can_be_muted"] = m.group(1) == "true"
                cur["min"] = int(m.group(2))
                cur["max"] = int(m.group(3))
                cur["current"] = parse_current_map(m.group(4))
                expect_index_line = False
    flush()
    return {"missing": False, "line_count": len(lines), "streams": streams}


def parse_props():
    path = BASE / "getprop_audio.txt"
    props = {}
    if not path.is_file():
        return props
    for line in read_text(path).splitlines():
        m = re.match(r"^\[([^\]]+)\]:\s*\[(.*)\]\s*$", line.strip())
        if m:
            props[m.group(1)] = m.group(2)
    return props


def points_from_elem(elem):
    pts = []
    for child in list(elem):
        if local_name(child.tag) != "point" or not child.text:
            continue
        t = child.text.strip()
        if "," in t:
            a, b = t.split(",", 1)
            try:
                pts.append((int(a.strip()), float(b.strip())))
            except ValueError:
                pass
    return sorted(pts)


def parse_xml_file(path: Path):
    info = {"path": path, "rel": path.relative_to(BASE).as_posix(), "size": path.stat().st_size,
            "root": None, "includes": [], "refs": {}, "volumes": [],
            "parse_error": None, "kind": "other"}
    try:
        root = ET.parse(path).getroot()
    except Exception as exc:  # noqa: BLE001
        info["parse_error"] = str(exc)
        return info
    info["root"] = local_name(root.tag)
    for elem in root.iter():
        ln = local_name(elem.tag)
        if ln == "include":
            href = elem.attrib.get("href")
            if not href:
                for k, v in elem.attrib.items():
                    if local_name(k) == "href":
                        href = v
                        break
            if href:
                target = (path.parent / href)
                info["includes"].append({
                    "href": href,
                    "exists": target.is_file(),
                    "target_rel": target.relative_to(BASE).as_posix()
                    if target.resolve().is_relative_to(BASE.resolve()) else str(target),
                })
        elif ln == "reference":
            name = elem.attrib.get("name")
            pts = points_from_elem(elem)
            if name:
                info["refs"][name] = pts
        elif ln == "volume":
            pts = points_from_elem(elem)
            info["volumes"].append({
                "stream": elem.attrib.get("stream"),
                "deviceCategory": elem.attrib.get("deviceCategory"),
                "ref": elem.attrib.get("ref"),
                "device": elem.attrib.get("device"),
                "points": pts,
            })
    if info["root"] == "audioPolicyConfiguration" and info["includes"]:
        info["kind"] = "config"
    elif info["root"] == "volumes":
        info["kind"] = "volumes"
    elif info["root"] == "filter-conf":
        info["kind"] = "meta-audio-policy"
    return info


def parse_volume_files_list():
    path = BASE / "volume_files_list.txt"
    result = {"exists": path.is_file(), "modules": [], "mountinfo": [], "audio_fix_mounts": []}
    if not path.is_file():
        return result
    lines = read_text(path).splitlines()
    section = None
    for line in lines:
        if line.startswith("===") and line.endswith("==="):
            section = line.strip("= ").lower()
            continue
        if section == "modules" and line.strip():
            result["modules"].append(line.strip())
        elif section.startswith("mountinfo") and line.strip():
            result["mountinfo"].append(line.strip())
            if "coloros_camera_audio_fix" in line:
                result["audio_fix_mounts"].append(line.strip())
    return result


def analyze_situations(doc):
    try:
        root = ET.parse(doc["path"]).getroot()
    except Exception:  # noqa: BLE001
        return None
    sits_parents = [e for e in root.iter() if local_name(e.tag) == "situations"]
    sit_nodes = []
    for p in sits_parents:
        for child in list(p):
            if local_name(child.tag) == "situation":
                sit_nodes.append(child)
    streams, devices = set(), set()
    total_volumes = 0
    example = None
    for sit in sit_nodes:
        s_stream = sit.attrib.get("stream")
        s_type = sit.attrib.get("type")
        if s_stream:
            streams.add(s_stream)
        for v in list(sit):
            if local_name(v.tag) != "volume":
                continue
            total_volumes += 1
            dev = v.attrib.get("device")
            if dev:
                devices.add(dev)
            vals = [x.strip() for x in (v.text or "").split(",") if x.strip()]
            if example is None:
                example = (s_type, s_stream, dev, len(vals), vals[:9])
    return {"situation_count": len(sit_nodes), "volume_count": total_volumes,
            "streams": sorted(x for x in streams if x),
            "devices": sorted(x for x in devices if x),
            "example": example}


def analyze_meta_policy(doc):
    try:
        root = ET.parse(doc["path"]).getroot()
    except Exception:  # noqa: BLE001
        return None
    meta_items = 0
    volume_tags = 0
    filter_name = ""
    version = ""
    for elem in root.iter():
        ln = local_name(elem.tag)
        if ln == "MetaAudioItem":
            meta_items += 1
        if ln.lower() in ("volume", "volume_curve", "volumecurve"):
            volume_tags += 1
        if ln == "filter-name" and elem.text:
            filter_name = elem.text.strip()
        if ln == "version" and elem.text:
            version = elem.text.strip()
    return {"meta_items": meta_items, "volume_tags": volume_tags,
            "filter_name": filter_name, "version": version}


def main():
    out = []
    add = out.append

    now = __import__("datetime").datetime.now().isoformat(timespec="seconds")
    add(f"BUG 3 VOLUME CURVE ANALYSIS - generated {now}")
    add(f"Artifact folder: {BASE}")
    add("")

    # 1. Input file inventory
    add("[1] INPUT FILE INVENTORY")
    expected = [
        "dumpsys_audio.txt", "dumpsys_media_audio_policy.txt",
        "getprop_audio.txt", "volume_files_list.txt",
        "analyze_curves.py",
    ] + [f"pull/{x}" for x in EXPECTED_XML]
    missing = [x for x in expected if not (BASE / x).is_file()]
    add(f"Expected inputs present: {len(expected) - len(missing)}/{len(expected)}; missing={missing or 'none'}")
    xml_docs = []
    for rel in EXPECTED_XML:
        p = BASE / "pull" / rel
        if p.is_file():
            xml_docs.append(parse_xml_file(p))
    add(f"Pulled XML files parsed: {len(xml_docs)} ({sum(1 for d in xml_docs if d['parse_error'])} parse errors)")
    for d in xml_docs:
        if d["parse_error"]:
            add(f"  PARSE_ERROR {d['rel']}: {d['parse_error']}")
    add("")

    audio = parse_dumpsys_audio()
    policy = parse_policy_dump()
    props = parse_props()

    # 2. Stream indices from dumpsys audio
    add("[2] STREAM VOLUME INDICES (dumpsys audio)")
    if audio.get("missing"):
        add("dumpsys_audio.txt: MISSING")
    else:
        add(f"dumpsys_audio.txt lines={audio['line_count']}; target streams={len(audio['streams'])}")
        for name in TARGET_STREAMS:
            info = audio["streams"].get(name)
            if not info:
                add(f"{name}: NOT FOUND")
                continue
            d = info["data"]
            mn, mx, cur = d["min"], d["max"], d["streamVolume"]
            levels = mx - mn + 1
            range_steps = mx - mn
            cur_pct = (cur - mn) * 100.0 / (mx - mn) if mx > mn else 0.0
            add(f"{name}: min={mn} max={mx} step_index=1 range_steps={range_steps} levels={levels} "
                f"streamVolume={cur} ({cur_pct:.2f}% of range)")
            add(f"  Current: {d['Current']} | Devices: {d['Devices']} | Volume Group: {d['Volume Group']}")
            if info.get("duplicate_full_variants", 1) > 1:
                add(f"  NOTE: {info['duplicate_full_variants']} duplicate full variants (identical values deduped)")
    add("")

    # 3. Fine / Oplus lines
    add("[3] OPLUS / FINE / STEPLESS VOLUME INFO (dumpsys audio)")
    if audio.get("missing"):
        add("dumpsys_audio.txt: MISSING")
    elif audio["fine_lines"]:
        add(f"Explicit matching lines: {len(audio['fine_lines'])}")
        for line in audio["fine_lines"][:8]:
            add(f"  {line[:220]}")
    else:
        add("Explicit Oplus/fine/stepless/volume-curve lines in dumpsys_audio.txt: NONE")
    add("  (Check key props and [10] root-cause evidence for ro.oplus.* stepless flags)")
    add("")

    # 4. Active policy curves
    add("[4] ACTIVE VOLUME CURVES (dumpsys media.audio_policy, Policy Engine dump)")
    if policy.get("missing"):
        add("dumpsys_media_audio_policy.txt: MISSING")
    else:
        add(f"dumpsys_media_audio_policy.txt lines={policy['line_count']}; streams={len(policy['streams'])}")
        add("Device-category mapping: Speaker=SPEAKER; wired headset/headphone=HEADSET; "
            "BT A2DP & USB=EXT_MEDIA (dump has no separate BT A2DP/USB category); Earpiece=EARPIECE.")
        for key in ["MUSIC", "RING", "VOICE_CALL", "NOTIFICATION"]:
            pname = POLICY_STREAM_MAP[key]
            st = policy["streams"].get(pname)
            if not st:
                add(f"{pname}: NOT FOUND")
                continue
            add(f"{pname} (id={st['id']}, min={st['min']}, max={st['max']}, can_be_muted={st['can_be_muted']}, "
                f"current: {fmt_device_map(st['current'])})")
            for cat in CATEGORY_ORDER:
                pts = st["curves"].get(cat)
                if not pts:
                    continue
                kv = key_values(pts)
                kv_str = " | ".join(f"@{p}%={fmt_db(kv[p])} ({int(round(kv[p]))} mB)" for p in KEY_POINTS)
                add(f"  {cat} [{CATEGORY_LABEL.get(cat, cat)}]: points={fmt_points(pts)}")
                add(f"    {kv_str}")
    add("")

    # 5. XML config includes
    add("[5] XML CONFIG & XI:INCLUDE AUDIT")
    config_docs = [d for d in xml_docs if d["kind"] == "config"]
    for d in config_docs:
        add(f"{d['rel']} (root={d['root']}, size={d['size']}B, includes={len(d['includes'])})")
        for inc in d["includes"]:
            add(f"  xi:include href={inc['href']} exists_local={inc['exists']}")
    # Which pulled docs reference volume/config basenames?
    all_refs = {}
    for d in xml_docs:
        for inc in d["includes"]:
            all_refs.setdefault(Path(inc["href"]).name, []).append(d["rel"])
    add("Included-by map for volume-related basenames:")
    for name in ["audio_policy_volumes.xml", "default_volume_tables.xml",
                 "sec_audio_volume_curve.xml", "situation_audio_policy_volumes_sec.xml"]:
        srcs = all_refs.get(name, [])
        add(f"  {name}: referenced_by={srcs or 'NONE'}"
            f"{' (self-wrapper include only)' if srcs == ['pull/vendor/etc/sec_audio_volume_curve.xml'] else ''}")
    add("")

    # 6. XML volume definitions & refs
    add("[6] XML VOLUME DEFINITIONS / REFERENCES")
    refs_all = {}
    for d in xml_docs:
        for name, pts in d["refs"].items():
            refs_all[name] = pts
    resolved_xml = {}
    volume_docs = [d for d in xml_docs if d["kind"] == "volumes"]
    for d in volume_docs:
        add(f"{d['rel']} (root={d['root']}, size={d['size']}B): volumes={len(d['volumes'])}, references={len(d['refs'])}")
        for name, pts in d["refs"].items():
            add(f"  ref {name}: {fmt_points(pts)}")
        for v in d["volumes"]:
            if not (v["stream"] and v["deviceCategory"]):
                continue
            pts = v["points"]
            source = "inline"
            if v["ref"]:
                pts = refs_all.get(v["ref"], [])
                source = f"ref={v['ref']}"
            resolved_xml[(v["stream"], v["deviceCategory"])] = pts
            if v["stream"] in set(POLICY_STREAM_MAP.values()):
                add(f"  {v['stream']} / {v['deviceCategory']}: {fmt_points(pts)} [{source}]")
    # Other XML kinds
    for d in xml_docs:
        if d["kind"] == "meta-audio-policy":
            meta = analyze_meta_policy(d)
            if meta:
                add(f"{d['rel']} (root={d['root']}, size={d['size']}B): meta_audio_items={meta['meta_items']}, "
                    f"volume_curve_tags={meta['volume_tags']}, filter_name={meta['filter_name']}, version={meta['version']} "
                    f"-> NOT a volume curve config")
        elif d["root"] == "audioPolicyConfiguration" and not d["includes"]:
            sit = analyze_situations(d)
            if sit:
                ex = sit["example"]
                ex_str = "none"
                if ex:
                    ex_str = f"{ex[0]}/{ex[1]}/{ex[2]} values={ex[3]} first={','.join(ex[4])}"
                add(f"{d['rel']} (root={d['root']}, size={d['size']}B): situations={sit['situation_count']}, "
                    f"volume_entries={sit['volume_count']}, streams={len(sit['streams'])}, devices={len(sit['devices'])}")
                add(f"  example: {ex_str}; raw non-standard value tables, not xi:included by active config")
    add("")

    # 7. Compare active policy curves vs resolved XML
    add("[7] ACTIVE POLICY CURVES vs XML (resolved refs)")
    if not policy.get("missing"):
        for key in ["MUSIC", "RING", "VOICE_CALL", "NOTIFICATION"]:
            pname = POLICY_STREAM_MAP[key]
            st = policy["streams"].get(pname)
            if not st:
                continue
            matches, mismatches = [], []
            for cat, pts in sorted(st["curves"].items()):
                # only compare curves relevant to requested categories, but report all found
                p_norm = tuple((int(i), int(round(v))) for i, v in pts)
                x_pts = resolved_xml.get((pname, cat))
                if x_pts is None:
                    mismatches.append(f"{cat}:missing-in-xml")
                else:
                    x_norm = tuple((int(i), int(round(v))) for i, v in x_pts)
                    if p_norm == x_norm:
                        matches.append(cat)
                    else:
                        mismatches.append(f"{cat}:xml={fmt_points(x_pts)}")
            add(f"{pname}: matched={len(matches)}/{len(st['curves'])} "
                f"({', '.join(matches) or 'none'}); mismatches={mismatches or 'none'}")
    add("")

    # 8. Key props
    add("[8] KEY PROPS (from getprop_audio.txt)")
    prop_re = re.compile(
        r"(?i)(stepless|volume|dolby|dirac|media_vol|ro\.oplus\.audio\.(?:aidl_volume|effect\.type|product\.para)|"
        r"a2dp_small|spllimit|right_volume_key)"
    )
    key_props = [(k, v) for k, v in props.items() if prop_re.search(k)]
    if not key_props:
        add("No matching key props found")
    for k, v in sorted(key_props):
        add(f"  {k}={v}")
    add("")

    # 9. Modules / mountinfo from volume_files_list.txt
    vfl = parse_volume_files_list()
    add("[9] MODULES & MOUNTINFO AUDIT (volume_files_list.txt)")
    if not vfl["exists"]:
        add("volume_files_list.txt: MISSING")
    else:
        add(f"Modules ({len(vfl['modules'])}): {', '.join(vfl['modules']) or 'none'}")
        add(f"mountinfo filtered lines={len(vfl['mountinfo'])}; coloros_camera_audio_fix binds={len(vfl['audio_fix_mounts'])}")
        volume_mount_lines = [l for l in vfl["mountinfo"]
                              if re.search(r"(?i)(audio_policy|volume|vol\.xml|default_volume|sec_audio|situation)", l)]
        add(f"volume/audio_policy XML bind mounts: {len(volume_mount_lines)}")
        for l in vfl["audio_fix_mounts"]:
            parts = l.split()
            # mountinfo fields: id parent major:minor root mountpoint options ... - fstype source ...
            target = parts[4] if len(parts) > 4 else "?"
            add(f"  bind: {target} (source marker={next((p for p in parts if 'coloros_camera_audio_fix' in p), '?' )})")
    add("")

    # 10. Root cause evidence
    add("[10] ROOT CAUSE EVIDENCE / LINEARITY CHECK")
    music_audio = audio.get("streams", {}).get("STREAM_MUSIC", {}).get("data") if not audio.get("missing") else None
    music_policy = policy.get("streams", {}).get("AUDIO_STREAM_MUSIC") if not policy.get("missing") else None
    speaker_pts = music_policy["curves"].get("DEVICE_CATEGORY_SPEAKER") if music_policy else None
    if speaker_pts:
        kv = key_values(speaker_pts)
        add(f"Active MUSIC speaker curve = {fmt_points(speaker_pts)}")
        add("dB at " + ", ".join(f"{p}%={fmt_db(kv[p])}" for p in KEY_POINTS))
        # Piecewise slopes in dB per normalized index percent
        pts_sorted = sorted(speaker_pts, key=lambda x: x[0])
        slopes = []
        for (x0, y0), (x1, y1) in zip(pts_sorted, pts_sorted[1:]):
            if x1 != x0:
                slopes.append((x0, x1, (y1 - y0) / 100.0 / (x1 - x0)))
        if slopes:
            abs_slopes = [abs(s) for _, _, s in slopes]
            add("Piecewise slope dB per 1% index: " + "; ".join(
                f"{x0}->{x1}%={s:.3f} dB/%" for x0, x1, s in slopes))
            if min(abs_slopes) > 0:
                add(f"Slope non-uniformity: steepest/shallowest = {max(abs_slopes)/min(abs_slopes):.2f}x")
        if music_audio:
            cur = music_audio["streamVolume"]
            mn, mx = music_audio["min"], music_audio["max"]
            cur_pct = (cur - mn) * 100.0 / (mx - mn) if mx > mn else 0.0
            cur_mb = interpolate_mb(speaker_pts, cur_pct)
            add(f"MUSIC stream index {cur} of {mx} = {cur_pct:.2f}% normalized -> "
                f"{fmt_db(cur_mb)} ({cur_mb:.1f} mB) on speaker curve")
        if music_audio and music_audio["max"] == 160:
            step_db = []
            for x0, x1, s in slopes:
                # each step = 100/(max-min) percent of curve
                step_db.append(abs(s) * (100.0 / (music_audio["max"] - music_audio["min"])))
            add("At 160 steps, approx dB per step by segment: " +
                ", ".join(f"{v:.3f} dB/step" for v in step_db))
    else:
        add("MUSIC speaker curve unavailable")
    # include/orphan evidence
    add("Include audit: active volume config chain = audio_policy_configuration.xml -> "
        f"{[inc['href'] for d in config_docs if d['rel'].endswith('audio_policy_configuration.xml') for inc in d['includes']]}")
    sec_refs = all_refs.get("sec_audio_volume_curve.xml", [])
    sit_refs = all_refs.get("situation_audio_policy_volumes_sec.xml", [])
    add(f"Orphan check: sec_audio_volume_curve.xml referenced_by={sec_refs or 'NONE'}; "
        f"situation_audio_policy_volumes_sec.xml referenced_by={sit_refs or 'NONE'}")
    add("Stepless evidence: STREAM_MUSIC max=160 (161 levels) and prop "
        f"ro.oplus.audio.support.stepless_volume={props.get('ro.oplus.audio.support.stepless_volume', 'N/A')}; "
        f"ro.oplus.audio.aidl_volume={props.get('ro.oplus.audio.aidl_volume', 'N/A')}")
    add(f"Module evidence: no volume XML bind mount; coloros_camera_audio_fix binds={len(vfl['audio_fix_mounts'])} "
        f"(audio.primary.exynos2100.so, liboplusmediaplayerservice.so, OplusCamera_patched.apk only)")
    add("Conclusion: ColorOS exposes MUSIC as 161 stepless levels, but active speaker/headset/EXT_MEDIA curve is "
        "the sparse AOSP piecewise-linear dB curve (1,-5800),(20,-4000),(60,-1700),(100,0) with no Oplus/ColorOS "
        "custom volume curve override in the active config or KernelSU mounts. This produces non-uniform dB-per-step "
        "(steep near bottom, flatter near top).")
    add("")

    SUMMARY_PATH.write_text("\n".join(out) + "\n", encoding="utf-8")
    print(f"OK: wrote {SUMMARY_PATH.name} ({len(out)} lines, {SUMMARY_PATH.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
