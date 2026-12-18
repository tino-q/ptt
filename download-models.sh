#!/bin/bash
set -euo pipefail

models="$HOME/Library/Application Support/PTT/Models"
fetch_model() {
    local repo="FluidInference/$1" revision="$2" precision="$3" dir="$models/$1"
    hf download "$repo" --revision "$revision" --local-dir "$dir" \
        --include "$precision/cohere_encoder_v3.mlmodelc/*" \
        --include "$precision/cohere_decoder_cache_external_v4.mlmodelc/*" \
        --include "$precision/vocab.json"
}
fetch_model cohere-transcribe-2.0-nano-coreml e7abe35295a4d6e7cea3d8c81655f7223f10b31f q8
fetch_model cohere-transcribe-2.0-coreml 3f6bb6d6f043ce1b3f642a1e879f3aea01ece01c f16
