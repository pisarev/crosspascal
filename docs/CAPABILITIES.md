# Windows x64 capabilities

The early access SDK supports Delphi 13.2 and Lazarus 4.8 with FPC 3.2.2. Keep the repository folders from the same SDK together. See the [Windows setup guide](WINDOWS-EARLY-ACCESS.md) for installation and project paths.

| Route | Example | Verified result |
| --- | --- | --- |
| Pure Pascal geometry and sets | Geometry and DisjointSet | 541 and 9 checks passed, respectively, in both compilers |
| OpenCV image access | CrossCVHello | Pixel sum of 84 and 12 nonzero pixels in both compilers |
| OpenCV image resize | LoadResizeSave | The GUI opened a PNG and saved identical 640 × 480 outputs in both compilers |
| Document imaging | LeptonicaHello | A 256 × 96 grayscale gradient in both compilers |
| Interactive image processing | MarkerLite | The GUI opened a PNG and saved identical grayscale outputs in both compilers. The example also exposes Sauvola and Canny |
| Video I/O | Native OpenCV bridge | The FFmpeg backend wrote and read a test video |
| CUDA language generation | Converter and QwenChat | Convert a pinned Qwen2.5-Instruct model or a compatible local dense Qwen checkpoint for the detected or selected CUDA architecture. QwenChat supports configurable sampling, Auto answer budgets, a manual token limit, and Stop |
| CPU and CUDA vision | Converter and VisionModels | Five pinned profiles support classification or detection using the same example |
| CPU and CUDA YOLO | Converter and [YoloModels](../examples/yolo-models/README.md) | 115 profiles across seven typed tasks in size groups `n`, `s`, `m`, `b`, `l`, `x`, and `all`. For the 23 `n` profiles, Delphi/FPC CPU and CUDA `sm_89` interface, numerical, stride, Stop and recovery checks passed against the pinned references. The release notes report the results for the other size groups. |
| CPU and CUDA OCR | Converter and [PaddleOCR](../examples/paddle-ocr/README.md) | PP-OCRv5 Server finds and reads text regions. The Windows CPU and CUDA `sm_89` results matched the reference text on two photos. |
| CPU and CUDA background removal | Converter and [BiRefNet](../examples/birefnet/README.md) | The full SwinL HR800 model returns an original-size mask and transparent PNG. Native CPU and CUDA `sm_89` tensor checks passed on three photos against the pinned ONNX reference. |
| CPU and CUDA text-guided detection | Converter and [OmDet-Turbo](../examples/omdet-turbo/README.md) | Editable class names and a task instruction produce boxes and scores from a native CLIP encoder and trained Swin-Tiny detector. The example saves an annotated PNG or JSON. |
| Full Gemma 3n stock and Huihui | Converter, both chat forms and LanguageRun | CPU/CUDA text, images and native audio; 32,768-token bundle context; ordered inputs and shared media sources |
| Full Gemma 4 E4B | Converter, both chat forms and LanguageRun | CPU/CUDA text, images and native audio; 131,072-token bundle context |
| Full Qwen2.5-VL 3B | Converter, both chat forms and LanguageRun | CPU/CUDA text and images; 128,000-token bundle context |
| Full Qwen3.8-27B | Converter, both chat forms and LanguageRun | Q4 CPU/CUDA or original BF16 CUDA; text and images; 262,144-token bundle context. The Q4 CPU route remains experimental |
| Documents and live media | Common source API and LanguageRun; chat live controls | PDF page text/images, ordered video frames, applicable native audio, journal replay, Stop/Finish, saved source coverage and results |

Ready CUDA bundles cover `sm_75`, `sm_86`, `sm_89`, and `sm_120`, spanning GTX 1650 and RTX 20 through RTX 50 families. Prepare selects by compute capability and the selected model's free-memory requirement.

## Model profiles

The retained legacy Qwen2.5-Instruct bundles use FP32, batch size one, and a 64-token context and prefill chunk. Current compatible local-checkpoint conversion uses a 2,048-token context. The 0.5B and 1.5B models have 24 and 28 layers respectively. The converter detects the local CUDA architecture and also accepts a manually selected destination architecture. The application checks its CUDA device against the model bundle. The manual target was checked in Preview. Generation was checked for a build using the detected target.

CPU profiles include SqueezeNet 1.1, ResNet50, YOLO11n classification, YOLO11n detection, and RT-DETR R18vd. The companion source archive provides the matching inputs, exact source identities, and notices. Classifiers return ranked scores. Detectors return boxes, class IDs, and scores. Application results are scoped to the pinned profiles and tested inputs.

## Native setup

The compatible local dense Qwen2 profile retains its own conversion contract. Full language bundles use the architecture-specific contexts and media components listed in the [full guide](FULL-LANGUAGE-MODELS.md). A token setting of `0` removes the extra application cap; it does not remove the model's context or hardware requirements. Full maximum-context requests have not been physically tested for every bundle/device.

The loaded model retains weights across sequential requests. Both chat forms and the console API report actual input capabilities and reject unsupported media. Common adapters handle PDF, video and live input without inventing a native audio encoder for Qwen. Use the [input matrix](MODEL-MODALITIES.md) to choose a matching model and route.

The SDK installer builds OpenCV and Leptonica from their companion source assets. The ordinary online setup fetched the pinned native build inputs in a clean Windows SDK installation. The SDK uses pinned Apache TVM 0.26.0 and TVM FFI 0.1.14 inputs with the documented native thread-pool and Windows UTF-8 loader fixes. Exact DLLs, patches and source identities are recorded in the runtime provenance. See [model profiles and requirements](MODEL-PROFILES.md) for the scope of these checks.
