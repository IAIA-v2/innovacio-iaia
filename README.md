# Iaia

## Exemples d'ús

### Temps
- `Iaia, quin temps fa a Barcelona?`
- `Iaia, dona'm el pronòstic del temps de la setmana a Barcelona`

### Recordatoris
- `Iaia, avisa'm d'aquí a dos minuts`

### Consultes a la Iaia (LLM)
- `Iaia, com preparo un plat de macarrons?`

# Guia tècnica d'instal·lació i configuració d'OVOS Bookworm (català)

## Índex
1. Versió d’OVOS i imatge base
2. Política de backup (abans de qualsevol instal·lació)
3. Wake word i openWakeWord
4. STT: fasterwhisper i català
5. TTS: piper i veu catalana
6. Dialeg i normalització de text
7. Feedback sonor i limitacions
8. Persona i LLM remot
9. Llenguatge del sistema i pipeline d’intents
10. PHAL i skills
11. Arxius principals i problemes trobats
12. Annexos i enllaços

---

## 1. Versió d’OVOS i imatge base

Imatge base utilitzada: **[raspOVOS‑Bookworm arm64 offline – 2025‑06‑18](https://github.com/OpenVoiceOS/raspOVOS/releases/tag/raspOVOS-bookworm-arm64-offline-2025-06-18)**.  
Eina de gravació: **[Raspberry Pi Imager 1.8.4 estable](https://downloads.raspberrypi.com/imager/ )** (versió arxivada).

---

## 2. Política de backup (abans de qualsevol instal·lació)

Abans de qualsevol instal·lació o canvi de configuració cal crear una **còpia de seguretat completa** del sistema i 
validar el procediment de restauració. Aquesta regla s’aplica a **totes les seccions** d’instal·lació (STT, TTS, wake word, persona, skills, etc.).

### Punts de backup obligats

- Backup de la **imatge sencera** del sistema.
- Backup dels **fitxers de configuració d’OVOS** (`mycroft.conf` o equivalent).
- Backup dels **plugins i models** instal·lats localment.
- Backup dels **directoris de veus TTS** i registre d’arrencada.
- Recuperar‑se a aquest punt de referència cada cop que un canvi de `pip` o plugin trenqui el flux.

---

## 3. Wake word i openWakeWord

El sistema utilitza la **paraula d’activació (wake word)** `yaya`, detectada amb el plugin **`ovos‑ww‑plugin‑openwakeword`**, que no ve instal·lat per defecte. Aquest plugin requereix un model local `.tflite` entrenat explícitament.

### Entrenament del model `yaya`

- El model `yaya` es genera a partir del **notebook Colab de `openWakeWord`** (per exemple, el notebook de 
`training_models.ipynb`).
- El Colab és pensat principalment per a anglès, però gràcies a la brevetat del wake word (`yaya`) funciona bé en català.
- Temps d’entrenament i generació del model: entre **una i dues hores**, pot ser més segons la mostra i la configuració 
de la rutina de Colab.

### Instal·lació de `openwakeword` i `ovos‑ww‑plugin‑openwakeword`

```bash
# Actualitzar ovos i instal·lar el plugin de wake word openwakeword
ovos-update
ovos-install ovos-ww-plugin-openwakeword
``` 

O bé com alternativa amb pip install:

```bash
pip install ovos-ww-plugin-openwakeword
``` 

### Estructura de fitxers del model

El model generat s’ha de copiar al camí que tens definit, per exemple:

- `/home/ovos/.local/share/mycroft/openwakeword/models/yaya.tflite`

Aquesta és la ruta que s’ha d’indicar a la configuració de `hotwords`.

### Descart de Vosk per a wake word

- `Vosk` es va utilitzar inicialment com a **STT**, i per la detecció de wake word.
- El comportament de detecció amb Vosk era **inconsistent** i no adequat per a aquest rol.
- El sistema definitiu utilitza **`openwakeword`** per a detecció de wake word, que és més estable i controlable 
per a latència i llindar de detecció.

---

## 4. STT: fasterwhisper i català

El sistema utilitza el plugin **`ovos‑stt‑plugin‑fasterwhisper`** per a reconeixement de veu en català. 
Aquest plugin és multi‑idioma i, amb el model `small`, ofereix una qualitat adequada sense dependre de servidor remot.

### Comandaments de referència

El sistema OVOS ja disposa de fasterwhisper, però en cas que no, es pot instal·lar amb la següent comanda:

```bash
ovos-install ovos-stt-plugin-fasterwhisper
```

O bé com alternativa amb pip install:

```bash
pip install ovos-stt-plugin-fasterwhisper
```

Aquesta configuració és la base de referència per a STT en català. Qualsevol prova nova hauria d’aplicar‑se sobre un 
backup previ creat abans d’instal·lar el plugin o canviar el model.

---

## 5. TTS: piper i veu `ca_ES-upc_ona-medium`

El sistema utilitza el plugin **`ovos‑tts‑plugin‑piper`** amb la veu catalana `ca_ES‑upc_ona‑medium`, 
que forma part del catàleg oficial de Piper.

### Comandaments de referència per a la veu catalana

```bash
# Instal·lar el plugin Piper
ovos-install ovos-tts-plugin-piper
```

O bé com alternativa amb pip install:

```bash
# Instal·lar el plugin Piper
pip install ovos-tts-plugin-piper
```

```bash
# Crear el directori de la veu
mkdir -p ~/.local/share/piper/voices/ca_ES-upc_ona-medium/

# Descarregar el model .onnx
wget -O ~/.local/share/piper/voices/ca_ES-upc_ona-medium/voice.onnx \
  https://huggingface.co/rhasspy/piper-voices/resolve/main/ca/ca_ES/upc_ona/medium/ca_ES-upc_ona-medium.onnx?download=true

# Descarregar el fitxer de configuració
wget -O ~/.local/share/piper/voices/ca_ES-upc_ona-medium/config.json \
  https://huggingface.co/rhasspy/piper-voices/resolve/main/ca/ca_ES/upc_ona/medium/ca_ES-upc_ona-medium.onnx.json?download=true
```

Aquesta és la configuració de referència per a la síntesi de veu en català.

---

## 6. Dialeg i normalització de text

El sistema utilitza el plugin **`ovos‑dialog‑normalizer‑plugin`** per a transformar el text abans que arribi a TTS. 
Aquest plugin només cal habilitar‑lo; no requereix configuració addicional.

Aquesta línia habilita el plugin i permet substituir símbols per a unes paraules més naturals en la síntesi de veu.

#### Modificació de la skill `ovos‑skill‑weather`

La skill de meteorologia original enviava símbols com `,` i `.` a la TTS, cosa que produïa una pronunciació poc neta. 
Per a resoldre‑ho, el codi de la skill ha estat modificat per convertir:

- `,` → `"coma"`
- `.` → `"punt"`

Aquest canvi assegura que la temperatura i les mesures es pronuncien clarament, modificant la pronunciació de les 
unitats de mesura, (per exemple per 32.5ºC) passant de "325ºC" a 32 coma 5ºC".

Arxiu modificat:
```
/home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_weather/__init__.py
```

---

## 7. Feedback sonor i limitacions

El sistema de so ha tingut problemes amb alguns plugins, que no poden gestionar correctament l’entrada i sortida de 
sons simultànies. Actualment, **l’únic feedback de so que funciona de manera estable** és el de detecció de wake word, configurat als fitxers definits a `sounds`.

Qualsevol intent de definir àudio addicional (per exemple, per a confirmacions de skills) hauria de ser provat 
exhaustivament per evitar interferències amb el micròfon i la síntesi de veu.

---

## 8. Persona i LLM remot

El component de persona `iaia` connecta amb un **LLM remot allotjat per un altre equip** de la vostra organització. 
Aquesta integració requereix configuració explícita i un **system prompt** que s’afegeix a les peticions.

### Comportament de la persona i el LLM

- El sistema intenta resoldre la consulta amb skills locals.
- Si no hi ha resolució, deriva la petició al **fallback de persona** cap al LLM remot.
- El sistema aplica un **system prompt** (no visible per l’usuari final) a cada petició, per mantenir el context 
empresarial i de seguretat.

El valor de `endpoint` és privat i ha de coincidir amb el servei exposat per l’equip de LLM.

### Ubicació de la configuració de Persona

```
/home/ovos/.config/ovos_persona/iaia.json
```

---

## 9. Llenguatge del sistema i pipeline d’intents

El sistema està configurat per treballar en català (`ca-es`) a tot el pipeline d’intents, sense referència explícita a 
cap “versió de configuració” particular; el comportament es deriva directament del fitxer de configuració compartit.

Aquest pipeline gestiona intents, comunica amb el LLM i retorna la resposta via TTS en català. Cada canvi d’aquesta zona 
cal fer‑se sobre un backup previ del sistema.

---

## 10. PHAL i skills

El sistema deshabilita alguns components de maquinari no necessaris i aplica una política de **blacklist de skills** 
per mantenir‑lo estable i senzill.

Només les skills bàsiques de meteorologia i alertes són efectives; la resta de resolucions es fa a través de la 
**persona i el LLM**.

---

## 11. Arxius principals i problemes trobats

### Arxiu de configuració del sistema OVOS
`/home/ovos/.config/mycroft/mycroft.conf`

### PiperTTS no pronuncia la primera paraula
Al arxiu de configuració del sistema, hem afegit un retard de mig segon a la secció `ovos-tts-plugin-piper`.

### Script d'OVOS persona (modificació per stop word)
`/home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_persona/__init__.py`

### Script de la skill 'weather' i puntació amb PiperTTS
`/home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_skill_weather/__init__.py`

Degut a que PiperTTS fa servir els simbols de puntuació per fer pauses, en comptes de dir "32.5ºC" pronunciava "325ºC", 
per aquest motiu hem afegit un script que fa "parse" als texts, convertint els simbols en paraules:

### Stop intents (frases de la stop word)
La stop word ara és part del sistema, i resideix al `ovos-core`. El sistema tenia arxius .intent preconfigurats, 
però el format que el seu script principal cerca son amb format d'extensió .voc a la següent ubicació:

`/home/ovos/.venvs/ovos/lib/python3.11/site-packages/ovos_core/intent_services/locale/ca-es/*.voc`

### Persona `iaia`: nom del plugin
Amb `ovos_openai_plugin` 2.x el motor de xat es registra com a **`ovos-chat-openai-plugin`** (abans `ovos-solver-openai-plugin`).
Amb el nom antic, `skills.log` mostra `Failed to load 'iaia': 'ovos-solver-openai-plugin' not installed` i cada consulta acaba a
`fallback-unknown` (`configured default persona is invalid`). L'arxiu `iaia.json` d'aquest repositori ja fa servir el nom nou.
Cal omplir `api_url` i `key` (són privats i no es pugen al repositori).

### Skill d'alertes (temporitzadors)
- `.../ovos_skill_alerts/locale/ca-ES/intent/create_timer.intent`: frases corregides i noves variants
  ("posa/programa un temporitzador", "avisa'm d'aquí a {duration}").
- `.../ovos_skill_alerts/locale/ca-ES/dialog/expired_timer.dialog`: la traducció original deia "està corrent" en acabar,
  i semblava un avís abans d'hora. Ara diu "ha acabat" / "s'ha esgotat".
- `~/.config/mycroft/skills/ovos-skill-alerts.openvoiceos/settings.json`:
  - `timeout_min: 0.25`: la skill repeteix l'avís cada ~20 s mentre duri aquest temps; amb 0.25 avisa un sol cop.
  - `sound_timer` / `sound_alarm` apunten als `.wav` que porta el paquet.
  - Amb `speak_timer: true` la skill només parla i no reprodueix cap so.

### Fitxers modificats que no són en aquest repositori
Les modificacions de `ovos_skill_weather/__init__.py`, `ovos_persona/__init__.py` i `ovos_core/.../ca-es/*.voc`
de la versió anterior es van perdre en actualitzar els paquets amb pip (els fitxers instal·lats coincideixen amb
l'original). No s'han inclòs perquè el codi antic no és compatible amb les versions actuals.

## 12. Annexos i enllaços

Tots els fitxers de configuració i recursos es documenten a continuació, quan el llicència ho permet.

### Fitxers i enllaços de referència

- **Imatge raspOVOS Bookworm 2025‑06‑18**  
  https://github.com/OpenVoiceOS/raspOVOS/releases/tag/raspOVOS-bookworm-arm64-offline-2025-06-18

- **Raspberry Pi Imager 1.8.4 estable**  
  https://downloads.raspberrypi.com/imager/

- **Piper voices – català `ca_ES‑upc_ona‑medium`**  
  https://huggingface.co/rhasspy/piper-voices/tree/main/ca/ca_ES/upc_ona/medium

- **Projecte `openWakeWord` (Colab i models)**  
  https://github.com/dscripka/openWakeWord

- **Plugin `ovos‑tts‑plugin‑piper`**  
  https://github.com/OpenVoiceOS/ovos-tts-plugin-piper

- **Plugin `ovos‑stt‑plugin‑fasterwhisper`**  
  https://github.com/OpenVoiceOS/ovos-stt-plugin-fasterwhisper

- **Documentació tècnica d’OVOS (pipelines i plugins)**  
  https://openvoiceos.github.io/ovos-technical-manual/

---

# Instal·lació ràpida

## Opció A: script (Raspberry Pi / Debian Bookworm, usuari `ovos`)

```bash
curl -fsSL https://raw.githubusercontent.com/IAIA-v2/innovacio-iaia/main/install.sh | \
  LLM_API_URL="<URL_DEL_SERVIDOR_LLM>/v1" LLM_API_KEY="<API_KEY>" bash
```

Fa: paquets del sistema, entorn `~/.venvs/ovos`, OVOS amb les constraints alpha (sense `pip install` pelat), skill del temps amb `--no-deps`, comprovació que no baixa `ovos-workshop`/`ovos-bus-client`/`padacioso`, còpia de la configuració i dels parches d'aquest repo (amb còpia de seguretat a `~/iaia-backup-<data>`), veu Piper, model Whisper `base` i serveis `systemd --user`. Si el repo és privat, afegeix `GITHUB_TOKEN=<TOKEN>`.
Després: espera 40-60 s i prova `ovos-say-to "quina hora és"`.

## Opció B: Docker

```bash
git clone https://github.com/IAIA-v2/innovacio-iaia && cd innovacio-iaia
docker build -t iaia .
docker run -it --rm --device /dev/snd --group-add audio \
  -e LLM_API_URL="<URL_DEL_SERVIDOR_LLM>/v1" -e LLM_API_KEY="<API_KEY>" iaia
```

Nota: l'àudio dins el contenidor usa ALSA (`hw:0,0`); pot caldre ajustar-ho. Ni l'script ni el Dockerfile s'han provat encara en una màquina neta. Les claus mai s'han de pujar al repo.
