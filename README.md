# CrossPascal

For a first run, use the [Prepare.cmd quickstart](docs/PREPARE-EXAMPLES.md) to download the dependencies and sample data automatically.

CrossPascal gives Object Pascal applications image processing, geometry, and local model inference. The Windows x64 early access SDK brings together five repositories, a native desktop model converter, and Delphi and Lazarus examples.

## Get started

1. Open [CrossPascal Releases](https://github.com/pisarev/crosspascal/releases) and select the Windows x64 early access release. Download the SDK and the companion assets listed in its release notes. The GitHub source ZIP contains only the source of one repository.
2. Extract the SDK into a writable directory such as `C:\CrossPascal`. Keep the five repository folders together.
3. Follow the [Windows setup guide](docs/WINDOWS-EARLY-ACCESS.md) for the dependencies and example projects. Use Delphi 13.2 or Lazarus 4.8 with FPC 3.2.2 and build for Windows x64.

Try the Geometry and DisjointSet projects first if you want examples with no external runtime. For images, Prepare downloads the ready OpenCV or Leptonica runtime and sets the example paths. The matching source assets remain available for rebuilding.

## Run a model locally

The supplied language and vision models run through native TVM from Pascal. Open `CrossPascalConvert.exe` to build a bundle from an original checkpoint. Choose a profile, the source and a new output folder, then use **Preview** and **Build**. The [converter guide](https://github.com/pisarev/crosspascal-convert/blob/main/INSTALL.md) lists the supported formats and Windows and CUDA toolchains. Inference and conversion run without Python.

For CPU vision, run the VisionModels preparation script to download the ready model bundles and libraries. The profiles cover SqueezeNet 1.1, ResNet50, YOLO11n classification, YOLO11n detection, and RT-DETR R18vd.

For text in photos, try [PaddleOCR](examples/paddle-ocr/README.md). The example detects text regions, reads each crop and saves UTF-8 text or JSON with region coordinates and confidence scores. Windows x64 CPU and NVIDIA CUDA bundles are available.

For background removal, try [BiRefNet](examples/birefnet/README.md). It displays the original image beside a transparent preview or mask and saves an original-size PNG. The full SwinL HR800 model runs on CPU or NVIDIA CUDA.

For detection from your own class names, try [OmDet-Turbo](examples/omdet-turbo/README.md). Enter the objects you want to find, open an image, and save an annotated PNG or JSON report. The CLIP text encoder and Swin-Tiny detector run natively on CPU or CUDA.

For YOLO, try [YoloModels](examples/yolo-models/README.md). It provides 115 profiles for classification, object detection, instance segmentation, pose, oriented detection, semantic segmentation, and depth estimation. Windows x64 CPU and NVIDIA CUDA bundles are available. Model files retain their upstream terms; see [model provenance](docs/yolo/MODEL-PROVENANCE.json).

The ready CUDA bundles cover compute capabilities `sm_75`, `sm_86`, `sm_89`, and `sm_120`, spanning GTX 1650 and RTX 20, 30, 40, and 50 families. Prepare reads the installed device and selects a matching bundle. See [Prepare and run](docs/PREPARE-EXAMPLES.md) for each model's memory requirements.

The full language bundles provide Gemma 3n E4B stock and Huihui, Gemma 4 E4B, Qwen2.5-VL 3B and Qwen3.8-27B Q4/BF16. Gemma packages accept native text, images and audio; the Qwen-VL packages accept text and images. CPU and CUDA packages are separate; BF16 is supplied for CUDA. See the [full bundle guide](docs/FULL-LANGUAGE-MODELS.md) for contexts, input types and resource scope.

Both chat projects use the same [full chat controls](examples/language-shared/README.md): ordered image/audio/video attachments, live sources, Stop, Finish and result export. The [LanguageRun CLI](examples/language-run/README.md) also exposes structured input, PDF processing, persistent history and live journal replay. These are native Pascal/TVM routes; no server is required. Common document and media adapters preserve source references and report what was actually analysed.

For short console programs, start with [Language models in a few Pascal calls](examples/language-models/README.md): load, configure, generate, stream, reuse, attach an image, and unload.

## Projects

| Project | What it provides |
| --- | --- |
| CrossPascal | Pascal algorithms, image adapters, and runnable examples |
| [CrossPascal Converter](https://github.com/pisarev/crosspascal-convert) | Native checkpoint import and TVM graph compilation |
| [CrossPascal TVM](https://github.com/pisarev/crosspascal-tvm) | Native Pascal TVM and DLPack interfaces, model helpers, and runtime setup |
| [CrossPascal OpenCV](https://github.com/pisarev/crosspascal-opencv) | Pascal bindings, a native bridge, image processing, and video I/O |
| [CrossPascal Leptonica](https://github.com/pisarev/crosspascal-leptonica) | Pascal bindings and helpers for scans and document images |

See [capabilities](docs/CAPABILITIES.md), [model profiles and requirements](docs/MODEL-PROFILES.md), and the [roadmap](docs/ROADMAP.md).

## License

Original CrossPascal code and documentation use the [MIT license](LICENSE). Third-party code, tools, and model files retain their own terms. See [license scope](docs/LICENSE-SCOPE.md).
