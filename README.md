# PTT

PTT is a push-to-talk menu bar app for Apple silicon Macs. Hold **Fn/Globe**, speak, and release. PTT transcribes on your Mac and pastes the text where the cursor is when the result is ready. It does not press Return.

## Build and run

The app targets macOS 14 or later. To build it, install Xcode with Swift 6.2 or later and the [Hugging Face CLI](https://huggingface.co/docs/huggingface_hub/guides/cli) (`hf`).

```sh
git clone https://github.com/tino-q/ptt.git
cd ptt
make models
make run
```

`make models` downloads the two models to `~/Library/Application Support/PTT/Models/`. `make run` builds, signs, and opens `~/Applications/PTT.app`. After setup, dictation works offline.

## Dictate

1. Open **Settings** from the PTT microphone icon in the menu bar. Allow **Microphone** and **Accessibility**. Allow **Input Monitoring** if the Fn listener still needs access.
2. If Globe opens the emoji picker, open **System Settings > Keyboard** and set the Globe key action to **Do Nothing**.
3. Click a text field, hold Fn, speak, and release. Language detection is automatic. For short phrases, you can select **English** or **Spanish** in Settings.

Select **Transcribe 2 Nano** in the menu for speed, or **Transcribe 2 (2B)** for accuracy. Both use [FluidAudio](https://github.com/FluidInference/FluidAudio) and [Cohere's open weights](https://huggingface.co/CohereLabs/cohere-transcribe-2.0).

PTT keeps audio in memory and saves no transcript history. It uses the clipboard briefly to paste. A clipboard manager may retain that text.

## Tests

After `make models`, run `make test`. The tests check both models with English and Spanish speech, silence handling, and clipboard restoration. No user dictations or model weights are included.

The two test recordings are from [FLEURS](https://huggingface.co/datasets/google/fleurs) by Conneau et al., licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The WAVs are unchanged apart from their names. `english.wav` corresponds to `en_us-1852__row_000300` and `spanish.wav` to `es_419-1729__row_000047` in [Cohere's copy of the dataset samples](https://huggingface.co/CohereLabs/cohere-transcribe-2.0/tree/d076b09d8752ad0773161a63d879195acda18c6d/tests/audio).
