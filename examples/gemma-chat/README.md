# GemmaChat in Delphi and Lazarus

Download the Windows x64 SDK and the matching full model/Prepare kit from the
same [CrossPascal release](https://github.com/pisarev/crosspascal/releases).
Run **Prepare.cmd** from that kit to prepare its dependencies and open the
project folder. Open `GemmaChat.lpi` in Lazarus 4.8/FPC 3.2.2 or `GemmaChat.dproj`
in Delphi 13.2, build for Windows x64 and run it.

Both chat projects use the same full chat window. Select any supported
converted bundle by its `model.json`; the project name does not select its
architecture. CPU packages use system memory. CUDA packages need a matching
device, driver and sufficient memory.

See [Language chat controls](../language-shared/README.md) for loading,
ordered image/audio/video attachments, live sources, Stop, Finish, settings
and result export. PDF processing is available through the
[LanguageRun CLI](../language-run/README.md) and the native source API.

The [full bundle guide](../../docs/FULL-LANGUAGE-MODELS.md) lists all 11
Gemma/Qwen packages, their input types and contexts. Original GGUF/Safetensors
files are conversion inputs; choose a finished bundle to run the application.
Model files and native dependencies retain their own supplied terms.
