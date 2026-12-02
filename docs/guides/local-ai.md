# Local AI on home-desktop

LLMs (Ollama, with Open WebUI as a chat page) and image/video generation
(ComfyUI) on home-desktop's RTX 4070 (12 GB), used from either workstation over
the tailnet. Config:
[`ollama.nix`](../../hosts/common/optional/ollama.nix),
[`open-webui.nix`](../../hosts/common/optional/open-webui.nix),
[`comfyui.nix`](../../hosts/common/optional/comfyui.nix) and
[`opencode.nix`](../../home/max/opencode.nix) (the coding agent, both hosts).
Voice dictation ([`dictation.nix`](../../home/max/dictation.nix)) is separate:
it runs locally on each machine's own GPU.

| Service | URL | Notes |
|---|---|---|
| Ollama | `http://home-desktop:11434` | No auth — tailnet-only |
| Open WebUI | `http://home-desktop:8080` | The "AI Chat" app; single-user, no login — tailnet-only |
| ComfyUI | `http://home-desktop:8188` | No auth — tailnet-only |

Both need home-desktop on and on the tailnet. It's on WiFi, so there's no
Wake-on-LAN.

---

## 1. First switch (once)

Ollama's CUDA build and ComfyUI's CUDA torch come from `cache.nixos-cuda.org`
(Hydra doesn't build unfree CUDA). `nix.settings` only reach nix-daemon *after*
a switch, so the first one passes the cache by hand, or it compiles CUDA for an
hour or more:

```bash
sudo nixos-rebuild switch --flake /etc/nixos#home-desktop \
  --option extra-substituters https://cache.nixos-cuda.org \
  --option extra-trusted-public-keys cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=
```

Plain `nixup` from then on. The switch itself downloads ComfyUI's declared
models (~16 GB); Ollama's (~14 GB) download in the background afterwards
(`journalctl -fu ollama-model-loader`).

## 2. Checks

- [ ] `systemctl status ollama comfyui` — both running
- [ ] `ollama list` — `qwen3.5:9b` and `gemma4:12b-it-qat` present
- [ ] `ollama run qwen3.5:9b --verbose`, then `ollama ps` in another terminal:
      `100% GPU`, CONTEXT `32768`
- [ ] From framework: `curl http://home-desktop:11434/api/tags` answers
- [ ] "AI Chat" app opens from framework and answers with `qwen3.5:9b`
- [ ] `opencode` in a project on framework — replies come from
      `ollama/qwen3.5:9b`
- [ ] `http://home-desktop:8188` → Workflow → Browse Templates →
      "Flux.2 Klein text to image" → Run makes an image
- [ ] RAM at rated speed (anything spilled to RAM depends on it):
      `sudo dmidecode -t memory | grep -i speed` — Configured Memory Speed
      should be 5600 (XMP on), not 4800

---

## Using it

**opencode** (both hosts): run `opencode` in a project. `/models` switches
model, including to a hosted provider (`opencode auth login`) when the desktop
is off.

**Ollama directly**: `ollama run <model>` on the desktop, or
`OLLAMA_HOST=home-desktop ollama run <model>` from elsewhere. `--verbose`
prints the speeds: "prompt eval rate" is reading, "eval rate" is writing.

**ComfyUI**: the bundled templates (Workflow → Browse Templates) cover each
model family and name the files they need. Output lands in
`/var/lib/comfyui/output/`.

**Open WebUI** ("AI Chat" in the launcher): pick a model at the top. Its own
voice button won't work — the page is plain http, so the browser withholds the
microphone — but Super+Z dictation types into it like anywhere else.

## Voice dictation

Super+Z starts recording (a beep), Super+Z again stops and types the text at
the cursor; Super+Shift+Z cancels. Whisper large-v3-turbo (8-bit, 874 MB)
runs on the machine's own GPU through Vulkan, loading only for each
transcription, so it holds no VRAM in between and works offline.

Measured on framework's Arc B390 (2026-12-02), a 10-second sentence: 1.9 s to
transcribe, 2.8 s including the model load. The very first run takes ~6 s
while the GPU shaders compile. home-desktop's 4070 should be well under that.

- [ ] home-desktop: `systemctl --user status voxtype`; Super+Z in a text box
- [ ] framework: the same

`journalctl --user -u voxtype` shows each transcription and its timing.

## VRAM is shared

Ollama keeps a model loaded for 5 minutes after its last request, and so does
the game you're playing. Before a big ComfyUI job, `ollama stop <model>` (or
wait). While gaming, models get pushed into RAM and slow right down.

## Models

### LLMs (Ollama)

Speed is set by memory bandwidth: VRAM ~500 GB/s, DDR5-5600 ~70 GB/s. Anything
that doesn't fit in VRAM runs partly from RAM, and the whole model slows to the
RAM part's pace. At 32k context, about 8 GB of the 12 is left for weights.

These are estimates in tokens/s, not measurements; record the real ones here
once measured.

| Model | Size | Fits? | Writing speed | Use |
|---|---|---|---|---|
| `qwen3.5:9b` | 6.6 GB | GPU | ~50–70 | Installed; opencode's default |
| `gemma4:12b-it-qat` | 7.2 GB | GPU | ~40–55 | Installed; writing quality |
| `qwen3:14b` | 9.3 GB | Mostly | ~25–40 | All-rounder |
| `qwen2.5-coder:14b` | 9.0 GB | Mostly | ~25–40 | Code completion |
| `deepseek-r1:14b` | 9.0 GB | Mostly | ~25–40 | Reasoning (slow to answer) |
| `qwen2.5vl:7b` | 6.0 GB | GPU | ~50+ | Reads images |
| `qwen3-coder:30b` | 18.6 GB | Half in RAM | ~20–30 | MoE (~3B active): the best local coding agent here |
| `qwen3.5:35b-a3b` | 22.1 GB | Half in RAM | ~15–25 | MoE, general |
| `gpt-oss:20b` | 13.8 GB | Spills a bit | ~15–25 | |
| `devstral:24b`, `qwen3.5:27b` | 14–18 GB | Spill | ~4–8 | Dense: too slow for an agent |

Reading the prompt is compute-bound, and the CPU is far weaker than the GPU at
it. A model that spills can take a minute or more over opencode's first
15–20k-token prompt; later turns reuse it. If a spilled model is slower than
the table, try `/set parameter num_thread 8` in `ollama run` (P-cores only).

**Adding one**: append to `loadModels` in `ollama.nix` *and* to `models` in
`opencode.nix` (opencode only sees what the desktop has pulled). To try before
declaring: `ollama pull <tag>`. `syncModels` is off, so hand-pulled models
stay.

### Image and video (ComfyUI)

| Model | Status | Notes |
|---|---|---|
| FLUX.2 klein 4B | Declared | Apache-2.0, fast (~4 steps) |
| FLUX.3 klein | By hand | Newer; gated (HF login) and non-commercial licence |
| FLUX.1 dev | By hand | Quality reference; gated, non-commercial. Use a GGUF quant |
| SDXL | By hand | Older; biggest LoRA/fine-tune ecosystem, quick |
| LTX-2.3 | By hand | Video. 22B: 29.5 GB checkpoint + 9.5 GB encoder, so it streams from RAM — minutes per clip, not seconds |
| Wan 2.2 14B | By hand | Best video quality; ~20 min per 5 s 480p clip (GGUF + CPU offload) |

"By hand" means the file goes in `/var/lib/comfyui/models/<dir>/` (the
template says which dir), or through ComfyUI-Manager. To declare one instead,
add it to `models` in `comfyui.nix`. The hash is the file's LFS sha256 from the
Hugging Face API, so there's no need to download it first.

Custom nodes from the Manager can't `pip install` into the Nix environment. A
node whose Python deps are missing fails to load (`journalctl -u comfyui`); add
the deps to `extraPackages`.
