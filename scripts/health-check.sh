#!/bin/bash
# health-check.sh — Vérification NotebookLM
# Usage: bash health-check.sh
# Retour : ✅ ou ❌ par check. Silent si tout OK.

set -e

HAS_ERROR=0

check() {
  local name="$1"
  shift
  if "$@" 2>/dev/null; then
    echo "  ✅ $name"
  else
    echo "  ❌ $name"
    HAS_ERROR=1
  fi
}

echo "=== Auth ==="
check "notebooklm-py installé" \
  sh -c 'notebooklm --help >/dev/null 2>&1'

check "Auth valide (3 cookies)" \
  sh -c 'python3 -c "
import json
f=open(\"$HOME/.notebooklm/profiles/default/storage_state.json\")
d=json.load(f)
c={c[\"name\"] for c in d.get(\"cookies\",[])}
assert len({\"SID\",\"HSID\",\"SSID\"} & c) == 3
" 2>/dev/null'

echo "=== CLI ==="
check "notebooklm list fonctionne" \
  sh -c 'notebooklm list >/dev/null 2>&1'

check "notebooklm auth check" \
  sh -c 'notebooklm auth check 2>&1 | grep -q "login"'

echo "=== Config ==="
check ".notebooklm dir exists" \
  test -d ~/.notebooklm/profiles/default

exit $HAS_ERROR
