# Language model bundles

This guide describes the complete TVM language bundles. Choose the model
and backend before preparing its example.

Each package includes `CROSSPASCAL-README.md` with its own backend, native
inputs, declared context capacity and model-specific terms. Read that guide
when using a downloaded model archive. Any accompanying supplier model
card is preserved separately from the CrossPascal usage instructions.

| Model | CPU bundle | NVIDIA CUDA bundle | Native inputs | Bundle context capacity |
| --- | --- | --- | --- | --- |
| Gemma 3n E4B stock | Yes | Yes | Text, images, audio | 32,768 tokens |
| Gemma 3n E4B Huihui | Yes | Yes | Text, images, audio | 32,768 tokens |
| Gemma 4 E4B | Yes | Yes | Text, images, audio | 131,072 tokens |
| Qwen2.5-VL 3B | Yes | Yes | Text, images | 128,000 tokens |
| Qwen3.8-27B Q4 | Yes | Yes | Text, images | 262,144 tokens |
| Qwen3.8-27B BF16 | No supplied CPU bundle | Yes | Text, images | 262,144 tokens |

`Yes` means that a bundle is supplied. The multimodal profiles in this table
are reported as experimental by the current model-inspection API. Model
information also identifies the selected backend and context capacity.

The CPU and CUDA variants are separate packages. Q4 and BF16 describe the
stored model numbers. The CUDA targets available in a package are recorded
in its manifest; the target list can differ between models.

## Images, documents and media

The common input API preserves ordered text and media parts, source IDs,
original dimensions, page and frame positions, and source timestamps.
Several images can be supplied in one request.

PDF processing extracts page text and renders page images through the SDK
document adapters. Video processing supplies frames and applicable audio
through the media adapters. These adapters are part of CrossPascal; they
do not turn a text-only model into a vision model or add a native audio
encoder to Qwen.

For native audio input, select a corresponding Gemma package. Prepared
media, file input and live input use the same ordered request API. For
long inputs, inspect the saved completion reason and source coverage
instead of assuming that a displayed answer covers the entire source.

## Context and output budgets

Context includes the chat template, history, text, media tokens and the
answer. The capacity in the table belongs to the selected bundle; it is
not a fixed 1,024-token or 4,096-token limit shared by these packages.

Memory use depends on the model, backend and request. A declared context
capacity does not mean that every request of that size will fit on every
computer. Full maximum-context requests have not been physically tested
for every package and device.

`New tokens = 0` requests an automatic answer budget. It does not request
an infinite answer. Check the reported reason when an answer ends:
end-of-sequence, output budget, context budget, cancellation or an error.
Explicit limits selected in the application configuration still apply.

## Run an example

The EA026 Prepare scripts display the [binary component terms](https://github.com/pisarev/crosspascal-tvm/blob/early-access-026/licenses/BINARY-COMPONENT-TERMS.md)
before installing packages. Read the applicable supplier agreements, then type
**YES** to continue, or press Enter to cancel. For an unattended installation,
pass **-AcceptComponentTerms** to **Prepare.cmd** only after reading and agreeing
to those terms. Prepare records the accepted version and scope in
**prepare-result.json**; a CPU acceptance does not cover a later CUDA selection.
The NVIDIA conditions apply to the selected NVIDIA components, not to an
independent CPU model.

1. Use the supplied preparation guide and select the intended package and
   backend. Keep the matching SDK and model package together.
2. Open the corresponding Delphi or Lazarus project, or run its prepared
   executable. The chat window loads the selected converted bundle.
3. Add the applicable text and media, then start generation. Loading,
   preparing media and generating the answer are separate stages.
4. Use **Stop** to cancel the current work. For a live source, **Finish**
   requests normal end of input. Save the result when you need its source
   references, completion reason or coverage details.

The GUI examples are `GemmaChat` and `QwenChat`. They provide the file
attachment list and live-source controls. The offered image, audio and video
routes depend on the selected model. **Finish** belongs to live input;
**Stop** cancels the current task.

For PDF analysis and durable document history, use the `LanguageRun pdf`
example or the document API. PDF is not one of the chat window's attachment
types. `LanguageRun --help` lists the PDF, history and live-input commands.

For example, after preparing the matching SDK and Gemma 4 CPU bundle, set
the following paths to your own files and folders in PowerShell:

```powershell
$Sdk = 'C:\sdk'
$Model = 'C:\models\gemma4-cpu'
$Work = 'C:\work\document-example'
$Document = 'C:\data\document.pdf'
$History = Join-Path $Work 'history'
$State = Join-Path $Work 'state'
$Output = Join-Path $Work 'answer-001.json'
New-Item -ItemType Directory -Force -Path $Work, $History, $State | Out-Null
$Run = Join-Path $Sdk 'crosspascal/examples/language-run/bin/lazarus-win64/LanguageRun.exe'
$Renderer = Join-Path $Sdk 'crosspascal-pdf/windows-x64/crosspascal_pdf_decode.exe'
$Pdfium = Join-Path $Sdk 'crosspascal-pdf/windows-x64/pdfium.dll'
$Arguments = @(
    'pdf', "--model=$Model", "--sdk=$Sdk", "--document=$Document",
    "--renderer=$Renderer", "--pdfium=$Pdfium", "--workspace=$Work",
    "--history=$History", "--state=$State",
    "--output=$Output", '--prompt=Summarize the document.'
)
& $Run @Arguments
```

The example creates the workspace, history and state directories before starting.

Choose an unused `$Output` filename for each invocation, for example
`answer-002.json` for another run: existing output files are not overwritten.
Keep the document, history and state folders when reopening a saved task.
Read the JSON file selected by `$Output` for the answer, completion reason
and source coverage.
The PDF source reads the document's page text and rendered images; the
model still needs image and ordered-input support. Large CPU models can
need substantial RAM and preparation time, so choose the backend using
the package guide and the resources available on your computer.

The saved result distinguishes requested input, prepared media and model
output. A successful file decode or preparation stage alone does not prove
that the model analysed the whole source.


## A video file with Qwen2.5-VL

The Qwen2.5-VL example accepts an original video source through the ordered
input JSON. This example is for a finite video with no audio track. Qwen
does not have a native audio encoder. A video containing audio is refused
unless the application explicitly chooses an applicable visual-only route.
Do not silently remove audio when both picture and sound matter.

Set the paths below to the prepared Qwen2.5-VL CPU package and an original
video file. Choose unused input and output filenames:

```powershell
$Sdk = 'C:\sdk'
$Model = 'C:\models\qwen25-vl-3b-cpu'
$Work = 'C:\work\video-example'
$Video = (Get-Item -LiteralPath 'C:\data\original-video.avi').FullName
$InputFile = Join-Path $Work 'video-input-001.json'
$Output = Join-Path $Work 'video-answer-001.json'
New-Item -ItemType Directory -Force -Path $Work | Out-Null
if ((Test-Path -LiteralPath $InputFile) -or (Test-Path -LiteralPath $Output)) {
    throw 'Choose unused input and output filenames.'
}
$Request = [ordered]@{
    schema = 'crosspascal.language.input.v1'
    scope = 'requested'
    sources = @([ordered]@{
        id = 'video-original'; uri = $Video; kind = 'video'
        sha256 = (Get-FileHash -LiteralPath $Video -Algorithm SHA256).Hash.ToLowerInvariant()
    })
    parts = @(
        [ordered]@{
            id = 'video'; kind = 'video'; source_id = 'video-original'
            position = [ordered]@{}
        },
        [ordered]@{
            id = 'question'; kind = 'text'
            text = 'Describe what happens, in order.'
            position = [ordered]@{}
        }
    )
}
[IO.File]::WriteAllText(
    $InputFile, ($Request | ConvertTo-Json -Depth 8),
    [Text.UTF8Encoding]::new($false)
)
$Run = Join-Path $Sdk 'crosspascal/examples/language-run/bin/lazarus-win64/LanguageRun.exe'
$Arguments = @(
    'run', "--model=$Model", "--sdk=$Sdk", "--input=$InputFile",
    '--tokens=0', '--sampling=greedy', '--effort=full_context',
    "--output=$Output"
)
& $Run @Arguments
```

The empty `position` selects the whole finite video. The adapter decodes
all original frames to the end of the source, with their source positions
and timestamps. Long recordings may require more memory or context than
the selected model can supply; inspect the reported outcome and coverage
rather than assuming that a short answer proves complete analysis.

Qwen2.5-VL combines adjacent frames internally. Supplying every frame does
not guarantee that the model can identify every change between consecutive
frames. Very brief colour transitions can be described incorrectly even
when the input sequence is complete. Verify the interpretation against the
original material when accuracy for individual frames matters.

The saved JSON contains the requested source, model answer and media
preparation. Inspect the preparation's `source_sha256`, `decode_complete`,
`frame_count`, `frames` and `audio` fields, together with the answer's
completion reason. This file example does not start a camera, microphone,
desktop capture or continuous stream.

## Tool proposals and desktop integration

An application can describe its available tools to the model and validate
the proposed calls with `LanguageToolProposal`. Validation checks call names
and arguments against the supplied tool registry. The application decides
which operations to perform and supplies their results to the next request.
Desktop actions, filesystem operations and network access are implemented
by those application tools.

The `LanguageRun` example saves tool validation with its generation report
when `--tools` is supplied. Its report records `tools_executed: false`.
The `proposal-check` command validates an existing report against a tools
file. It does not run the proposed operations.

Use the document and media adapters to supply file contents. A filename
written as ordinary prompt text is only text; select the corresponding
file input or construct its ordered input parts through the API.

## Model and component terms

Keep each model's original license, notices and applicable use-policy
files with its package. CrossPascal's own source license does not replace
the terms of model authors or bundled third-party components.


## Try controlled live video

The public `LanguageRun live-video` command supports a producer, durable
history, `Finish` and `Stop`. This example uses FFmpeg's local `lavfi` test
source and the Qwen2.5-VL CPU bundle. It does not capture a camera, microphone
or desktop. The finite source produces four red frames. Model processing
may take longer than the source itself.

Set the SDK and model paths to your prepared installation, then run this
in PowerShell. The new working directory and both control paths are printed
before the blocking command starts.

```powershell
$Sdk = 'C:\sdk'
$Model = 'C:\models\qwen25-vl-3b-cpu'
$LiveRoot = Join-Path $env:LOCALAPPDATA ('CrossPascalLive-' + [Guid]::NewGuid().ToString('N'))
$LiveState = Join-Path $LiveRoot 'state'
$LiveHistory = Join-Path $LiveRoot 'history'
$LiveCapture = Join-Path $LiveRoot 'capture'
$FinishRequest = Join-Path $LiveRoot 'FINISH.request'
$StopRequest = Join-Path $LiveRoot 'STOP.request'
$LiveOutput = Join-Path $LiveRoot 'answer.json'
New-Item -ItemType Directory -Path $LiveRoot | Out-Null
New-Item -ItemType Directory -Path $LiveState, $LiveHistory, $LiveCapture | Out-Null
$Run = Join-Path $Sdk 'crosspascal/examples/language-run/bin/lazarus-win64/LanguageRun.exe'
$Capture = Join-Path $Sdk 'crosspascal-media/windows-x64/crosspascal_media_decode.exe'
Write-Host "Working directory: $LiveRoot"
Write-Host "Finish request: $FinishRequest"
Write-Host "Stop request: $StopRequest"
$LiveArguments = @(
    'live-video', "--model=$Model", "--sdk=$Sdk",
    "--state=$LiveState", "--history=$LiveHistory",
    "--capture-exe=$Capture", "--capture-dir=$LiveCapture",
    '--session-id=controlled-live-demo', '--source-id=controlled-red-source',
    '--device=lavfi', '--device-input=color=c=red:s=256x128:r=1:d=4',
    '--reconnect-delay-ms=3600000', '--frames-per-window=4',
    "--finish-file=$FinishRequest", "--stop-file=$StopRequest",
    '--prompt=Name the main color of these video frames. Answer with one color word.',
    '--tokens=0', '--sampling=greedy', '--effort=full_context', '--seed=0',
    "--output=$LiveOutput"
)
& $Run @LiveArguments
```

In a second PowerShell window, create the printed Finish request file to
end input normally. Replace the placeholder with the full path printed by
the first window:

```powershell
New-Item -ItemType File -Path 'PASTE THE PRINTED FINISH REQUEST PATH HERE' | Out-Null
```

For cancellation, create the printed Stop request file instead. Finish
drains captured input; Stop cancels the current work. Keep the working
directory: it contains the original capture, journal, history and receipts.

This route uses positioned frame inputs and mixed-source composition.
`frames-per-window` groups frames; it is not a total-frame limit. Inspect
the saved result's completion reason, per-window provenance and coverage.
An answer from one window does not assert analysis of an entire live source.
This controlled finite-source example does not establish indefinite device
capture, joint audio/video or real-time processing throughput.

The finite producer can end before you request Finish. Its saved source
closure remains partial. Check that coverage together with the completed
window receipts. Finish drains recorded input and preserves the original
closure record.


## Analyse a file containing both picture and sound

For native image and audio processing together, use a corresponding Gemma
bundle. The example below uses Gemma 4 CPU and a local video file. It keeps
both tracks in the request; it does not replace audio with a transcript.
Set the paths to your prepared SDK, model and source file.

```powershell
$Sdk = 'C:\sdk'
$Model = 'C:\models\gemma4-cpu'
$AvFile = 'C:\data\clip.avi'
$AvWork = Join-Path $env:LOCALAPPDATA ('CrossPascalAv-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $AvWork | Out-Null
$RequestPath = Join-Path $AvWork 'request.json'
$AnswerPath = Join-Path $AvWork 'answer.json'
$StopRequest = Join-Path $AvWork 'STOP.request'
$AvRequest = [ordered]@{
    schema = 'crosspascal.language.input.v1'
    scope = 'requested'
    sources = @([ordered]@{
        id = 'clip'
        uri = $AvFile
        kind = 'video'
        sha256 = (Get-FileHash -LiteralPath $AvFile -Algorithm SHA256).Hash.ToLowerInvariant()
    })
    parts = @(
        [ordered]@{ id = 'picture-and-sound'; kind = 'video'; source_id = 'clip'; position = @{} },
        [ordered]@{ id = 'question'; kind = 'text'; text = 'Summarize what is visible and audible in this clip.'; position = @{} }
    )
}
[IO.File]::WriteAllText($RequestPath, ($AvRequest | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
$Run = Join-Path $Sdk 'crosspascal/examples/language-run/bin/lazarus-win64/LanguageRun.exe'
$AvArguments = @(
    'run', "--model=$Model", "--sdk=$Sdk", "--input=$RequestPath",
    '--tokens=0', '--sampling=greedy', '--effort=full_context', '--seed=0',
    "--stop-file=$StopRequest", "--output=$AnswerPath"
)
& $Run @AvArguments
```

Keep `answer.json` with its source references, completion reason, prepared
video-frame rows and typed audio-window provenance. The result records the
selected streams and their source timestamps. Completion of selected tracks
does not assert that every track in a multitrack container was analysed.

Qwen does not provide a native audio encoder. The public native-video route
refuses a clip containing audio instead of silently dropping its sound.
Choose a native-audio Gemma bundle when both picture and sound matter.
The finite-file command above and the `live-av` command are separate routes;
the latter also manages producer journals, windows, Finish and Stop.

## Try live picture and sound together

Use an audio-capable model such as Gemma4 with the public `live-av` command.
This local test source produces two test-pattern frames and 0.4 seconds of
a 440 Hz tone. It records no camera, microphone or desktop. The short source
can end while the model is still processing; it does not measure continuous
streaming speed.

Set your installed SDK and Gemma4 CPU model paths below. Run the command in
one PowerShell window and use a second window for the printed control paths.
Each run creates a separate working directory.

```powershell
$Sdk = 'C:\sdk'
$Model = 'C:\models\gemma4-cpu'
$LiveRoot = Join-Path $env:LOCALAPPDATA ('CrossPascalLiveAV-' + [Guid]::NewGuid().ToString('N'))
$LiveState = Join-Path $LiveRoot 'state'
$LiveHistory = Join-Path $LiveRoot 'history'
$LiveCapture = Join-Path $LiveRoot 'capture'
$FinishRequest = Join-Path $LiveRoot 'FINISH.request'
$StopRequest = Join-Path $LiveRoot 'STOP.request'
$LiveOutput = Join-Path $LiveRoot 'answer.json'
New-Item -ItemType Directory -Path $LiveRoot | Out-Null
New-Item -ItemType Directory -Path $LiveState, $LiveHistory, $LiveCapture | Out-Null
$Run = Join-Path $Sdk 'crosspascal/examples/language-run/bin/lazarus-win64/LanguageRun.exe'
$Capture = Join-Path $Sdk 'crosspascal-media/windows-x64/crosspascal_media_decode.exe'
Write-Host "Working directory: $LiveRoot"
Write-Host "Finish request: $FinishRequest"
Write-Host "Stop request: $StopRequest"
Write-Host "Receipt directory: $(Join-Path $LiveState 'owner/results')"
$LiveArguments = @(
    'live-av', "--model=$Model", "--sdk=$Sdk",
    "--state=$LiveState", "--history=$LiveHistory",
    "--capture-exe=$Capture", "--capture-dir=$LiveCapture",
    '--session-id=controlled-live-av-demo', '--source-id=controlled-joint-source',
    '--device=lavfi', '--device-input=testsrc2=size=96x64:rate=5:duration=0.4[out0];sine=frequency=440:sample_rate=16000:duration=0.4[out1]',
    '--reconnect-delay-ms=3600000', '--frames-per-window=8',
    "--finish-file=$FinishRequest", "--stop-file=$StopRequest",
    '--prompt=Describe what you see and hear in this short video and audio window. Be brief.',
    '--tokens=0', '--sampling=greedy', '--effort=full_context', '--seed=0',
    "--output=$LiveOutput"
)
& $Run @LiveArguments
```

The printed receipt directory receives a JSON receipt after a complete
window result has been saved to history. For this demonstration, wait for
that receipt, then create the printed Finish request file using the command
in the preceding section. The running command then drains captured input,
exits normally and writes `answer.json`. To cancel instead, create its Stop
request file. Keep the working directory and its original capture, history
and receipts.

`--frames-per-window` sets the video-only batch size; audio cores and source
timestamps determine joint-window assignment. The captured source, supplied
window and completed turn have distinct scopes. A completed window is not
a declaration that an unlimited original source has been analysed.


The finite picture-and-sound producer can also end before Finish. Its input
journal is then marked partial even when a completed window answer has
been stored. Keep the captured media and coverage records with that answer.
Finish drains the stored windows and preserves the source closure record.

Use meaningful video and audio with known content to evaluate answer
accuracy. The pattern-and-tone fixture demonstrates the input and control
path; it has no promised model description.

## Validation and known limits

See [Release validation](RELEASE-VALIDATION.md) for the exercised input and
control paths and the limits of those checks. Model output still needs
verification against the supplied source material.
