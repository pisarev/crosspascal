# Roadmap

The first milestone is a Windows x64 SDK with a model converter, runnable Pascal examples, and independent OpenCV and Leptonica components. The [capability matrix](CAPABILITIES.md) lists the profiles and checks for this release.

## Compilers and platforms

The next Windows x64 compatibility work covers Delphi 10.2 Tokyo, 10.3 Rio, 10.4 Sydney, 11 Alexandria, and 12 Athens. It also covers Free Pascal 3.2.3 and earlier Lazarus releases from 3.0 through 4.6. Each addition needs its own build and example checks.

Linux support is a separate goal for the native runtime, converter, and examples.

## Image processing and model inference

The SDK includes the first [PaddleOCR example](../examples/paddle-ocr/README.md) for CPU and NVIDIA CUDA. Develop the common interfaces for detection, segmentation, classification, and OCR. Extend the TVM backend with tested model profiles. BiRefNet provides background removal, and OmDet-Turbo provides detection from editable class names on CPU and CUDA. Next work covers the YOLO tasks and families in the model plan, followed by additional RT-DETR profiles and Grounded-SAM.

Continue MarkerLite from basic image processing toward a single application for loading, detection, segmentation, and OCR. Separate the core tensor interface from image adapters so text-only applications can use a smaller source set.

## Language models and other backends

Evaluate additional Qwen and Gemma profiles, larger context settings, and other precision options. Keep GPU architecture configurable for each build. Explore TensorFlow Lite, cuDNN, and medical imaging applications as separate work.

The full native TVM profiles cover Gemma 3n E4B stock and Huihui, Gemma 4 E4B, Qwen2.5-VL and Qwen3.8. Their applicable inputs include text and images, with native audio in the Gemma packages. Shared SDK adapters provide PDF, video and live source inputs. See the [full bundle guide](FULL-LANGUAGE-MODELS.md) and [implemented input profiles](MODEL-MODALITIES.md) for the model-specific components, contexts and resource scope.

The earlier Qwen2 dense-text and fixed-profile conversion routes keep their own declared inputs and limits. They are separate from the full native bundles. Shared media adapters do not add a native audio encoder to Qwen or turn a text-only profile into a vision model.

Further work includes broader checkpoint and projector coverage and validation of more context sizes and GPU targets. Declared context capacities and compiled targets do not establish physical acceptance of every package, request size or device.
