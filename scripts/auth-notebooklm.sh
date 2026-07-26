#!/bin/bash
# auth-notebooklm.sh — Authentification NotebookLM sur serveur headless
# Utilise Chromium + Xvfb pour contourner la détection headless de Google.
# Usage: bash auth-notebooklm.sh

set -e

XVFB_DISPLAY=":99"
XVFB_SCREEN="0 1280x1024x24"
AUTH_FILE="$HOME/.notebooklm/profiles/default/storage_state.json"

echo "=== NotebookLM Auth (Headless) ==="

# Vérifier si déjà authentifié
if [ -f "$AUTH_FILE" ]; then
    COOKIE_COUNT=$(python3 -c "
import json
with open('$AUTH_FILE') as f:
    data = json.load(f)
cookies = {c['name'] for c in data.get('cookies', []) if c['name'] in ('SID','HSID','SSID')}
print(len(cookies))
" 2>/dev/null || echo "0")
    
    if [ "$COOKIE_COUNT" = "3" ]; then
        echo "✅ Déjà authentifié ($AUTH_FILE)"
        echo "   Les cookies expirent dans ~1 mois."
        echo "   Pour forcer : rm -f $AUTH_FILE && bash $0"
        exit 0
    fi
fi

# Lancer Xvfb
echo "→ Démarrage Xvfb sur display $XVFB_DISPLAY..."
Xvfb $XVFB_DISPLAY -screen $XVFB_SCREEN &
XVFB_PID=$!
sleep 1

# Nettoyer au exit
cleanup() {
    echo "→ Nettoyage..."
    kill $CHROMIUM_PID 2>/dev/null || true
    kill $XVFB_PID 2>/dev/null || true
}
trap cleanup EXIT

# Lancer Chromium (GUI, pas headless)
export DISPLAY=$XVFB_DISPLAY
echo "→ Lancement Chromium..."
chromium --no-sandbox --disable-gpu --disable-dev-shm-usage \
  "https://notebooklm.google.com" &
CHROMIUM_PID=$!
sleep 2

# Lancer auth CLI
echo "→ Lancement NotebookLM login..."
echo "   (Connectez-vous à Google dans le navigateur virtuel)"
notebooklm login

# Vérifier
echo ""
echo "=== Vérification ==="
if [ -f "$AUTH_FILE" ]; then
    COOKIE_CHECK=$(python3 -c "
import json
with open('$AUTH_FILE') as f:
    data = json.load(f)
cookies = [c['name'] for c in data.get('cookies', []) if c['name'] in ('SID','HSID','SSID')]
print(f'✅ Auth OK — {len(cookies)}/3 cookies: {cookies}')
" 2>/dev/null || echo "❌ Auth failed")
    echo "$COOKIE_CHECK"
else
    echo "❌ Aucun fichier d'auth trouvé"
    exit 1
fi
