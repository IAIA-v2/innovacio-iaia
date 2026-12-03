#!/usr/bin/env bash
# Arranca los servicios de Iaia dentro del contenedor (sin systemd).
set -euo pipefail
PY=/home/ovos/.venvs/ovos/bin/python
PERSONA=/home/ovos/.config/ovos_persona/iaia.json
LOGS=/home/ovos/.local/state/mycroft

# Secretos: nunca van en la imagen; se inyectan por variables de entorno
if [[ -n "${LLM_API_URL:-}" ]]; then sed -i "s|<URL_DEL_SERVIDOR_LLM>/v1|${LLM_API_URL}|g" "$PERSONA"; fi
if [[ -n "${LLM_API_KEY:-}" ]]; then sed -i "s|<API_KEY>|${LLM_API_KEY}|g" "$PERSONA"; fi
grep -q '<API_KEY>\|<URL_DEL_SERVIDOR_LLM>' "$PERSONA" && \
  echo "AVISO: LLM sin configurar (LLM_API_URL / LLM_API_KEY); iaia no responderá preguntas generales."

# Validar JSON (un mycroft.conf roto para todo el asistente)
$PY -c "import json;json.load(open('/home/ovos/.config/mycroft/mycroft.conf'))"
$PY -c "import json;json.load(open('$PERSONA'))"

pids=()
start() { echo ">> $1"; "${@:2}" >>"$LOGS/$1.log" 2>&1 & pids+=($!); }
trap 'kill "${pids[@]}" 2>/dev/null || true' EXIT TERM INT

start messagebus ovos-messagebus
sleep 3
start skills ovos-core
start audio ovos-audio
start listener ovos-dinkum-listener
start phal ovos-PHAL || true

echo "Iaia arrancando (el modelo m2v tarda 40-60 s). Logs en $LOGS"
# Si cualquier servicio principal muere, el contenedor termina (y Docker lo reinicia con --restart)
wait -n
exit 1
