#!/usr/bin/env bash
# Instal·lador d'Iaia (OVOS en català). Ús:
#   curl -fsSL https://raw.githubusercontent.com/IAIA-v2/innovacio-iaia/main/install.sh | bash
# Variables opcionals: LLM_API_URL, LLM_API_KEY, GITHUB_TOKEN (si el repo és privat)
set -euo pipefail

REPO="IAIA-v2/innovacio-iaia"; BRANCH="${BRANCH:-main}"
CONSTRAINTS="https://github.com/OpenVoiceOS/ovos-releases/raw/refs/heads/main/constraints-alpha.txt"
VENV="$HOME/.venvs/ovos"; STAMP="$(date +%F-%H%M%S)"; TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
say() { echo -e "\n\033[1;32m>> $*\033[0m"; }

[[ $EUID -eq 0 ]] && { echo "No l'executis com a root (usa l'usuari ovos)."; exit 1; }

say "1/7 Paquets del sistema"
sudo apt-get update
sudo apt-get install -y build-essential git curl ca-certificates gettext-base alsa-utils \
  libasound2-dev portaudio19-dev libsndfile1 ffmpeg espeak-ng libespeak-ng1 swig libfann-dev sox python3.11 python3.11-venv

say "2/7 Descàrrega del repo"
AUTH=(); [[ -n "${GITHUB_TOKEN:-}" ]] && AUTH=(-H "Authorization: token $GITHUB_TOKEN")
curl -fsSL "${AUTH[@]}" "https://codeload.github.com/$REPO/tar.gz/refs/heads/$BRANCH" -o "$TMP/repo.tgz"
mkdir "$TMP/src" && tar -xzf "$TMP/repo.tgz" -C "$TMP/src" --strip-components=1

say "3/7 uv i entorn virtual"
command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"
[[ -d $VENV ]] || uv venv --python 3.11 "$VENV"
export VIRTUAL_ENV="$VENV" PATH="$VENV/bin:$PATH"
curl -fsSL "$CONSTRAINTS" -o "$TMP/constraints.txt"

say "4/7 Paquets OVOS (amb constraints alpha, mai pip install pelat)"
uv pip install --pre -c "$TMP/constraints.txt" ovos-messagebus \
  "ovos-core[lgpl,plugins,skills-essential,skills-internet,skills-extra]" \
  "ovos-dinkum-listener[extras,linux,onnx]" "ovos-audio[extras]" "ovos-phal[extras,linux]" \
  ovos-persona ovos_openai_plugin ovos-dialog-normalizer-plugin tflite_runtime \
  "ovos-stt-plugin-fasterwhisper==0.4.1a6" ovos_tts_plugin_piper ovos-ww-plugin-openwakeword \
  ovos-skill-alerts ovos-skill-date-time ovos-skill-naptime ovos-skill-volume \
  ovos-skill-wikipedia ovos-skill-fallback-unknown
uv pip install --no-deps "ovos-skill-weather==1.0.6"   # sense dependències: evita baixar workshop/bus-client
if pip check 2>/dev/null | grep -iE "workshop|bus-client|padacioso"; then
  echo "ERROR: conflicte de versions amb workshop/bus-client/padacioso. Atura't i revisa."; exit 1
fi

say "5/7 Configuració i parches del repo (còpia de seguretat a ~/iaia-backup-$STAMP)"
BK="$HOME/iaia-backup-$STAMP"; mkdir -p "$BK"
( cd "$TMP/src/home/ovos" && find . -type f ) | while read -r f; do
  if [[ -f "$HOME/$f" ]]; then mkdir -p "$BK/$(dirname "$f")"; cp -p "$HOME/$f" "$BK/$f"; fi
done
cp -rp "$TMP/src/home/ovos/." "$HOME/"
if [[ -n "${LLM_API_URL:-}" ]]; then sed -i "s|<URL_DEL_SERVIDOR_LLM>/v1|${LLM_API_URL}|g" "$HOME/.config/ovos_persona/iaia.json"; fi
if [[ -n "${LLM_API_KEY:-}" ]]; then sed -i "s|<API_KEY>|${LLM_API_KEY}|g" "$HOME/.config/ovos_persona/iaia.json"; fi
"$VENV/bin/python" -c "import json;json.load(open('$HOME/.config/mycroft/mycroft.conf'));json.load(open('$HOME/.config/ovos_persona/iaia.json'))"

say "6/7 Veu Piper catalana (upc_ona) i model Whisper base"
V="$HOME/.local/share/piper/voices/ca_ES-upc_ona-medium"; mkdir -p "$V"
H=https://huggingface.co/rhasspy/piper-voices/resolve/main/ca/ca_ES/upc_ona/medium
[[ -f $V/voice.onnx ]] || { curl -fsSL -o "$V/voice.onnx" "$H/ca_ES-upc_ona-medium.onnx"; curl -fsSL -o "$V/config.json" "$H/ca_ES-upc_ona-medium.onnx.json"; }
"$VENV/bin/python" -c "from faster_whisper import WhisperModel; WhisperModel('base', device='cpu', compute_type='int8')"

say "7/7 Serveis systemd d'usuari"
U="$HOME/.config/systemd/user"; mkdir -p "$U" "$HOME/.local/state/mycroft"
unit() { # nom, ordre, depèn
cat > "$U/$1.service" <<UNIT
[Unit]
Description=Iaia $1
After=${3:-network.target}
[Service]
ExecStart=$VENV/bin/$2
Restart=always
RestartSec=3
[Install]
WantedBy=default.target
UNIT
}
unit ovos-messagebus ovos-messagebus
unit ovos-skills ovos-core ovos-messagebus.service
unit ovos-listener ovos-dinkum-listener ovos-messagebus.service
unit ovos-audio ovos-audio ovos-messagebus.service
unit ovos-phal ovos-PHAL ovos-messagebus.service
systemctl --user daemon-reload
systemctl --user enable --now ovos-messagebus ovos-skills ovos-listener ovos-audio ovos-phal
sudo loginctl enable-linger "$USER" || true

say "Fet. Espera 40-60 s i prova:  ovos-say-to \"quina hora és\""
echo "Còpies de seguretat: $BK"
[[ -z "${LLM_API_KEY:-}" ]] && echo "Falta la clau del LLM: edita ~/.config/ovos_persona/iaia.json i reinicia ovos-skills."
