#!/usr/bin/env bash
# Copia la configuración actual de OVOS al repo ~/iaia, hace commit "dia DD/MM/YY" y push.
# Lo ejecuta cron cada día a las 13:50. Log: ~/.local/state/iaia-sync.log
set -euo pipefail

REPO="$HOME/iaia"
PY="$HOME/.venvs/ovos/bin/python"
SP="home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_alerts/locale/ca-ES"

FILES=(
  home/ovos/.config/mycroft/mycroft.conf
  home/ovos/.config/mycroft/skills/ovos-skill-alerts.openvoiceos/settings.json
  home/ovos/.local/share/mycroft/openwakeword/models/yaya.onnx
  home/ovos/.local/share/mycroft/openwakeword/models/yaya.tflite
  home/ovos/snd/on-sfx.wav
  home/ovos/snd/off-sfx.wav
  "$SP/intent/create_timer.intent"
  "$SP/dialog/expired_timer.dialog"
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_date_time/locale/ca-ES/intents/what_day_is_it.intent
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_weather/__init__.py
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_stt_plugin_fasterwhisper/__init__.py
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_tts_plugin_piper/piper.py
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_tts_plugin_matxa_multispeaker_cat/__init__.py
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_tts_plugin_matxa_multispeaker_cat/tts.py
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_tts_plugin_matxa_multispeaker_cat/normalize_ca.py
  home/ovos/iaia-bridge.py
  home/ovos/iaia-sync.sh
  home/ovos/.config/systemd/user/iaia-bridge.service
)

# Directorios completos (se copian enteros)
DIRS=(
  home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_weather/locale/ca-es
  home/ovos/iaia-skill-recordatoris
  home/ovos/iaia-skill-familia
)
# NO se copian (repo PUBLICO): iaia-bridge.json (contrasena), recordatoris.json (datos
# personales), iaia-mcp (tokens), CLAUDE.md, claves VAPID, *.bak y backups-*.

echo "=== $(date '+%F %T')"
cd "$REPO"

for f in "${FILES[@]}"; do
  if [[ -f "/$f" ]]; then
    mkdir -p "$(dirname "$f")"
    cp -p "/$f" "$f"
  else
    echo "AVISO: no existe /$f"
  fi
done

for d in "${DIRS[@]}"; do
  if [[ -d "/$d" ]]; then
    mkdir -p "$d"
    cp -rp "/$d/." "$d/"
  else
    echo "AVISO: no existe /$d"
  fi
done

# Limpiar basura generada dentro de los directorios copiados
find home/ovos -type d \( -name __pycache__ -o -name '*.egg-info' \) -prune -exec rm -rf {} +

# Persona: copiar sin URL ni clave del LLM
"$PY" - <<'EOF'
import json
src = "/home/ovos/.config/ovos_persona/iaia.json"
dst = "home/ovos/.config/ovos_persona/iaia.json"
d = json.load(open(src))
for k, v in d.items():
    if isinstance(v, dict):
        if "api_url" in v: v["api_url"] = "<URL_DEL_SERVIDOR_LLM>/v1"
        if "key" in v: v["key"] = "<API_KEY>"
with open(dst, "w") as fh:
    json.dump(d, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
EOF

# Seguridad: abortar si la clave real aparece en el repo
SECRET=$("$PY" -c "
import json
d=json.load(open('/home/ovos/.config/ovos_persona/iaia.json'))
print(next((v['key'] for v in d.values() if isinstance(v, dict) and v.get('key')), ''))")
if [[ -n "$SECRET" ]] && grep -rqF --exclude-dir=.git "$SECRET" .; then
  echo "ERROR: la clave de API aparece en el repo; no se hace commit."
  exit 1
fi

git add -A
if git diff --cached --quiet; then
  echo "Sin cambios: no hay commit."
else
  git commit -q -m "dia $(date +%d/%m/%y)"
  echo "Commit: $(git log --oneline -1)"
fi

GIT_TERMINAL_PROMPT=0 git push -q origin main
echo "Push OK"
