# Language model inputs

Select a converted bundle containing its matching architecture, tokenizer and
media components. A family name or an image filename alone does not establish
multimodal support.

| Supplied full bundle | Native inputs | Context capacity |
| --- | --- | ---: |
| Gemma 3n E4B stock and Huihui, CPU/CUDA | Text, images, audio | 32,768 |
| Gemma 4 E4B, CPU/CUDA | Text, images, audio | 131,072 |
| Qwen2.5-VL 3B, CPU/CUDA | Text, images | 128,000 |
| Qwen3.8-27B Q4, CPU/CUDA | Text, images | 262,144 |
| Qwen3.8-27B BF16, CUDA | Text, images | 262,144 |

The Q4 CPU route remains experimental. Dense Qwen2/Qwen2.5 and Gemma 2 legacy
text profiles remain text-only. Their older converted contexts and adapters
are separate from the full bundles above.

The full Gemma 3n profiles contain a native vision plan and audio components.
Their image path preserves the source aspect ratio and uses the selected
bundle's encoder contract. A historical fixed 768-pixel image add-on is a
different profile; its dimensions are not a universal limit on these bundles.
Qwen2.5-VL and Qwen3.8 use their original vision weights and source-geometry
metadata. Image and audio tokens share the context with text and the answer.

## Files and ordered inputs

Both [chat projects](../examples/language-shared/README.md) accept an ordered
attachment list. Select **Image**, **Audio** or **Video**, then **Attach...**.
Use **Up**, **Down** and **Remove** to edit the list. The loaded bundle's
capability line identifies its native inputs. Unsupported media is rejected
explicitly; it is not silently omitted or transcribed by another model.

The [LanguageRun CLI](../examples/language-run/README.md) accepts repeated
`--image` arguments or a complete ordered input through `--input`. The
structured input preserves source IDs, original coordinates and timestamps.
The [small Pascal examples](../examples/language-models/README.md) focus on
lifecycle, generation and optional images; the common API also accepts the
complete structured input.

## Documents, video and live sources

PDF processing combines extracted text and rendered page images through the
document source API. Use the CLI's `pdf` command for the supplied PDF workflow;
the chat attachment selector does not provide a PDF item.

The video adapters decode the selected stream and retain frame order, source
positions and timestamps. Audio requires a model with its own audio encoder.
For a visual-only model such as Qwen, select the video route explicitly;
choosing Qwen does not add native audio capability.

For live input, the chat window provides **Recording journal**, **RTSP stream**,
**Camera or microphone** and **Desktop video**. Choose **Audio**, **Video** or
**Video + audio** according to the model and source. **Finish** ends an owned
recording and drains its queue. **Stop** requests cancellation and leaves an
unaccepted window available for recovery. The CLI exposes the same source
routes and durable journal/history controls.

A complete decode, source EOF, accepted window and whole-source model analysis
are different facts. Read the result's coverage and completion fields. A
short answer by itself does not establish analysis of a whole document or
recording. See the [full bundle guide](FULL-LANGUAGE-MODELS.md) for context and
output budgets and the [CLI guide](../examples/language-run/README.md) for the
concrete commands.
