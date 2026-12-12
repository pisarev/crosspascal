# Release validation

This document describes the checks recorded for the EA026 TVM bundles.

## Model input checks

The original image cases have been exercised for all eleven supplied model
variants: five CPU variants and six NVIDIA CUDA variants. The applicable
Gemma variants have also processed original audio through their native
audio encoders. The saved checks retain the complete input and output token
sequences and their completion reason. These checks cover the recorded
inputs; they are not a claim of accuracy for every possible input.

| Package family | CPU | NVIDIA CUDA | Exercised original inputs |
| --- | --- | --- | --- |
| Gemma 3n E4B stock | Yes | Yes | Images and native audio |
| Gemma 3n E4B Huihui | Yes | Yes | Images and native audio |
| Gemma 4 E4B | Yes | Yes | Images and native audio |
| Qwen2.5-VL 3B | Yes | Yes | Images |
| Qwen3.8-27B Q4 | Yes | Yes | Images |
| Qwen3.8-27B BF16 | No supplied CPU package | Yes | Images |

CPU and CUDA packages have distinct implementations and manifests. A check
of one package is not evidence that another backend ran. Retained evidence
is reused only where the relevant source and runtime dependencies match.

## Documents, video and live input

The document route has processed a complete controlled two-page PDF with
Gemma 4 CPU, saved both page results and reopened its durable history.
A finite file with both picture and sound has also been processed through
the common adapters without replacing its sound with a transcript.

The finite-video checks retain the original decoded RGB values, frame
positions and timestamps. A four-frame, two-group colour case produced the
expected answer. A separate two-frame case produced incorrect colours.
The latter result is preserved as an accuracy limitation. Matching a
reference model on the same prepared tensors does not establish parity
with that reference model's default preprocessing.

Controlled live-source checks exercise completed window receipts, saved
history, Finish and cooperative Stop. The source can reach end-of-file
before Finish; its original partial closure record is retained. These
finite sources do not establish indefinite camera or microphone capture,
continuous real-time throughput or complete understanding of every frame.
The small synthetic pattern-and-tone fixture checks the input and control
path; its model description is not accepted as an accuracy result.

## Context and resources

The declared context belongs to the model package. The application does
not impose the old common 1,024-token limit on these bundles. Zero for
the answer budget selects the automatic policy; it does not mean an
infinite answer or unlimited memory.

Context planning, resource refusals and the CPU key/value storage lifecycle
have been exercised with both Free Pascal and Delphi. Those small checks
do not prove a maximum-size neural request. A separate actual Qwen2.5-VL CUDA request supplied all 3,644 prompt tokens,
recalled the word from its first sentence and ended naturally after three
output tokens. The check retained the complete input and output sequences
and allocated a 4,096-token cache. Its explicit 16-token answer budget was
a test setting, not an application limit. Maximum context on every package
and device, recovery from every operating-system out-of-memory condition
and performance comparisons are not claimed.

## Tools and application actions

The SDK validates tool proposals against an application's registry. The
LanguageRun example records that the proposed tools were not executed.
Applications must implement the actual filesystem, desktop and network
operations and decide whether to perform each operation. A model answer
containing a filename or a command does not itself read a file or control
the computer. This release candidate does not include the separate
non-TVM CrossPascal Engine or claim an accepted autonomous agent system.

## IDE and chat examples

An external project was built and run in both Lazarus and Delphi. Both
projects produced the expected CPU results using the selected runtime
libraries.

A GemmaChat check used the Gemma 4 CUDA bundle with an image and an audio
file. The chat window loaded the model, generated an answer through its
natural end, saved the result, and unloaded the model. The saved result
retains the completion reason and source references.

## Other packages

The existing computer-vision models and the default YOLO Pose route are
unchanged. Their prior acceptance is retained after comparing the relevant
dependencies.

PaddleOCR-VL and GLM-OCR are separate unfinished work. Their earlier
limited demonstrations are not two additional ready model packages.
