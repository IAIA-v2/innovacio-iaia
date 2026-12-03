# syntax=docker/dockerfile:1
# Iaia (OVOS en catalán). Imagen reproducible a partir del repo IAIA-v2/innovacio-iaia.
# Build (desde la RAÍZ del repo clonado):
#   docker build -f Dockerfile -t iaia:latest .
# Run (necesita sonido; ver comentarios al final):
#   docker run -it --rm --device /dev/snd --group-add audio \
#     -e LLM_API_URL="<URL_DEL_SERVIDOR_LLM>/v1" -e LLM_API_KEY="<API_KEY>" iaia:latest
FROM python:3.11-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    UV_LINK_MODE=copy \
    TZ=Europe/Madrid

# Dependencias del sistema: audio (ALSA), compilación (algunos wheels), espeak-ng (catalán), ffmpeg
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential git curl ca-certificates gettext-base \
      alsa-utils libasound2-dev libasound2-plugins portaudio19-dev libsndfile1 \
      ffmpeg espeak-ng libespeak-ng1 swig libfann-dev libpulse0 sox \
    && rm -rf /var/lib/apt/lists/*

# Usuario "ovos" como en la Pi (rutas /home/ovos/... idénticas al repo)
RUN useradd -m -s /bin/bash -G audio ovos
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

USER ovos
WORKDIR /home/ovos
ENV VIRTUAL_ENV=/home/ovos/.venvs/ovos \
    PATH=/home/ovos/.venvs/ovos/bin:$PATH
RUN uv venv --python 3.11 $VIRTUAL_ENV

# Constraints alpha de OVOS (igual que el alias ovos-install de la Pi)
ARG CONSTRAINTS=https://github.com/OpenVoiceOS/ovos-releases/raw/refs/heads/main/constraints-alpha.txt
RUN curl -fsSL "$CONSTRAINTS" -o /home/ovos/constraints-alpha.txt

# 1) Núcleo y servicios OVOS
RUN uv pip install --pre -c /home/ovos/constraints-alpha.txt \
      ovos-messagebus \
      "ovos-core[lgpl,plugins,skills-essential,skills-internet,skills-extra]" \
      "ovos-dinkum-listener[extras,linux,onnx]" \
      "ovos-audio[extras]" \
      "ovos-phal[extras,linux]" \
      ovos-persona ovos_openai_plugin \
      ovos-dialog-normalizer-plugin \
      tflite_runtime

# 2) Plugins de voz (versiones usadas en la Pi)
RUN uv pip install --pre -c /home/ovos/constraints-alpha.txt \
      "ovos-stt-plugin-fasterwhisper==0.4.1a6" \
      ovos_tts_plugin_piper \
      ovos-ww-plugin-openwakeword

# 3) Skills. Weather 1.0.6 (formato antiguo ca-es) va SIN dependencias
#    para no bajar ovos-workshop/bus-client/padacioso (incidente del 2026-11).
RUN uv pip install --pre -c /home/ovos/constraints-alpha.txt \
      ovos-skill-alerts ovos-skill-date-time ovos-skill-naptime \
      ovos-skill-volume ovos-skill-wikipedia ovos-skill-fallback-unknown \
 && uv pip install --no-deps "ovos-skill-weather==1.0.6"

# 4) Voz Piper catalana (upc_ona, ~61 MB) en la ruta que usa mycroft.conf
RUN mkdir -p /home/ovos/.local/share/piper/voices/ca_ES-upc_ona-medium \
 && cd /home/ovos/.local/share/piper/voices/ca_ES-upc_ona-medium \
 && B=https://huggingface.co/rhasspy/piper-voices/resolve/main/ca/ca_ES/upc_ona/medium \
 && curl -fsSL -o voice.onnx "$B/ca_ES-upc_ona-medium.onnx" \
 && curl -fsSL -o config.json "$B/ca_ES-upc_ona-medium.onnx.json" \
 && cp voice.onnx ca_ES-upc_ona-medium.onnx && cp config.json ca_ES-upc_ona-medium.onnx.json

# 5) Pre-descarga del modelo Whisper "base" (evita descargar en el primer arranque)
RUN python -c "from faster_whisper import WhisperModel; WhisperModel('base', device='cpu', compute_type='int8')"

# 6) Overlay del repo: mycroft.conf, persona, wake word, sonidos y parches locales
#    (weather __init__ + locale ca-es, STT plugin parcheado, intents/dialogs ca-ES).
#    Se copia DESPUÉS de instalar para que sobrescriba los ficheros originales.
COPY --chown=ovos:ovos home/ovos/ /home/ovos/

# Comprobación de que no hemos degradado el stack (falla el build si hay conflictos graves)
RUN pip check | grep -iE "workshop|bus-client|padacioso" && exit 1 || true

# Entrypoint: sustituye URL y clave del LLM, valida JSON y arranca todos los servicios
COPY --chown=ovos:ovos docker/entrypoint.sh /home/ovos/entrypoint.sh
RUN chmod +x /home/ovos/entrypoint.sh \
 && mkdir -p /home/ovos/.local/state/mycroft

# Config ALSA mínima: usa la tarjeta por defecto (cambiar con ALSA_CARD si hace falta)
RUN printf 'pcm.!default { type plug slave.pcm "hw:0,0" }\nctl.!default { type hw card 0 }\n' > /home/ovos/.asoundrc

VOLUME ["/home/ovos/.local/state/mycroft", "/home/ovos/.local/share/mycroft"]
ENTRYPOINT ["/home/ovos/entrypoint.sh"]
