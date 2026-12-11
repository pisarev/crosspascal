# Language chat controls

GemmaChat and QwenChat use the same native window and `TLanguageModel` API.
The project names do not restrict the window to one model family. Select an
installed converted bundle by the folder containing `model.json`.

## First answer

1. Open the matching `.lpi` in Lazarus or `.dproj` in Delphi, build for Windows
   x64 and run it, or start its prepared executable.
2. In **Model**, use **Browse...** to choose the bundle. In **Settings**, check
   the installed SDK folder. Keep the SDK's repository/runtime folders together.
3. Click **Load model**. Read the capability line for the actual device,
   context and supported input types.
4. Keep **Files** selected for an ordinary request. Type in **Message**, then
   click **Generate**. **New tokens (0 = automatic)** and **Full context**
   remove the extra demo output allowance; the model and memory limits remain.
5. **Stop** requests cooperative cancellation. **Unload** releases the model.
   Reuse a loaded model for later requests; the ordinary file-mode chat does
   not automatically add earlier messages to the next request.

## Attach files

Choose **Image**, **Audio** or **Video**, then click **Attach...**. The list can
contain several attachments. **Up**, **Down** and **Remove** change their order
or remove the selected item. Attachments precede the message in list order.

Native audio requires an audio-enabled Gemma bundle. Qwen-VL accepts images,
including the video route, but does not acquire an audio encoder through this
window. **Allow video without soundtrack** requests the visual-only path for
an applicable video input. Unsupported media is reported explicitly.

The chat attachment selector has no PDF item. Use the native PDF source API
or the [LanguageRun PDF command](../language-run/README.md) for documents.

## Live input

Use the source selector for **Recording journal**, **RTSP stream**,
**Camera or microphone** or **Desktop video**. Select an analysis route:
**Audio**, **Video** or **Video + audio**. The latter needs a model with both
native audio and image support. Choose the capture/state/history folders in
**Settings** before starting.

For a recording journal, choose its existing `events.jsonl`. Set **Journal is
final** only after its writer has ended. Keep the journal and original packet
archives with the same job state when resuming. For a device, enter the Windows
camera/microphone name; for desktop capture, use `desktop` or a window title.

**Finish** ends the recording owned by this job, then analyses the queued
windows. **Stop** cancels the current operation and retains an unaccepted
window for recovery. **Window limit (0 = no limit)** controls the number of
accepted windows before pausing; it does not enlarge the model context.

## Results and settings

**Save result...** creates a new JSON result. Read its actual stop reason,
source coverage and acceptance state. Recording EOF and a complete model
answer are separate facts; a per-window answer is not a whole-recording answer.
Long live sessions retain full results in history even when the answer view
shows only a bounded amount of text.

Sampling, temperature, Top P, Top K, repetition penalty and seed are in
**Settings**. **Answer budget** is an output allowance, not a reasoning mode.
The [small console examples](../language-models/README.md) describe the options
and sequential ownership rules. The [CLI guide](../language-run/README.md)
provides concrete PDF, journal, history and tool-proposal commands.

See the [model input matrix](../../docs/MODEL-MODALITIES.md) and
[full bundle guide](../../docs/FULL-LANGUAGE-MODELS.md) before choosing a model.
