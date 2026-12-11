# Native language CLI

Build `LanguageRun.dproj` in Delphi or `LanguageRun.lpi` in Lazarus. Both projects enable `TVM_LAZY_INIT`; Lazarus also selects `-Mdelphiunicode`. The source supports the repository layout and the installed SDK layout.

The CLI uses the common language API. The [live media API](../../../crosspascal-tvm/docs/LANGUAGE-LIVE.md) is also available to native Pascal consumers. Select a prepared model folder and SDK folder explicitly:

```text
LanguageRun run --model=C:\Models\model --sdk=C:\CrossPascal --prompt="What is 8 * 7?" --sampling=greedy --tokens=0
LanguageRun inspect --model=C:\Models\model
```

`--tokens=0` removes the extra application token limit. The model context and available memory still apply. The result's `stop` field identifies why generation ended.

Use repeated `--image=FILE` options with `--prompt` to preserve image order. Alternatively, pass `--input=FILE` containing the complete `crosspascal.language.input.v1` object described in [LANGUAGE-INPUT-JSON.md](../../../crosspascal-tvm/docs/LANGUAGE-INPUT-JSON.md). This keeps the supplied source references, ordered parts and original coordinates. The common model API handles supported media; the CLI does not resize images or silently discard unsupported inputs.

Every command accepts `--output=NEWFILE`. Otherwise it writes one UTF-8 JSON document to stdout, followed by LF. File output is published atomically and never replaces an existing file. Errors are UTF-8 JSON on stderr, with exit code 1. `--help` lists all options.

The run result contains `result.original_report` and its UTF-8 SHA-256, together with structured metadata. `--history=EXISTING_FOLDER` stores the input and result. Retrieve entries using `history-read --history=FOLDER --id=ID` or `history-search --history=FOLDER --query=TEXT`. History stores source references, not copies of media files. A durable history entry remains available if a later output-file publication fails.

`--tools=FILE` validates proposed tool-call data against a registry. `proposal-check --tools=FILE --report=FILE` applies the same validation to a saved backend report. Neither command executes tools.

Ctrl+C and Ctrl+Break request cooperative cancellation in an attached console. For background work, use `--stop-file=PATH` and create that file to request a stop. The CLI only checks its presence and leaves it in place. A stop during model loading may be observed at a later backend checkpoint.

## PDF page results

The `pdf` command processes the selected document through the native PDF source. By default it gathers observations from the selected pages and returns one answer to the document question:

```text
LanguageRun pdf --model=C:\Models\model --sdk=C:\CrossPascal --document=C:\Documents\sample.pdf --renderer=C:\Tools\crosspascal_pdf_decode.exe --pdfium=C:\Tools\pdfium.dll --workspace=C:\Work --history=C:\History --prompt="Summarize this document." --sampling=greedy --tokens=0 --output=C:\Work\new-summary.json
```

The PDF renderer and its library are in `crosspascal-pdf/windows-x64/` in this SDK; use those paths in the command. The workspace and history folders must exist. `--first-page=0` and `--page-count=0` select every page by default. `--dpi=0` uses the native per-page raster profile. Tile width and height default to `0`, which adds no extra work-tile bound; positive values partition each page into covered fragments. `--native-text-limit=0` retains all extracted page text with the first fragment; a positive value sends it in exact code-point slices. The original PDF is kept, and source references and coordinates accompany each result.

The output summary contains the source state, accepted segment count, history location and typed `result` with the answer and its original report. `whole_original_source_model_analysis` records verified full-document analysis separately from reader EOF. Observations are stored before acknowledgement; a partial generation leaves the current input unaccepted. The final report retains the source references and checked page, region and text positions.

The default synthesis mode keeps its durable job state in a `pdf-answer-<profile>` folder inside the history directory. Use `--state=DIR` to select a separate job folder. Reopen the same source with the same model, SDK, prompt, preparation and generation options to verify accepted observations and reuse the saved answer. Workspaces may differ. The current CLI loads the model on reopening; a verified saved final needs no new inference. Keep the job state, history and original document together.

Use `--answer-mode=complete_parts` for individual segment answers, available through `history-search` and `history-read`; this mode does not use `--state`. A stored complete `eos` or `end_of_turn` result advances its segment. In either mode, cancellation and context/output boundaries remain explicit in the report.

Materialized page images and metadata are retained in the workspace by default so the stored input references remain available. Use `--keep-derived-files=false` to release accepted tile images explicitly. Existing history entries and the original PDF remain intact. The PDF source currently takes absolute local Windows drive paths, including extended drive paths.

## Live audio and journal replay

`live-audio` uses a model with a native audio encoder. Its state and history directories must exist. Replay an original capture journal with an explicit indication of whether its producer has finished:

```text
LanguageRun live-audio --model=C:\Models\model --sdk=C:\CrossPascal --journal=C:\Recordings\run\events.jsonl --journal-final=true --state=C:\Work\live-state --history=C:\History --prompt="Describe this audio segment." --sampling=greedy --tokens=0
```

Use `--journal-final=false` while an external producer is still running. Pending input keeps the consumer waiting. With `true`, a missing terminal event or incomplete journal row is reported as an error. A state directory belongs to one original journal. Resume with the same journal, state, model, prompt and generation options; accepted results are verified against history and skipped without generating them again. The profile also binds the native decoder, resampler, sample rate and audio window configuration.

To create a new capture, replace the journal options with `--capture-exe`, `--capture-dir`, `--session-id`, `--source-id` and either `--rtsp=URL` or `--device=lavfi|dshow|gdigrab` with `--device-input=TEXT`. The capture directory must exist and the state directory must be empty. `--device-option=KEY=VALUE` is repeatable. Network transport, timeout and reconnect options are listed in `--help`. Device input and network URL values are omitted from diagnostics and summaries.

`--finish-file=PATH` applies to an owned capture: creating it requests a graceful finish, joins the producer and drains the queued input. `--stop-file` or console cancellation keeps the current input unaccepted. A partial model report is still stored in history. `--max-segments=0` adds no accepted-segment count limit; a positive value stops after that many accepted results and retains the state for resuming.

The summary lists per-segment history IDs, actual stop reasons, acknowledgement state, restored receipts and epoch outcomes. The command analyzes the selected audio track. `--kind=av` preserves the other original streams and identifies them as unanalyzed by this command; `--allow-missing-audio=true` explicitly allows an epoch without audio. Original archives and journal files are retained.

## Live video windows

`live-video` uses a loaded model that accepts images and ordered inputs. It uses the same capture, journal, state, history, finish and stop controls as `live-audio`:

```text
LanguageRun live-video --model=C:\Models\model --sdk=C:\CrossPascal --journal=C:\Recordings\run\events.jsonl --journal-final=true --state=C:\Work\video-state --history=C:\History --frames-per-window=8 --prompt="Describe these video frames." --sampling=greedy --tokens=0
```

`--frames-per-window` is a positive batch size, defaulting to 8. Every decoded frame of the selected video stream is offered in order; a shorter last batch is retained. This setting changes segmentation, not the total number of frames or recording length. `--video-stream=N` selects an original stream index; otherwise the decoder selects the best video stream. Frame source positions and timestamps remain attached to the model input. Original packet archives are retained, and audio tracks are identified as unanalyzed by this command.

A state directory belongs to one journal and one route. Resume with the same model, SDK, prompt, generation options, frame batch size and stream selection. A complete result is stored in history before its receipt, saved progress and frame acknowledgement. Existing receipts are verified and reused. `--max-segments=N` pauses after N acknowledged windows; `0` adds no count limit. The summary reports individual window results and source outcomes separately.

For any live route, if its producer has exited without a terminal journal event, use the original journal with `--journal-final=false --recover-producer-lost=true`. Recovery records and verifies the available original prefix and an explicit producer-loss outcome. Keep the original journal, packet archives and packet indexes with the state and history directories.

## Joint live video and audio

`live-av` sends images and audio from the same original capture to a loaded model with native image and audio encoders and ordered inputs:

```text
LanguageRun live-av --model=C:\Models\model --sdk=C:\CrossPascal --journal=C:\Recordings\run\events.jsonl --journal-final=true --state=C:\Work\av-state --history=C:\History --frames-per-window=8 --prompt="Describe this video window and its audio." --sampling=greedy --tokens=0
```

It shares the capture, finish, stop, recovery and history controls above. The state and history folders must exist. Each state belongs to one original journal and one route; resume with the same model, SDK, prompt, generation options and source configuration.

`--video-stream=N` and `--audio-stream=N` select original stream indices; otherwise the decoder selects the best stream of each kind. `--allow-missing-audio=true` explicitly permits a source without audio and applies only when `--audio-stream` is omitted.

Audio cores and source timestamps determine joint windows. Every decoded frame and every audio core of the selected streams is offered once. Leading frames, gaps and tails remain in the input. `--frames-per-window` sets the batch size for frames without an assignable audio core; it does not limit the total frame count. Unknown or regressing timestamps remain attached to explicitly unresolved windows. Source positions and clock facts are recorded in each window's provenance.

The summary identifies the native audio route and per-window results. A complete result reaches history before its receipt, saved progress and acknowledgement. Partial results retain the held window for resuming. `--max-segments=0` adds no accepted-window count limit. Epoch outcomes report accepted video frames and audio windows, and original archives remain available.
