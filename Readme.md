*Voicebox** is a local, push-to-talk voice assistant designed for smart mirrors, desks, and always-on home setups.  
It runs fully offline for speech recognition and response generation, using local models and native macOS tools.

No cloud dependency. No accounts. No telemetry. All local!

---

## Features

- 🎙 Push-to-talk (SPACE to start / stop)
- 🌐 Explicit language mode: English / Japanese / Auto
- 🧠 Local LLM via Ollama
- 📝 Local speech-to-text via whisper.cpp
- 🔊 Native macOS text-to-speech
- 📊 Audio-reactive voice pulse (visual feedback)
- 🧩 Modular architecture (easy to extend)

---

## Supported Languages

- **English**
- **Japanese**

Language selection is explicit and reliable:

./voicebox.sh -en
./voicebox.sh -ja
./voicebox.sh -auto


## Requirements (macOS)

- macOS (Apple Silicon or Intel)
- Homebrew
- Python 3
- ffmpeg
- whisper-cpp
- ollama with gemma3:1b

Install dependencies:
brew install ffmpeg whisper-cpp


## Models

### Whisper (Speech-to-Text)

Download a **multilingual** model (required for Japanese):

cd "$(brew --prefix)/share/whisper-cpp/models"
curl -LO https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin


> Do **not** use `*.en.bin` models if you want Japanese support.


### Ollama (LLM)

Start Ollama:

`ollama serve`

Pull a lightweight model:

`ollama pull gemma3:1b`

You can substitute any Ollama-compatible model.

## Setup

Clone the repo:

`git clone https://github.com/LuckyPrompts/voicebox.git cd voicebox`

Make executable:

`chmod +x voicebox.sh`

(Optional) Edit configuration:

`nano config.env`

## Run

`./voicebox.sh -en ./voicebox.sh -ja ./voicebox.sh -auto`

Enable debug output:

`DEBUG=1 ./voicebox.sh -en`

---

## Usage

1. Run Voicebox
2. Press **SPACE** to start recording
3. Speak clearly
4. Press **SPACE** again to stop
5. Voicebox responds with audio + visual pulse

## Project Structure

`voicebox.sh        # Entry point config.env         # Configuration (safe defaults) lib/   audio.sh         # Microphone & recording   stt.sh           # Speech-to-text + language routing   llm.sh           # LLM prompt & response handling   tts.sh           # Text-to-speech + pulse   ui.sh            # Terminal UI / meters   util.sh          # Shared utilities`

---

## Design Philosophy

- Local-first
    
- Explicit over “magic”
    
- Small, inspectable scripts
    
- Easy to fork and modify
    
- Suitable for smart mirrors and kiosks
    

This is intended as a **foundation**, not a black box.

---

## Roadmap

- Wake-word support (always-listening mode)
- Visual indicators for language / mode
- Additional languages
- Linux support (PulseAudio / PipeWire)
- Smart mirror UI integration
- Configurable personalities

---

## License

MIT License

---

## Credits

Built using:

- whisper.cpp
- Ollama
- FFmpeg
- macOS TTS  
EOF


