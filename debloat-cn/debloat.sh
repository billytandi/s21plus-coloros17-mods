#!/system/bin/sh
TARGETS="/data/local/tmp/debloat_targets.txt"
all=$(pm list packages 2>/dev/null)
enabled=$(pm list packages -e 2>/dev/null)
disabled=$(pm list packages -d 2>/dev/null)

while IFS= read -r pkg; do
  pkg=$(printf '%s' "$pkg" | tr -d '\r')
  [ -z "$pkg" ] && continue
  if ! printf '%s\n' "$all" | grep -qx "package:$pkg"; then
    echo "NOT_FOUND|$pkg"
    continue
  fi
  if printf '%s\n' "$disabled" | grep -qx "package:$pkg"; then
    echo "ALREADY_DISABLED|$pkg"
    continue
  fi
  if ! printf '%s\n' "$enabled" | grep -qx "package:$pkg"; then
    echo "NOT_ENABLED|$pkg"
    continue
  fi
  out=$(pm disable-user --user 0 "$pkg" 2>&1)
  if printf '%s' "$out" | grep -q "new state: disabled-user"; then
    am force-stop "$pkg" >/dev/null 2>&1
    echo "OK|$pkg"
  else
    echo "FAIL|$pkg|$(printf '%s' "$out" | tr '\n' ' ')"
  fi
done < "$TARGETS"
