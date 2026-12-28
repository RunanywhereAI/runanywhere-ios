//
//  ModelCatalogBootstrap.swift
//  RunAnywhereAI
//

import Foundation
import RunAnywhere
import os

// MARK: - Model Catalog Bootstrap
//
// Mirrors Android `ModelBootstrap.seedCuratedCatalog` and Flutter
// `_registerModulesAndModels()`. Uses the canonical `RunAnywhere.models.register`
// async public API including multi-file and archive-with-structure registrations.
// Safe to re-run on every cold launch — commons merges runtime fields on
// re-registration (see `register_model_from_url.cpp` header).
enum ModelCatalogBootstrap {
    private static let logger = Logger(
        subsystem: "com.runanywhere.RunAnywhereAI",
        category: "ModelCatalogBootstrap"
    )
    @TaskLocal private static var mlxCatalogEnabled = false

    static func registerAll(mlxRegistered: Bool) async {
        await $mlxCatalogEnabled.withValue(mlxRegistered) {
            await registerCatalog()
        }
    }

    private static func registerCatalog() async {
        logger.info("Registering modules with their models...")

        #if canImport(LlamaCPPRuntime)
        // LFM2.5-230M on the CPU. Q4_K_M, not the fractionally smaller Q4_0
        // (149 MB vs 153 MB): 4 MB buys K-quant mixed precision on the
        // attention/embedding tensors, and Q4_K_M is the quantization every
        // other GGUF row in this catalog uses.
        await registerLLM(
            id: "lfm2.5-230m-q4_k_m",
            name: "LiquidAI LFM2.5 230M Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-230M-GGUF/resolve/main/LFM2.5-230M-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 153,406,304 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 190_000_000
        )
        await registerLLM(
            id: "lfm2.5-1.2b-instruct-q4_k_m",
            name: "LiquidAI LFM2.5 1.2B Instruct Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct-GGUF/resolve/main/LFM2.5-1.2B-Instruct-Q4_K_M.gguf",
            framework: .llamaCpp,
            memoryRequirement: 900_000_000
        )
        // unsloth, not bartowski: the bartowski repo prefixes every artifact with
        // the org (`Qwen_Qwen3.5-0.8B-Q4_K_M.gguf`), so the un-prefixed filename
        // this row used to point at 404'd — the row was offered in the picker and
        // every download of it failed. unsloth publishes the plain filename and
        // is already the source for the three Qwen3 rows around it.
        await registerLLM(
            id: "qwen3.5-0.8b-q4_k_m",
            name: "Qwen3.5 0.8B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/resolve/main/Qwen3.5-0.8B-Q4_K_M.gguf",
            framework: .llamaCpp,
            memoryRequirement: 620_000_000,
            supportsThinking: true
        )
        // Qwen3.8-27B, the newest dense Qwen release (unsloth-published GGUF,
        // matching the rest of the Qwen3.x rows in this catalog).
        await registerLLM(
            id: "qwen3.8-27b-q4_k_m",
            name: "Qwen3.8 27B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/main/Qwen3.8-27B-UD-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 17,106,775,008 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 18_800_000_000,
            supportsThinking: true
        )
        // Qwen3.6-35B-A3B (MoE, 35B total / 3B active, agentic-coding focused).
        await registerLLM(
            id: "qwen3.6-35b-a3b-q4_k_m",
            name: "Qwen3.6 35B-A3B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.6-35B-A3B-GGUF/resolve/main/Qwen3.6-35B-A3B-UD-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 22,134,528,992 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 24_300_000_000,
            supportsThinking: true
        )
        // Exact P0 NVIDIA checkpoint. The pinned llama.cpp fork has native
        // `nemotron` support; this exact Q4_K_M artifact was load/inference
        // checked through rcli on macOS before being exposed in the catalog.
        let nemotronMiniGGUFBaseURL =
            "https://huggingface.co/bartowski/Nemotron-Mini-4B-Instruct-GGUF/resolve/" +
            "fb49cde090c86092d89905bea2ffc41c23c2615e"
        await registerLLM(
            id: "nemotron-mini-4b-instruct-q4_k_m",
            name: "NVIDIA Nemotron Mini 4B Instruct Q4_K_M",
            url: "\(nemotronMiniGGUFBaseURL)/Nemotron-Mini-4B-Instruct-Q4_K_M.gguf",
            framework: .llamaCpp,
            memoryRequirement: 2_697_387_072
        )
        // Exact P0 embedding artifact. The shared llama.cpp embedding primitive
        // returned a normalized 2048-dimensional vector for this pinned GGUF
        // in a real macOS CLI pass before the row was exposed here.
        let nemotronEmbedGGUFBaseURL =
            "https://huggingface.co/zenmagnets/Nemotron-3-Embed-1B-Q4_K_M-GGUF/resolve/" +
            "06df1fde6f7009c91f6cc3cd520081921929a678"
        await registerLLM(
            id: "nemotron-3-embed-1b-q4_k_m",
            name: "NVIDIA Nemotron 3 Embed 1B Q4_K_M",
            url: "\(nemotronEmbedGGUFBaseURL)/nemotron-3-embed-1b-q4_k_m.gguf",
            framework: .llamaCpp,
            modality: .embedding,
            memoryRequirement: 749_352_096
        )
        // The same shared llama.cpp embedding path was smoke-tested with this
        // second P0 checkpoint, producing a finite normalized 2048-d vector.
        let llamaNemotronEmbedGGUFBaseURL =
            "https://huggingface.co/mykor/llama-nemotron-embed-1b-v2-GGUF/resolve/" +
            "bf7c9832b1d76f86777379e58b7b74805ee58006"
        await registerLLM(
            id: "llama-nemotron-embed-1b-v2-q4_k_m",
            name: "NVIDIA Llama Nemotron Embed 1B v2 Q4_K_M",
            url: "\(llamaNemotronEmbedGGUFBaseURL)/llama-nemotron-embed-1B-v2-Q4_K_M.gguf",
            framework: .llamaCpp,
            modality: .embedding,
            memoryRequirement: 807_690_624
        )
        // NVIDIA Llama Embed Nemotron 8B — the only NVIDIA embedder whose
        // portable GGUF was previously catalogued HNPU-only. Same shared
        // llama.cpp embedding path as the two 1B rows above; the 4.63 GB Q4_K_M
        // artifact is Web-excluded (exceeds the WASM 4 GiB heap).
        let llamaEmbedNemotron8BGGUFBaseURL =
            "https://huggingface.co/mradermacher/llama-embed-nemotron-8b-GGUF/resolve/" +
            "e7ae3cbae4f7693bbd75ec959bf293f39e1f2e25"
        await registerLLM(
            id: "llama-embed-nemotron-8b-q4_k_m",
            name: "NVIDIA Llama Embed Nemotron 8B Q4_K_M",
            url: "\(llamaEmbedNemotron8BGGUFBaseURL)/llama-embed-nemotron-8b.Q4_K_M.gguf",
            framework: .llamaCpp,
            modality: .embedding,
            memoryRequirement: 4_625_233_184
        )
        // NOTE: The NVIDIA Llama 3.1 Nemotron Nano 8B GGUF is intentionally NOT
        // registered. The Nano checkpoint keeps the standard Llama 3.1 GGUF
        // architecture and the Apple provider/build route accepts it, but this
        // exact 4.92 GB artifact has not yet completed an Apple inference smoke,
        // so it is not exposed in the production catalog. Re-enable via
        // registerLLM — bartowski revision
        // 6f3d46cfbc39ce7a1bec89654305515d904e8102,
        // nvidia_Llama-3.1-Nemotron-Nano-8B-v1-Q4_K_M.gguf — once that smoke passes.
        // PrismML Bonsai family at 1.125-bit (custom Q1_0 quant, qwen3_5
        // GatedDeltaNet arch). Requires the PrismML llama.cpp fork pinned in
        // sdk/runanywhere-commons/VERSIONS — stock upstream cannot load it.
        await registerLLM(
            id: "bonsai-1.7b-q1_0",
            name: "Bonsai-1.7B 1-bit Q1_0 (CPU)",
            url: "https://huggingface.co/prism-ml/Bonsai-1.7B-gguf/resolve/main/Bonsai-1.7B-Q1_0.gguf",
            framework: .llamaCpp,
            memoryRequirement: 248_302_272
            // Wrote no reasoning when tested, and has no thinking switch.
        )
        await registerLLM(
            id: "bonsai-4b-q1_0",
            name: "Bonsai-4B 1-bit Q1_0 (CPU)",
            url: "https://huggingface.co/prism-ml/Bonsai-4B-gguf/resolve/main/Bonsai-4B-Q1_0.gguf",
            framework: .llamaCpp,
            memoryRequirement: 572_270_624
            // Wrote no reasoning when tested, and has no thinking switch.
        )
        await registerLLM(
            id: "bonsai-8b-q1_0",
            name: "Bonsai-8B 1-bit Q1_0 (CPU)",
            url: "https://huggingface.co/prism-ml/Bonsai-8B-gguf/resolve/main/Bonsai-8B-Q1_0.gguf",
            framework: .llamaCpp,
            memoryRequirement: 1_158_654_496
            // Always thinks and has no switch for it, so it does not claim one.
        )
        await registerLLM(
            id: "bonsai-27b-q1_0",
            name: "Bonsai-27B 1-bit Q1_0 (CPU)",
            url: "https://huggingface.co/prism-ml/Bonsai-27B-gguf/resolve/main/Bonsai-27B-Q1_0.gguf",
            framework: .llamaCpp,
            memoryRequirement: 3_803_452_480,
            supportsThinking: true
        )
        // Gemma 4 family, text-only (unsloth GGUF, no mmproj). Distinct from
        // the Gemma 4 E2B/E4B VLM rows above (`ggml-org` repo, decoder+mmproj
        // pairs) — those are multimodal registrations; these are plain
        // language-only chat models, hence the "-text" suffix on the E4B id to
        // avoid colliding with the existing multimodal
        // "gemma-4-e4b-it-q4_k_m" id at the same quant level.
        await registerLLM(
            id: "gemma-4-e2b-it-q4_k_m",
            name: "Gemma 4 E2B IT Q4_K_M",
            url: "https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 3,106,738,272 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 3_400_000_000
        )
        await registerLLM(
            id: "gemma-4-e4b-it-text-q4_k_m",
            name: "Gemma 4 E4B IT Q4_K_M",
            url: "https://huggingface.co/unsloth/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 4,977,171,584 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 5_700_000_000
        )
        await registerLLM(
            id: "gemma-4-12b-it-q4_k_m",
            name: "Gemma 4 12B IT Q4_K_M",
            url: "https://huggingface.co/unsloth/gemma-4-12b-it-GGUF/resolve/main/gemma-4-12b-it-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 7,121,861,440 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 8_200_000_000
        )
        await registerLLM(
            id: "gemma-4-26b-a4b-it-q4_k_xl",
            name: "Gemma 4 26B-A4B IT Q4_K_XL",
            url: "https://huggingface.co/unsloth/gemma-4-26B-A4B-it-GGUF/resolve/main/gemma-4-26B-A4B-it-UD-Q4_K_XL.gguf",
            framework: .llamaCpp,
            // 17,010,980,576 B of weights (MoE, 26B total / 4B active) plus KV
            // cache and runtime overhead.
            memoryRequirement: 18_700_000_000
        )
        // Largest dense Gemma 4. Two quants offered on purpose: Q4_K_M for
        // quality, and the smaller UD-Q2_K_XL for devices that cannot fit the
        // 4-bit weights.
        await registerLLM(
            id: "gemma-4-31b-it-q4_k_m",
            name: "Gemma 4 31B IT Q4_K_M",
            url: "https://huggingface.co/unsloth/gemma-4-31B-it-GGUF/resolve/main/gemma-4-31B-it-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 18,323,733,440 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 20_200_000_000
        )
        // IBM Granite 4.1 family, dense, Apache 2.0 (confirmed via HF
        // cardData.license). unsloth GGUF across all three sizes.
        await registerLLM(
            id: "granite-4.1-3b-q4_k_m",
            name: "IBM Granite 4.1 3B Q4_K_M",
            url: "https://huggingface.co/unsloth/granite-4.1-3b-GGUF/resolve/main/granite-4.1-3b-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 2,099,502,400 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 2_400_000_000
        )
        await registerLLM(
            id: "granite-4.1-8b-q4_k_m",
            name: "IBM Granite 4.1 8B Q4_K_M",
            url: "https://huggingface.co/unsloth/granite-4.1-8b-GGUF/resolve/main/granite-4.1-8b-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 5,347,915,136 B of weights plus KV cache and runtime overhead.
            // No MLX row for this size: mlx-community only has this 8B in
            // bf16/nvfp4/mxfp4/mxfp8 (no clean 4-bit) plus one unofficial
            // third-party "-oQ4" repo from a non-reputable quantizer.
            memoryRequirement: 6_150_000_000
        )
        // Largest Granite 4.1, desktop-scale. Dense (verified: GGUF metadata
        // reports plain `granite` architecture, no expert-routing fields).
        await registerLLM(
            id: "granite-4.1-30b-q4_k_m",
            name: "IBM Granite 4.1 30B Q4_K_M",
            url: "https://huggingface.co/unsloth/granite-4.1-30b-GGUF/resolve/main/granite-4.1-30b-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 17,490,241,472 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 19_200_000_000
        )
        logger.info("LLM models registered")
        #endif
        // This conversion declares model_type=llama, which is implemented by
        // the linked MLXLLM factory. Keep the complete download manifest pinned
        // to the reviewed Hub revision; the byte total below is exact.
        let nemotronNano8BMLXBaseURL =
            "https://huggingface.co/bourn23/nvidia-llama-3.1-nemotron-nano-8b-v1-mlx-4bit/resolve/00378e66048eadf358aad0f66c09e5c3750f8243"
        // --- MLX models (Apple Metal, Hugging Face repo-folder bundles) -------
        await registerLLM(
            id: "mlx-qwen3.5-2b-4bit",
            name: "MLX Qwen3.5 2B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.5-2B-MLX-4bit",
            framework: .mlx,
            memoryRequirement: 2_000_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "mlx-qwen3.5-4b-4bit",
            name: "MLX Qwen3.5 4B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.5-4B-MLX-4bit",
            framework: .mlx,
            memoryRequirement: 3_600_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "mlx-qwen3.5-9b-4bit",
            name: "MLX Qwen3.5 9B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.5-9B-MLX-4bit",
            framework: .mlx,
            memoryRequirement: 7_000_000_000,
            supportsThinking: true
        )
        await registerMultiFile(
            id: "mlx-llama-3.1-nemotron-nano-8b-v1-4bit",
            name: "MLX NVIDIA Llama 3.1 Nemotron Nano 8B 4bit",
            files: [
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/chat_template.jinja",
                    filename: "chat_template.jinja",
                    sizeBytes: 2_004
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 1_170
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/generation_config.json",
                    filename: "generation_config.json",
                    sizeBytes: 185
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 4_517_489_554
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/model.safetensors.index.json",
                    filename: "model.safetensors.index.json",
                    sizeBytes: 52_421
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/special_tokens_map.json",
                    filename: "special_tokens_map.json",
                    sizeBytes: 296
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/tokenizer.json",
                    filename: "tokenizer.json",
                    sizeBytes: 17_209_920
                ),
                .init(
                    url: "\(nemotronNano8BMLXBaseURL)/tokenizer_config.json",
                    filename: "tokenizer_config.json",
                    sizeBytes: 50_525
                )
            ],
            framework: .mlx,
            modality: .language,
            memoryRequirement: 4_534_806_075
        )
        // This is the original Nemotron decoder (model_type=nemotron), not a
        // Llama-family conversion. MLXRuntime registers RunAnywhere's exact
        // ReLU-squared, LayerNorm1P, and partial-RoPE implementation before
        // loading. Keep the complete bundle pinned to the reviewed revision.
        let nemotronMini4BMLXBaseURL =
            "https://huggingface.co/mlx-community/Nemotron-Mini-4B-Instruct-4bit-mlx/resolve/b5784198153d2d71afcc97d4cc38c049abced8cd"
        await registerMultiFile(
            id: "mlx-nemotron-mini-4b-instruct-4bit",
            name: "NVIDIA Nemotron Mini 4B Instruct 4-bit (MLX)",
            files: [
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/chat_template.jinja",
                    filename: "chat_template.jinja",
                    sizeBytes: 876
                ),
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 849
                ),
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 2_357_816_399
                ),
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/model.safetensors.index.json",
                    filename: "model.safetensors.index.json",
                    sizeBytes: 50_559
                ),
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/tokenizer.json",
                    filename: "tokenizer.json",
                    sizeBytes: 34_810_091
                ),
                .init(
                    url: "\(nemotronMini4BMLXBaseURL)/tokenizer_config.json",
                    filename: "tokenizer_config.json",
                    sizeBytes: 329
                ),
            ],
            framework: .mlx,
            modality: .language,
            memoryRequirement: 2_392_679_103,
            contextLength: 4_096
        )
        // PrismML Bonsai family 1-bit MLX. Needs the PrismML mlx-swift fork
        // (bits=1 quantization support) pinned in Package.swift/Package.resolved.
        await registerLLM(
            id: "mlx-bonsai-1.7b-1bit",
            name: "MLX Bonsai-1.7B 1-bit",
            url: "https://huggingface.co/prism-ml/Bonsai-1.7B-mlx-1bit",
            framework: .mlx,
            memoryRequirement: 269_060_904
            // Its chat template has no thinking switch.
        )
        await registerLLM(
            id: "mlx-bonsai-4b-1bit",
            name: "MLX Bonsai-4B 1-bit",
            url: "https://huggingface.co/prism-ml/Bonsai-4B-mlx-1bit",
            framework: .mlx,
            memoryRequirement: 628_865_840
            // Its chat template has no thinking switch.
        )
        await registerLLM(
            id: "mlx-bonsai-8b-1bit",
            name: "MLX Bonsai-8B 1-bit",
            url: "https://huggingface.co/prism-ml/Bonsai-8B-mlx-1bit",
            framework: .mlx,
            memoryRequirement: 1_280_131_424
            // Its chat template has no thinking switch.
        )
        // PrismML Bonsai-27B 1-bit MLX (~5.1 GB). Experimental — needs
        // mlx-swift-lm support for qwen3_5 / 1-bit Bonsai.
        await registerLLM(
            id: "mlx-bonsai-27b-1bit",
            name: "MLX Bonsai-27B 1-bit",
            url: "https://huggingface.co/prism-ml/Bonsai-27B-mlx-1bit",
            framework: .mlx,
            memoryRequirement: 5_129_115_752,
            supportsThinking: true
        )
        await registerLLM(
            id: "mlx-qwen3.5-0.8b-mlx-4bit",
            name: "MLX Qwen3.5 0.8B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.5-0.8B-MLX-4bit",
            framework: .mlx,
            memoryRequirement: 622_000_000,
            supportsThinking: true
        )
        // A PLAIN REPO ref, not a `/4bit` subfolder ref like LFM2.5-2.6B-MLX
        // below. LiquidAI publishes one precision per repo here — the 4-bit
        // weights sit at the repo ROOT alongside config.json and tokenizer.json
        // — so appending a precision segment would 404.
        await registerLLM(
            id: "mlx-lfm2.5-230m-4bit",
            name: "MLX LFM2.5 230M 4bit",
            url: "https://huggingface.co/LiquidAI/LFM2.5-230M-MLX-4bit",
            framework: .mlx,
            // 150,867,598 B for the whole repo (146 MB of that is
            // model.safetensors) plus KV cache and Metal runtime overhead.
            memoryRequirement: 200_000_000
        )
        await registerLLM(
            id: "mlx-lfm2.5-1.2b-instruct-4bit",
            name: "MLX LFM2.5 1.2B Instruct 4bit",
            url: "https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct-MLX-4bit",
            framework: .mlx,
            memoryRequirement: 628_000_000
        )
        await registerLLM(
            id: "mlx-qwen3.8-27b-4bit",
            name: "MLX Qwen3.8 27B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.8-27B-4bit",
            framework: .mlx,
            // ~16,054,541,349 B for the whole repo plus KV cache and Metal
            // runtime overhead.
            memoryRequirement: 17_700_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "mlx-qwen3.6-35b-a3b-4bit",
            name: "MLX Qwen3.6 35B-A3B 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3.6-35B-A3B-4bit",
            framework: .mlx,
            // ~20,402,204,271 B for the whole repo (MoE, 35B total / 3B
            // active) plus KV cache and Metal runtime overhead.
            memoryRequirement: 22_400_000_000,
            supportsThinking: true
        )
        // IBM Granite 4.1, plain dense transformer. Verified against the
        // pinned mlx-swift-lm 3.31.4 checkout: both repos' config.json declare
        // model_type "granite" (GraniteForCausalLM), which IS a registered
        // LLMModelFactory entry (`"granite": create(GraniteConfiguration.self,
        // GraniteModel.init)`), so this loads through the ordinary MLX LLM
        // path. No MLX row for the 8B size — see the GGUF row's comment.
        await registerLLM(
            id: "mlx-granite-4.1-3b-4bit",
            name: "MLX IBM Granite 4.1 3B 4bit",
            url: "https://huggingface.co/mlx-community/granite-4.1-3b-4bit",
            framework: .mlx,
            // 2,134,391,329 B for the whole repo plus KV cache and Metal
            // runtime overhead.
            memoryRequirement: 2_350_000_000
        )
        await registerLLM(
            id: "mlx-granite-4.1-30b-4bit",
            name: "MLX IBM Granite 4.1 30B 4bit",
            url: "https://huggingface.co/mlx-community/granite-4.1-30b-4bit",
            framework: .mlx,
            // 18,041,244,771 B for the whole repo plus KV cache and Metal
            // runtime overhead.
            memoryRequirement: 19_800_000_000
        )
        await registerLLM(
            id: "mlx-qwen3-vl-4b-instruct-4bit",
            name: "MLX Qwen3-VL 4B Instruct 4bit",
            url: "https://huggingface.co/lmstudio-community/Qwen3-VL-4B-Instruct-MLX-4bit",
            framework: .mlx,
            modality: .multimodal,
            memoryRequirement: 4_000_000_000
        )
        // A PLAIN REPO ref for the same reason as the LFM2.5-230M row above:
        // LiquidAI publishes one precision per repo here, so the 4-bit weights
        // sit at the repo ROOT beside config.json and tokenizer.json and
        // appending a precision segment would 404.
        //
        // mlx-swift-lm 3.31.4 (the pin in Package.resolved) loads this family
        // natively rather than by coincidence: `lfm2_vl` is a registered model
        // type in `VLMModelFactory`, `Lfm2VlProcessor` — the `processor_class`
        // this repo's processor_config.json declares — is a registered
        // processor type, and the package even ships a built-in
        // ModelConfiguration for the 1.6B sibling. This repo's config.json
        // matches that sibling's shape: text `lfm2`, vision
        // `siglip2_vision_model`, affine 4-bit at group size 64.
        await registerLLM(
            id: "mlx-lfm2.5-vl-3b-4bit",
            name: "MLX LFM2.5-VL 3B 4bit",
            url: "https://huggingface.co/LiquidAI/LFM2.5-VL-3B-MLX-4bit",
            framework: .mlx,
            modality: .multimodal,
            // 2,388,273,220 B for the whole repo (2.37 GB of that is
            // model.safetensors) plus KV cache, vision activations and Metal
            // runtime overhead.
            memoryRequirement: 3_000_000_000
        )
        #if os(macOS)
        // Too large for a phone. Needs mlx-swift-lm 3.33 from the SDK release after 0.20.38.
        await registerLLM(
            id: "mlx-muse-glimmer-1.5-30b-4bit",
            name: "MLX Meta Muse Glimmer 1.5 30B 4bit",
            url: "https://huggingface.co/lmstudio-community/Muse-Glimmer-1.5-30B-MLX-4bit",
            framework: .mlx,
            modality: .multimodal,
            // Download: 17.4 GB. Peak on a Mac with one picture: 19.03 GB.
            memoryRequirement: 19_500_000_000
            // Always thinks and has no switch for it, so it does not claim one.
        )
        #endif
        // Speaker diarization / semantic segmentation catalog rows are registered
        // under `#if canImport(ONNXRuntime)` below (ONNX Sortformer + SegFormer).
        // There is no MLX diarization/segmentation engine.
        if mlxCatalogEnabled {
            logger.info("MLX models registered")
        } else {
            logger.info("Skipping MLX models because this target cannot execute the runtime")
        }

        #if canImport(LlamaCPPRuntime)
        // --- VLM models (multi-modal, multi-file) -----------------------------
        await registerMultiFile(
            id: "smolvlm2-256m-video-instruct-q8_0",
            name: "SmolVLM2 256M Video Instruct Q8_0",
            files: [
                ("https://huggingface.co/ggml-org/SmolVLM2-256M-Video-Instruct-GGUF/resolve/main/SmolVLM2-256M-Video-Instruct-Q8_0.gguf",
                 "SmolVLM2-256M-Video-Instruct-Q8_0.gguf"),
                ("https://huggingface.co/ggml-org/SmolVLM2-256M-Video-Instruct-GGUF/resolve/main/mmproj-SmolVLM2-256M-Video-Instruct-Q8_0.gguf",
                 "mmproj-SmolVLM2-256M-Video-Instruct-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 450_000_000
        )
        await registerMultiFile(
            id: "smolvlm2-500m-video-instruct-q8_0",
            name: "SmolVLM2 500M Video Instruct Q8_0",
            files: [
                ("https://huggingface.co/ggml-org/SmolVLM2-500M-Video-Instruct-GGUF/resolve/main/SmolVLM2-500M-Video-Instruct-Q8_0.gguf",
                 "SmolVLM2-500M-Video-Instruct-Q8_0.gguf"),
                ("https://huggingface.co/ggml-org/SmolVLM2-500M-Video-Instruct-GGUF/resolve/main/mmproj-SmolVLM2-500M-Video-Instruct-Q8_0.gguf",
                 "mmproj-SmolVLM2-500M-Video-Instruct-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 800_000_000
        )
        await registerArchive(
            id: "smolvlm-500m-instruct-q8_0",
            name: "SmolVLM 500M Instruct",
            url: "https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-vlm-models-v1/smolvlm-500m-instruct-q8_0.tar.gz",
            framework: .llamaCpp,
            modality: .multimodal,
            archive: .tarGz,
            structure: .directoryBased,
            memoryRequirement: 600_000_000
        )
        await registerMultiFile(
            id: "gemma-4-e2b-it-q8_0",
            name: "Gemma 4 E2B IT Q8_0 (Experimental)",
            files: [
                ("https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/main/gemma-4-E2B-it-Q8_0.gguf",
                 "gemma-4-E2B-it-Q8_0.gguf"),
                ("https://huggingface.co/ggml-org/gemma-4-E2B-it-GGUF/resolve/main/mmproj-gemma-4-E2B-it-Q8_0.gguf",
                 "mmproj-gemma-4-E2B-it-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 3_000_000_000
        )
        await registerMultiFile(
            id: "gemma-4-e4b-it-q4_k_m",
            name: "Gemma 4 E4B IT Q4_K_M (Experimental)",
            files: [
                // ggml-org publishes no Q4_K_M for this repo — Q4_0 is its only 4-bit build.
                ("https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF/resolve/main/gemma-4-E4B-it-Q4_0.gguf",
                 "gemma-4-E4B-it-Q4_0.gguf"),
                ("https://huggingface.co/ggml-org/gemma-4-E4B-it-GGUF/resolve/main/mmproj-gemma-4-E4B-it-Q8_0.gguf",
                 "mmproj-gemma-4-E4B-it-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 5_500_000_000
        )
        // LFM2.5-VL, the current generation of the LFM2-VL row above. Q4_K_M
        // decoder paired with the Q8_0 mmproj — the same split the Qwen2-VL,
        // Qwen2.5-VL and Gemma 4 rows use, and the repo's smallest mmproj.
        //
        // This rides the vision path that already serves LFM2-VL 450M rather
        // than a new one: the decoder GGUF declares `general.architecture =
        // lfm2` (as the LFM2.5 text rows in this catalog do) and the mmproj
        // declares `clip.projector_type = lfm2` under exactly the same KV
        // schema as the 450M mmproj — only the dimensions differ (27 vision
        // blocks at width 1152, against 12 at 768).
        await registerMultiFile(
            id: "lfm2.5-vl-3b-q4_k_m",
            name: "LFM2.5-VL 3B Q4_K_M",
            files: [
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-3B-GGUF/resolve/main/LFM2.5-VL-3B-Q4_K_M.gguf",
                 "LFM2.5-VL-3B-Q4_K_M.gguf"),
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-3B-GGUF/resolve/main/mmproj-LFM2.5-VL-3B-Q8_0.gguf",
                 "mmproj-LFM2.5-VL-3B-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            // 2,257,563,360 B of weights (1,674,454,240 decoder +
            // 583,109,120 mmproj) plus KV cache and runtime overhead.
            memoryRequirement: 2_800_000_000
        )
        // Fara1.5 — Computer-Use Agent profile model, mirrors the Android
        // catalog row (`ModelCatalog.kt`) so `RunAnywhere.CUA` has a
        // drivable model on both platforms. `cuaProfile` lands on
        // `ModelInfo.cuaProfile` (PR #605 review issue 9).
        await registerMultiFile(
            id: "fara1.5-4b-q4_k_m",
            name: "Fara1.5 4B Computer-Use Agent Q4_K_M",
            files: [
                ("https://huggingface.co/runanywhere/Fara1.5-4B-GGUF/resolve/main/Fara1.5-4B-Q4_K_M.gguf",
                 "Fara1.5-4B-Q4_K_M.gguf"),
                ("https://huggingface.co/runanywhere/Fara1.5-4B-GGUF/resolve/main/mmproj-Fara1.5-4B-f16.gguf",
                 "mmproj-Fara1.5-4B-f16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 3_300_000_000,
            cuaProfile: RunAnywhere.CUA.faraProfile
        )
        // Meta Muse Glimmer 30B (Meta Superintelligence Labs, Apache 2.0,
        // released 2026-08-10). Genuinely vision-capable — unsloth ships a
        // real mmproj — so it registers as a VLM row like the Gemma 4 /
        // Qwen2.5-VL rows above. UD-Q4_K_XL is unsloth's own top-tier dynamic
        // 4-bit quant for this model; the card has no plain Q4_K_M and no
        // separate "recommended" override.
        await registerMultiFile(
            id: "muse-glimmer-30b-q4_k_xl",
            name: "Meta Muse Glimmer 30B Q4_K_XL",
            files: [
                ("https://huggingface.co/unsloth/Muse-Glimmer-30B-GGUF/resolve/main/Muse-Glimmer-30B-UD-Q4_K_XL.gguf",
                 "Muse-Glimmer-30B-UD-Q4_K_XL.gguf"),
                ("https://huggingface.co/unsloth/Muse-Glimmer-30B-GGUF/resolve/main/mmproj-Muse-Glimmer-30B-Q8_0.gguf",
                 "mmproj-Muse-Glimmer-30B-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            // 15,878,222,368 (decoder) + 2,051,685,088 (mmproj) B of weights
            // plus KV cache, vision activations, and runtime overhead.
            // Desktop-scale (Mac/Windows), like the largest Gemma 4/Granite
            // 4.1 rows above; no phone-tier gating exists in this file today,
            // so it is registered like every other heavy row and left to the
            // existing HardwareTier/recommendation layer at runtime.
            memoryRequirement: 20_600_000_000
        )
        // NVIDIA Nemotron 3 Nano Omni 30B-A3B Reasoning (MoE, 31B total / 3B
        // active). This has a real mmproj (image projector), so it registers
        // as a VLM row here — but ONLY image+text works through this app's
        // mmproj/llama.cpp path. The model's "Omni" name markets audio/video
        // understanding too; that is NOT exposed by this registration or by
        // any code path in this app, so do not describe this row as full
        // omni capability anywhere it is surfaced.
        await registerMultiFile(
            id: "nemotron-3-nano-omni-30b-a3b-reasoning-q4_k_m",
            name: "NVIDIA Nemotron 3 Nano Omni 30B-A3B Reasoning Q4_K_M (Image+Text)",
            files: [
                ("https://huggingface.co/unsloth/NVIDIA-Nemotron-3-Nano-Omni-30B-A3B-Reasoning-GGUF/resolve/main/NVIDIA-Nemotron-3-Nano-Omni-30B-A3B-Reasoning-UD-Q4_K_M.gguf",
                 "NVIDIA-Nemotron-3-Nano-Omni-30B-A3B-Reasoning-UD-Q4_K_M.gguf"),
                ("https://huggingface.co/unsloth/NVIDIA-Nemotron-3-Nano-Omni-30B-A3B-Reasoning-GGUF/resolve/main/mmproj-F16.gguf",
                 "mmproj-F16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            // 23,887,023,552 (decoder) + 1,587,540,224 (mmproj) B of weights
            // plus KV cache, vision activations, and runtime overhead.
            // Desktop-scale, same convention as Muse Glimmer above.
            memoryRequirement: 28_000_000_000,
            supportsThinking: true
        )
        logger.info("VLM models registered")
        #endif

        #if canImport(ONNXRuntime)
        // --- STT models (Sherpa-ONNX) -----------------------------------------
        await registerArchive(
            id: "sherpa-onnx-whisper-tiny.en",
            name: "Sherpa Whisper Tiny (ONNX)",
            url: "https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-models-v1/sherpa-onnx-whisper-tiny.en.tar.gz",
            framework: .sherpa,
            modality: .speechRecognition,
            archive: .tarGz,
            structure: .nestedDirectory,
            memoryRequirement: 75_000_000
        )
        let parakeetTDTV2SherpaBaseURL =
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v2-int8/resolve/1ab9323565ddb038682214b292f588070a538ce2"
        await registerMultiFile(
            id: "sherpa-nemo-parakeet-tdt-0.6b-v2-int8",
            name: "NVIDIA Parakeet TDT 0.6B v2 INT8 (Sherpa-ONNX)",
            files: [
                .init(url: "\(parakeetTDTV2SherpaBaseURL)/encoder.int8.onnx", filename: "encoder.int8.onnx", sizeBytes: 652_184_296),
                .init(url: "\(parakeetTDTV2SherpaBaseURL)/decoder.int8.onnx", filename: "decoder.int8.onnx", sizeBytes: 7_257_753),
                .init(url: "\(parakeetTDTV2SherpaBaseURL)/joiner.int8.onnx", filename: "joiner.int8.onnx", sizeBytes: 1_739_080),
                .init(url: "\(parakeetTDTV2SherpaBaseURL)/tokens.txt", filename: "tokens.txt", sizeBytes: 9_384),
            ],
            framework: .sherpa,
            modality: .speechRecognition,
            memoryRequirement: 661_190_513
        )
        let parakeetTDTV3SherpaBaseURL =
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8/resolve/2bda32ec70b097a55adaa07d9a7173915b43cc78"
        await registerMultiFile(
            id: "sherpa-nemo-parakeet-tdt-0.6b-v3-int8",
            name: "NVIDIA Parakeet TDT 0.6B v3 INT8 (Sherpa-ONNX)",
            files: [
                .init(url: "\(parakeetTDTV3SherpaBaseURL)/encoder.int8.onnx", filename: "encoder.int8.onnx", sizeBytes: 652_184_281),
                .init(url: "\(parakeetTDTV3SherpaBaseURL)/decoder.int8.onnx", filename: "decoder.int8.onnx", sizeBytes: 11_845_275),
                .init(url: "\(parakeetTDTV3SherpaBaseURL)/joiner.int8.onnx", filename: "joiner.int8.onnx", sizeBytes: 6_355_277),
                .init(url: "\(parakeetTDTV3SherpaBaseURL)/tokens.txt", filename: "tokens.txt", sizeBytes: 93_939),
            ],
            framework: .sherpa,
            modality: .speechRecognition,
            memoryRequirement: 670_478_772
        )
        // Runtime RAM and the exact final download footprint are planned
        // independently.
        await registerMultiFile(
            id: "sherpa-nemo-parakeet-ctc-1.1b-int8",
            name: "NVIDIA Parakeet CTC 1.1B INT8 (Sherpa-ONNX)",
            files: parakeetCTCSherpaFiles,
            framework: .sherpa,
            modality: .speechRecognition,
            memoryRequirement: 2_000_000_000,
            downloadSize: 1_110_024_519
        )
        let canarySherpaBaseURL =
            "https://huggingface.co/csukuangfj/sherpa-onnx-nemo-canary-180m-flash-en-es-de-fr-int8/resolve/9077164e0d3dd1d5353743e89ceaa1d3a770838c"
        await registerMultiFile(
            id: "sherpa-nemo-canary-180m-flash-int8",
            name: "NVIDIA Canary 180M Flash INT8 (Sherpa-ONNX)",
            files: [
                .init(url: "\(canarySherpaBaseURL)/encoder.int8.onnx", filename: "encoder.int8.onnx", sizeBytes: 132_678_643),
                .init(url: "\(canarySherpaBaseURL)/decoder.int8.onnx", filename: "decoder.int8.onnx", sizeBytes: 74_437_848),
                .init(url: "\(canarySherpaBaseURL)/tokens.txt", filename: "tokens.txt", sizeBytes: 53_555),
            ],
            framework: .sherpa,
            modality: .speechRecognition,
            memoryRequirement: 207_170_046
        )
        #endif

        // --- STT models (MLX, Apple Metal) -----------------------------------
        // Keep the iOS example on the same MLX speech bundles that are proven
        // to load in the local DevTools CLI. Several repo-style Whisper
        // bundles previously registered here fail against the current
        // MLXAudioSTT loader at runtime, so we intentionally do not surface
        // them in the example catalog.
        await registerMultiFile(
            id: "mlx-qwen3-asr-0.6b-8bit",
            name: "MLX Qwen3-ASR 0.6B 8bit",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/chat_template.json",
                    filename: "chat_template.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/generation_config.json",
                    filename: "generation_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/merges.txt",
                    filename: "merges.txt"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/model.safetensors.index.json",
                    filename: "model.safetensors.index.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/preprocessor_config.json",
                    filename: "preprocessor_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/tokenizer_config.json",
                    filename: "tokenizer_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-ASR-0.6B-8bit/resolve/main/vocab.json",
                    filename: "vocab.json"
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 1_010_773_761
        )
        await registerMultiFile(
            id: "mlx-glm-asr-nano-2512-4bit",
            name: "MLX GLM-ASR Nano 2512 4bit",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/configuration_glmasr.py",
                    filename: "configuration_glmasr.py",
                    isRequired: false
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/inference.py",
                    filename: "inference.py",
                    isRequired: false
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/model.safetensors.index.json",
                    filename: "model.safetensors.index.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/modeling_audio.py",
                    filename: "modeling_audio.py",
                    isRequired: false
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/modeling_glmasr.py",
                    filename: "modeling_glmasr.py",
                    isRequired: false
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/tokenizer.json",
                    filename: "tokenizer.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/GLM-ASR-Nano-2512-4bit/resolve/main/tokenizer_config.json",
                    filename: "tokenizer_config.json"
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 1_288_437_789
        )

        // The pinned MLXAudioSTT Parakeet loader reads config.json and every
        // root-level safetensors shard. Pin reviewed Hub revisions so these
        // explicit bundle definitions and their exact byte totals cannot drift.
        let parakeetCTC11BBaseURL =
            "https://huggingface.co/mlx-community/parakeet-ctc-1.1b/resolve/295d0c0557aef0c445db79b3d09c9a94a69ffeaf"
        await registerMultiFile(
            id: "mlx-parakeet-ctc-1.1b",
            name: "MLX Parakeet CTC 1.1B (NVIDIA)",
            files: [
                .init(
                    url: "\(parakeetCTC11BBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 22_393
                ),
                .init(
                    url: "\(parakeetCTC11BBaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 4_250_695_964
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 4_250_718_357
        )

        let parakeetTDTV2BaseURL =
            "https://huggingface.co/mlx-community/parakeet-tdt-0.6b-v2/resolve/8ae155301e23d820d82aa60d24817c900e69e487"
        await registerMultiFile(
            id: "mlx-parakeet-tdt-0.6b-v2",
            name: "MLX Parakeet TDT 0.6B v2 (NVIDIA)",
            files: [
                .init(
                    url: "\(parakeetTDTV2BaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 36_176
                ),
                .init(
                    url: "\(parakeetTDTV2BaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 2_471_559_904
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 2_471_596_080
        )

        let parakeetTDTV3BaseURL =
            "https://huggingface.co/mlx-community/parakeet-tdt-0.6b-v3/resolve/ed2b7e8c15f9aaa0b5772e2efb986255eaef7e15"
        await registerMultiFile(
            id: "mlx-parakeet-tdt-0.6b-v3",
            name: "MLX Parakeet TDT 0.6B v3 (NVIDIA)",
            files: [
                .init(
                    url: "\(parakeetTDTV3BaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 244_093
                ),
                .init(
                    url: "\(parakeetTDTV3BaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 2_508_288_736
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 2_508_532_829
        )

        let parakeetRNNT11BBaseURL =
            "https://huggingface.co/mlx-community/parakeet-rnnt-1.1b/resolve/7f399a0d3442123deae9194e71f5c984b2879efa"
        await registerMultiFile(
            id: "mlx-parakeet-rnnt-1.1b",
            name: "MLX Parakeet RNNT 1.1B (NVIDIA)",
            files: [
                .init(
                    url: "\(parakeetRNNT11BBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 37_318
                ),
                .init(
                    url: "\(parakeetRNNT11BBaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 4_282_246_596
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 4_282_283_914
        )

        let nemotronStreamingASRBaseURL =
            "https://huggingface.co/mlx-community/nemotron-3.5-asr-streaming-0.6b-8bit/resolve/7279359e4481b5e9e185a318bd618e429c6d86cd"
        await registerMultiFile(
            id: "mlx-nemotron-3.5-asr-streaming-0.6b-8bit",
            name: "MLX Nemotron 3.5 Streaming ASR 0.6B 8bit (NVIDIA)",
            files: [
                .init(
                    url: "\(nemotronStreamingASRBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 159_605
                ),
                .init(
                    url: "\(nemotronStreamingASRBaseURL)/model.safetensors",
                    filename: "model.safetensors",
                    sizeBytes: 755_598_923
                )
            ],
            framework: .mlx,
            modality: .speechRecognition,
            memoryRequirement: 755_758_528
        )

        #if canImport(ONNXRuntime)
        // --- TTS models (Sherpa-ONNX Piper VITS) ------------------------------
        await registerArchive(
            id: "vits-piper-en_US-lessac-medium",
            name: "Piper TTS (US English - Medium)",
            url: "https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-models-v1/vits-piper-en_US-lessac-medium.tar.gz",
            framework: .sherpa,
            modality: .speechSynthesis,
            archive: .tarGz,
            structure: .nestedDirectory,
            memoryRequirement: 65_000_000
        )
        await registerArchive(
            id: "vits-piper-en_GB-alba-medium",
            name: "Piper TTS (British English)",
            url: "https://github.com/RunanywhereAI/sherpa-onnx/releases/download/runanywhere-models-v1/vits-piper-en_GB-alba-medium.tar.gz",
            framework: .sherpa,
            modality: .speechSynthesis,
            archive: .tarGz,
            structure: .nestedDirectory,
            memoryRequirement: 65_000_000
        )
        #endif

        // --- TTS models (MLX, Apple Metal) -----------------------------------
        // Match the MLX TTS bundles we verified locally through the DevTools
        // CLI on macOS. Keep only models that completed a real load/synthesis
        // pass with the current MLXAudioTTS runtime.
        await registerMultiFile(
            id: "mlx-soprano-1.1-80m-5bit",
            name: "MLX Soprano 1.1 80M 5bit",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/generation_config.json",
                    filename: "generation_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/model.safetensors.index.json",
                    filename: "model.safetensors.index.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/special_tokens_map.json",
                    filename: "special_tokens_map.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/tokenizer.json",
                    filename: "tokenizer.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Soprano-1.1-80M-5bit/resolve/main/tokenizer_config.json",
                    filename: "tokenizer_config.json"
                )
            ],
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 82_220_814
        )
        await registerLLM(
            id: "mlx-kokoro-82m-6bit",
            name: "MLX Kokoro 82M 6bit",
            url: "https://huggingface.co/mlx-community/Kokoro-82M-6bit",
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 309_640_166
        )
        await registerMultiFile(
            id: "mlx-pocket-tts",
            name: "MLX Pocket TTS",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/special_tokens_map.json",
                    filename: "special_tokens_map.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/tokenizer.json",
                    filename: "tokenizer.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/tokenizer_config.json",
                    filename: "tokenizer_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/alba.safetensors",
                    filename: "embeddings/alba.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/azelma.safetensors",
                    filename: "embeddings/azelma.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/cosette.safetensors",
                    filename: "embeddings/cosette.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/eponine.safetensors",
                    filename: "embeddings/eponine.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/fantine.safetensors",
                    filename: "embeddings/fantine.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/javert.safetensors",
                    filename: "embeddings/javert.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/jean.safetensors",
                    filename: "embeddings/jean.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/pocket-tts/resolve/main/embeddings/marius.safetensors",
                    filename: "embeddings/marius.safetensors"
                )
            ],
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 420_000_000
        )
        await registerMultiFile(
            id: "mlx-kitten-tts-nano-0.8-5bit",
            name: "MLX Kitten TTS Nano 0.8 5bit",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/kitten-tts-nano-0.8-5bit/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/kitten-tts-nano-0.8-5bit/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/kitten-tts-nano-0.8-5bit/resolve/main/model.safetensors.index.json",
                    filename: "model.safetensors.index.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/kitten-tts-nano-0.8/resolve/1a06939883365626208c9cd832133f36fbc6fe82/voices.safetensors",
                    filename: "voices.safetensors"
                )
            ],
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 120_000_000
        )
        await registerLLM(
            id: "mlx-qwen3-tts-12hz-0.6b-base-4bit",
            name: "MLX Qwen3-TTS 12Hz 0.6B Base 4bit",
            url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-4bit",
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 1_711_328_624
        )
        await registerMultiFile(
            id: "mlx-qwen3-tts-12hz-0.6b-base-8bit",
            name: "MLX Qwen3-TTS 12Hz 0.6B Base 8bit",
            files: [
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/config.json",
                    filename: "config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/generation_config.json",
                    filename: "generation_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/merges.txt",
                    filename: "merges.txt"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/model.safetensors",
                    filename: "model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/model.safetensors.index.json",
                    filename: "model.safetensors.index.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/preprocessor_config.json",
                    filename: "preprocessor_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/speech_tokenizer/config.json",
                    filename: "speech_tokenizer/config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/speech_tokenizer/configuration.json",
                    filename: "speech_tokenizer/configuration.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/speech_tokenizer/model.safetensors",
                    filename: "speech_tokenizer/model.safetensors"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/speech_tokenizer/preprocessor_config.json",
                    filename: "speech_tokenizer/preprocessor_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/tokenizer_config.json",
                    filename: "tokenizer_config.json"
                ),
                .init(
                    url: "https://huggingface.co/mlx-community/Qwen3-TTS-12Hz-0.6B-Base-8bit/resolve/main/vocab.json",
                    filename: "vocab.json"
                )
            ],
            framework: .mlx,
            modality: .speechSynthesis,
            memoryRequirement: 1_991_299_138
        )

        #if canImport(ONNXRuntime)
        // --- VAD (Silero, ONNX) -----------------------------------------------
        await registerLLM(
            id: "silero-vad",
            name: "Silero VAD",
            url: "https://github.com/snakers4/silero-vad/raw/master/src/silero_vad/data/silero_vad.onnx",
            framework: .onnx,
            modality: .voiceActivityDetection,
            // Actual silero_vad.onnx artifact size (verified Content-Length).
            // memoryRequirement doubles as downloadSizeBytes (see
            // RunAnywhere+Storage.swift), which feeds the post-finalize download
            // size guard. An over-stated 5 MB tripped the guard on a
            // valid ~2.3 MB download.
            memoryRequirement: 2_327_524
        )

        // --- Speaker diarization (NVIDIA Sortformer, ONNX) --------------------
        // Canonical filename required by engines/onnx/onnx_diarization_provider.cpp.
        // ~469 MiB single-file download — progress can sit near the end for a
        // while on slow networks. sizeBytes feeds the post-finalize size guard.
        await registerMultiFile(
            id: "diar-streaming-sortformer-4spk-v2.1",
            name: "NVIDIA Streaming Sortformer 4spk v2.1 (ONNX)",
            files: [
                .init(
                    url: "https://huggingface.co/cgus/diar_streaming_sortformer_4spk-v2.1-onnx/resolve/main/diar_streaming_sortformer_4spk-v2.1.onnx",
                    filename: "diar_streaming_sortformer_4spk-v2.1.onnx",
                    sizeBytes: 492_242_946
                )
            ],
            framework: .onnx,
            modality: .speakerDiarization,
            memoryRequirement: 492_242_946,
            downloadSize: 492_242_946
        )

        // --- Semantic segmentation (SegFormer B0 ADE20K, ONNX) ----------------
        // Provider expects model.onnx + config.json + preprocessor_config.json
        // at the model root (engines/onnx/onnx_segmentation_provider.cpp).
        // Pin the Xenova commit so sizes stay stable; per-file sizeBytes match
        // Content-Length (under-declaring the aggregate previously made the
        // Get progress bar stall near the end while configs finished).
        let segformerBaseURL =
            "https://huggingface.co/Xenova/segformer-b0-finetuned-ade-512-512/resolve/" +
            "d3e5499fa8701ff0453ca940a8dfeae39b2f1504"
        await registerMultiFile(
            id: "segformer-b0-ade20k",
            name: "SegFormer B0 ADE20K (ONNX)",
            files: [
                .init(
                    url: "\(segformerBaseURL)/onnx/model.onnx",
                    filename: "model.onnx",
                    sizeBytes: 15_335_446
                ),
                .init(
                    url: "\(segformerBaseURL)/config.json",
                    filename: "config.json",
                    sizeBytes: 6_957
                ),
                .init(
                    url: "\(segformerBaseURL)/preprocessor_config.json",
                    filename: "preprocessor_config.json",
                    sizeBytes: 373
                )
            ],
            framework: .onnx,
            modality: .semanticSegmentation,
            memoryRequirement: 15_342_776,
            downloadSize: 15_342_776
        )
        logger.info("Sherpa STT/TTS + Silero VAD + Sortformer + SegFormer models registered")
        #endif

        #if canImport(ONNXRuntime)
        // --- ONNX Embedding (RAG) ---------------------------------------------
        // MiniLM needs model.onnx + vocab.txt in the same folder for the C++
        // RAG pipeline to find its vocab next to the model.
        await registerMultiFile(
            id: "all-minilm-l6-v2",
            name: "All MiniLM L6 v2 (Embedding)",
            files: [
                ("https://huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/onnx/model.onnx", "model.onnx"),
                ("https://huggingface.co/Xenova/all-MiniLM-L6-v2/resolve/main/vocab.txt", "vocab.txt")
            ],
            framework: .onnx,
            modality: .embedding,
            memoryRequirement: 25_500_000
        )
        #endif
        await registerLLM(
            id: "mlx-qwen3-embedding-0.6b-4bit-dwq",
            name: "MLX Qwen3 Embedding 0.6B 4bit DWQ",
            url: "https://huggingface.co/mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ",
            framework: .mlx,
            modality: .embedding,
            memoryRequirement: 350_000_000
        )
        logger.info("Embedding models registered")

        // --- Added from the verified model list ---------------------------------
        // Language models, not embeddings, and llama.cpp rather than MLX. Both facts
        // were wrong here: the block sat unguarded under the embedding section, so a
        // target that does not link LlamaCPPRuntime still saw five rows it cannot
        // execute, and the log line beneath them claimed they were embeddings.
        #if canImport(LlamaCPPRuntime)
        await registerLLM(
            id: "lfm2.5-1.2b-thinking-q4_k_m",
            name: "LFM2.5 1.2B Thinking Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-1.2B-Thinking-GGUF/resolve/main/LFM2.5-1.2B-Thinking-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 730_895_360 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 900_000_000
            // Always thinks and has no switch for it, so it does not claim one.
        )
        await registerLLM(
            id: "qwen3.5-2b-q4_k_m",
            name: "Qwen3.5 2B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/resolve/main/Qwen3.5-2B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 1_280_835_840 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 1_550_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "qwen3.5-4b-q4_k_m",
            name: "Qwen3.5 4B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 2_740_937_888 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 3_350_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "qwen3.5-9b-q4_k_m",
            name: "Qwen3.5 9B Q4_K_M",
            url: "https://huggingface.co/unsloth/Qwen3.5-9B-GGUF/resolve/main/Qwen3.5-9B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // 5_680_522_464 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 6_950_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "maple-preview-tq1_0",
            name: "Maple Preview 20B-A1B TQ1_0 (1-bit)",
            url: "https://huggingface.co/deepgrove/maple-preview-GGUF/resolve/main/maple-preview-TQ1_0-head-Q4_K.gguf",
            framework: .llamaCpp,
            // 4_984_016_416 B of weights plus KV cache and runtime overhead.
            memoryRequirement: 6_100_000_000,
            supportsThinking: true
        )
        // Added December 2026. These files need the llama.cpp engine of an SDK release after 0.20.38.
        await registerLLM(
            id: "lfm2.5-350m-q4_k_m",
            name: "LiquidAI LFM2.5 350M Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-350M-GGUF/resolve/657e078c94084481950a2d555a941481f715536b/LFM2.5-350M-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 229_312_224 B.
            memoryRequirement: 500_000_000
        )
        await registerLLM(
            id: "lfm2.5-1.2b-jp-202606-q4_k_m",
            name: "LiquidAI LFM2.5 1.2B Japanese Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-1.2B-JP-202606-GGUF/resolve/448ba3f7d408c2f5c32cec8038612f7c1ed9f054/LFM2.5-1.2B-JP-202606-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 730_894_624 B.
            memoryRequirement: 1_000_000_000
        )
        await registerLLM(
            id: "lfm3-1.7b-q4_k_m",
            name: "LiquidAI LFM3 1.7B Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF/resolve/cd0c74c575b5c416f3011b5b4c298077f26ca8c2/LFM3-1.7B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 1_099_627_808 B.
            memoryRequirement: 1_400_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "ternary-bonsai-2-2b-q2_0",
            name: "PrismML Bonsai 2 2B Q2_0",
            url: "https://huggingface.co/prism-ml/Ternary-Bonsai-2-2B-gguf/resolve/a6032a5089ac27e96be3a80c7b42d1ad0bd89887/Ternary-Bonsai-2-2B-Q2_0.gguf",
            framework: .llamaCpp,
            // Download: 546_689_504 B.
            memoryRequirement: 950_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "ternary-bonsai-2-4b-q2_0",
            name: "PrismML Bonsai 2 4B Q2_0",
            url: "https://huggingface.co/prism-ml/Ternary-Bonsai-2-4B-gguf/resolve/50ebba61be85e5be07e8083db468ace0fc1bac43/Ternary-Bonsai-2-4B-Q2_0.gguf",
            framework: .llamaCpp,
            // Download: 1_212_103_520 B.
            memoryRequirement: 1_700_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "ternary-bonsai-2-9b-q2_0",
            name: "PrismML Bonsai 2 9B Q2_0",
            url: "https://huggingface.co/prism-ml/Ternary-Bonsai-2-9B-gguf/resolve/82265ccc78ddaac4700286a35e9badcc32376dd9/Ternary-Bonsai-2-9B-Q2_0.gguf",
            framework: .llamaCpp,
            // Download: 2_556_640_128 B.
            memoryRequirement: 3_200_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "nemotron-3-nano-4b-q4_k_m",
            name: "NVIDIA Nemotron 3 Nano 4B Q4_K_M",
            url: "https://huggingface.co/nvidia/NVIDIA-Nemotron-3-Nano-4B-GGUF/resolve/ba223d14e45525f7fae81db77ea8cabeb2fc6c25/NVIDIA-Nemotron3-Nano-4B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 2_837_072_864 B.
            memoryRequirement: 3_400_000_000
            // Wrote no reasoning when tested. Turning thinking off made it drop its tool-call tags.
        )
        await registerLLM(
            id: "nemotron-3.5-bolt-e2b-q4_k_m",
            name: "NVIDIA Nemotron 3.5 Bolt E2B Q4_K_M",
            url: "https://huggingface.co/nvidia/NVIDIA-Nemotron-3.5-Bolt-E2B-2GB/resolve/2d9e14bfc11f514814d65fd3c1f7126ded6cc524/Nemotron-3.5-Bolt-E2B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 4_094_252_352 B.
            memoryRequirement: 4_700_000_000
        )
        await registerMultiFile(
            id: "qwen3.5-0.8b-vl-q4_0",
            name: "Qwen3.5 0.8B with images Q4_0",
            files: [
                ("https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF/resolve/1c0b5292de5ccd62235595d1557c0d70d46c3d9d/Qwen3.5-0.8B-Q4_0.gguf",
                 "Qwen3.5-0.8B-Q4_0.gguf"),
                ("https://huggingface.co/ggml-org/Qwen3.5-0.8B-GGUF/resolve/1c0b5292de5ccd62235595d1557c0d70d46c3d9d/mmproj-Qwen3.5-0.8B-BF16.gguf",
                 "mmproj-Qwen3.5-0.8B-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 1_250_000_000,
            downloadSize: 770_382_400
        )
        await registerMultiFile(
            id: "ternary-bonsai-2-2b-vl-q2_0",
            name: "PrismML Bonsai 2 2B with images Q2_0",
            files: [
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-2B-gguf/resolve/a6032a5089ac27e96be3a80c7b42d1ad0bd89887/Ternary-Bonsai-2-2B-Q2_0.gguf",
                 "Ternary-Bonsai-2-2B-Q2_0.gguf"),
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-2B-gguf/resolve/a6032a5089ac27e96be3a80c7b42d1ad0bd89887/Ternary-Bonsai-2-2B-mmproj-BF16.gguf",
                 "Ternary-Bonsai-2-2B-mmproj-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 1_700_000_000,
            downloadSize: 1_218_062_336
        )
        await registerMultiFile(
            id: "lfm2.5-vl-450m-q4_k_m",
            name: "LiquidAI LFM2.5-VL 450M Q4_K_M",
            files: [
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-450M-GGUF/resolve/1abed04b6fe71314d8c446a1371c03d7c332266d/LFM2.5-VL-450M-Q4_K_M.gguf",
                 "LFM2.5-VL-450M-Q4_K_M.gguf"),
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-450M-GGUF/resolve/1abed04b6fe71314d8c446a1371c03d7c332266d/mmproj-LFM2.5-VL-450m-BF16.gguf",
                 "mmproj-LFM2.5-VL-450m-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 700_000_000,
            downloadSize: 419_619_232
        )
        await registerMultiFile(
            id: "lfm2.5-vl-1.6b-q4_k_m",
            name: "LiquidAI LFM2.5-VL 1.6B Q4_K_M",
            files: [
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-1.6B-GGUF/resolve/36fc16bc95133424921bcc3da009e83b2f23ffb5/LFM2.5-VL-1.6B-Q4_K_M.gguf",
                 "LFM2.5-VL-1.6B-Q4_K_M.gguf"),
                ("https://huggingface.co/LiquidAI/LFM2.5-VL-1.6B-GGUF/resolve/36fc16bc95133424921bcc3da009e83b2f23ffb5/mmproj-LFM2.5-VL-1.6b-BF16.gguf",
                 "mmproj-LFM2.5-VL-1.6b-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 1_900_000_000,
            downloadSize: 1_586_659_584
        )
        await registerMultiFile(
            id: "lfm3-vl-2b-q4_k_m",
            name: "LiquidAI LFM3-VL 2B Q4_K_M",
            files: [
                ("https://huggingface.co/LiquidAI/LFM3-VL-2B-GGUF/resolve/1add221a5ea6c047fcf1eaaf2d247939d7cf8849/LFM3-VL-2B-Q4_K_M.gguf",
                 "LFM3-VL-2B-Q4_K_M.gguf"),
                ("https://huggingface.co/LiquidAI/LFM3-VL-2B-GGUF/resolve/1add221a5ea6c047fcf1eaaf2d247939d7cf8849/mmproj-LFM3-VL-2B-BF16.gguf",
                 "mmproj-LFM3-VL-2B-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 1_900_000_000,
            downloadSize: 1_478_623_840
        )
        await registerMultiFile(
            id: "qwen3-vl-2b-instruct-q4_k_m",
            name: "Qwen3-VL 2B Instruct Q4_K_M",
            files: [
                ("https://huggingface.co/Qwen/Qwen3-VL-2B-Instruct-GGUF/resolve/52d6c8ffea26cc873ac5ad116f8631268d7eb503/Qwen3VL-2B-Instruct-Q4_K_M.gguf",
                 "Qwen3VL-2B-Instruct-Q4_K_M.gguf"),
                ("https://huggingface.co/Qwen/Qwen3-VL-2B-Instruct-GGUF/resolve/52d6c8ffea26cc873ac5ad116f8631268d7eb503/mmproj-Qwen3VL-2B-Instruct-Q8_0.gguf",
                 "mmproj-Qwen3VL-2B-Instruct-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 2_400_000_000,
            downloadSize: 1_552_463_168
        )
        await registerMultiFile(
            id: "qwen3-vl-4b-instruct-q4_k_m",
            name: "Qwen3-VL 4B Instruct Q4_K_M",
            files: [
                ("https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct-GGUF/resolve/1cd86afb9a95c410a6038ab3b40d8b578c892266/Qwen3VL-4B-Instruct-Q4_K_M.gguf",
                 "Qwen3VL-4B-Instruct-Q4_K_M.gguf"),
                ("https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct-GGUF/resolve/1cd86afb9a95c410a6038ab3b40d8b578c892266/mmproj-Qwen3VL-4B-Instruct-Q8_0.gguf",
                 "mmproj-Qwen3VL-4B-Instruct-Q8_0.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 4_000_000_000,
            downloadSize: 2_951_255_968
        )
        await registerLLM(
            id: "embeddinggemma-2-q4_k_xl",
            name: "Google EmbeddingGemma 2 Q4_K_XL",
            url: "https://huggingface.co/unsloth/embeddinggemma-2-GGUF/resolve/031f0d4b35536f69ab3509d4893c923264fcf253/embeddinggemma-2-UD-Q4_K_XL.gguf",
            framework: .llamaCpp,
            modality: .embedding,
            // Download: 175_673_856 B.
            memoryRequirement: 450_000_000
        )
        #if os(macOS)
        // Too large for a phone.
        await registerLLM(
            id: "lfm2.5-8b-a1b-q4_k_m",
            name: "LiquidAI LFM2.5 8B-A1B Q4_K_M",
            url: "https://huggingface.co/LiquidAI/LFM2.5-8B-A1B-GGUF/resolve/49c14831707011e64d70b2ebd8462ba08d608434/LFM2.5-8B-A1B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 5_155_564_768 B.
            memoryRequirement: 6_000_000_000
            // Always thinks and has no switch for it, so it does not claim one.
        )
        await registerLLM(
            id: "nemotron-3.5-lightning-30b-a3b-q4_0",
            name: "NVIDIA Nemotron 3.5 Lightning 30B-A3B Q4_0",
            url: "https://huggingface.co/ggml-org/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-GGUF/resolve/75d8aba6a80eb9481ae3802f39ed8abb06d6e2e0/NVIDIA-Nemotron-3.5-Lightning-30B-A3B-Q4_0.gguf",
            framework: .llamaCpp,
            // Download: 18_898_091_616 B.
            memoryRequirement: 20_000_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "muse-glimmer-1.5-30b-q4_k",
            name: "Meta Muse Glimmer 1.5 30B Q4_K",
            url: "https://huggingface.co/meta-models/Muse-Glimmer-1.5-30B-GGUF/resolve/916bf4e6737f6e99751310a7d4c569f21da516aa/Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf",
            framework: .llamaCpp,
            // Download: 15_686_273_440 B.
            memoryRequirement: 17_000_000_000
            // Always thinks and has no switch for it, so it does not claim one.
        )
        await registerLLM(
            id: "ternary-bonsai-2-27b-q2_0",
            name: "PrismML Bonsai 2 27B Q2_0",
            url: "https://huggingface.co/prism-ml/Ternary-Bonsai-2-27B-gguf/resolve/839bd57023c1558945afea70a74fa83c054f35f9/Ternary-Bonsai-2-27B-Q2_0.gguf",
            framework: .llamaCpp,
            // Download: 7_626_008_928 B.
            memoryRequirement: 8_600_000_000,
            supportsThinking: true
        )
        await registerLLM(
            id: "ornith-1.5-9b-q4_k_m",
            name: "Ornith 1.5 9B Q4_K_M",
            url: "https://huggingface.co/ornith-ai/Ornith-1.5-9B-GGUF/resolve/abdd624b12ebf020b767fff532ff44fe552b28c3/Ornith-1.5-9B-Q4_K_M.gguf",
            framework: .llamaCpp,
            // Download: 5_780_090_816 B.
            memoryRequirement: 6_200_000_000,
            supportsThinking: true
        )
        await registerMultiFile(
            id: "ternary-bonsai-2-9b-vl-q2_0",
            name: "PrismML Bonsai 2 9B with images Q2_0",
            files: [
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-9B-gguf/resolve/82265ccc78ddaac4700286a35e9badcc32376dd9/Ternary-Bonsai-2-9B-Q2_0.gguf",
                 "Ternary-Bonsai-2-9B-Q2_0.gguf"),
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-9B-gguf/resolve/82265ccc78ddaac4700286a35e9badcc32376dd9/Ternary-Bonsai-2-9B-mmproj-BF16.gguf",
                 "Ternary-Bonsai-2-9B-mmproj-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 4_200_000_000,
            downloadSize: 3_478_344_992
        )
        await registerMultiFile(
            id: "ternary-bonsai-2-27b-vl-q2_0",
            name: "PrismML Bonsai 2 27B with images Q2_0",
            files: [
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-27B-gguf/resolve/839bd57023c1558945afea70a74fa83c054f35f9/Ternary-Bonsai-2-27B-Q2_0.gguf",
                 "Ternary-Bonsai-2-27B-Q2_0.gguf"),
                ("https://huggingface.co/prism-ml/Ternary-Bonsai-2-27B-gguf/resolve/839bd57023c1558945afea70a74fa83c054f35f9/Ternary-Bonsai-2-27B-mmproj-BF16.gguf",
                 "Ternary-Bonsai-2-27B-mmproj-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 9_500_000_000,
            downloadSize: 8_557_154_784
        )
        await registerMultiFile(
            id: "qwen3-vl-8b-instruct-q4_k_m",
            name: "Qwen3-VL 8B Instruct Q4_K_M",
            files: [
                ("https://huggingface.co/Qwen/Qwen3-VL-8B-Instruct-GGUF/resolve/f982a07559d4a2f6c8744d840bf6fccab30eea96/Qwen3VL-8B-Instruct-Q4_K_M.gguf",
                 "Qwen3VL-8B-Instruct-Q4_K_M.gguf"),
                ("https://huggingface.co/Qwen/Qwen3-VL-8B-Instruct-GGUF/resolve/f982a07559d4a2f6c8744d840bf6fccab30eea96/mmproj-Qwen3VL-8B-Instruct-F16.gguf",
                 "mmproj-Qwen3VL-8B-Instruct-F16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 8_000_000_000,
            downloadSize: 6_186_814_624
        )
        await registerMultiFile(
            id: "nemotron-3.5-bolt-e4b-q4_k_m",
            name: "NVIDIA Nemotron 3.5 Bolt E4B with images Q4_K_M",
            files: [
                ("https://huggingface.co/nvidia/NVIDIA-Nemotron-3.5-Bolt-E4B-4GB/resolve/f42033d1f1cbbb6c01610ee05d33644e7a611f49/Nemotron-3.5-Bolt-E4B-Q4_K_M.gguf",
                 "Nemotron-3.5-Bolt-E4B-Q4_K_M.gguf"),
                ("https://huggingface.co/nvidia/NVIDIA-Nemotron-3.5-Bolt-E4B-4GB/resolve/f42033d1f1cbbb6c01610ee05d33644e7a611f49/Nemotron-3.5-Bolt-E4B-mmproj-BF16.gguf",
                 "Nemotron-3.5-Bolt-E4B-mmproj-BF16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 9_000_000_000,
            downloadSize: 7_171_998_464
        )
        await registerMultiFile(
            id: "inkling-2-mini-ud-q4_k_m",
            name: "Thinking Machines Inkling 2 Mini 26B UD-Q4_K_M",
            files: [
                ("https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/8078d149286eec7193795413b9e0643da6d11fa1/Inkling-2-Mini-UD-Q4_K_M.gguf",
                 "Inkling-2-Mini-UD-Q4_K_M.gguf"),
                ("https://huggingface.co/unsloth/Inkling-2-Mini-GGUF/resolve/8078d149286eec7193795413b9e0643da6d11fa1/mmproj-F16.gguf",
                 "mmproj-F16.gguf")
            ],
            framework: .llamaCpp,
            modality: .multimodal,
            memoryRequirement: 20_000_000_000,
            downloadSize: 17_249_892_768
        )
        #endif
        #endif

        // QHexRT/HNPU bundles are Qualcomm-Android-only and are intentionally
        // not registered on Apple platforms.

        // --- Apple Neural Engine (neurt engine, COREML framework) ---------------
        // The Apple peer of the Android HNPU entries above: a prebuilt Core ML
        // bundle that decodes entirely on the Neural Engine.
        //
        // The URL is an HF FOLDER ref (last segment has no extension), so the SDK
        // downloads every file under it with nested paths preserved — required
        // here because a .mlpackage is a DIRECTORY, not a file. Do not "fix" this
        // into a /resolve/ file URL; that degrades to a single-file download.
        //
        // 8-bit weight-only is the shipped precision, and on a phone it is the
        // ENABLING one rather than an optimization: fp16 needs 5.72 GiB resident
        // with a 1240 MB single weight file (over the ~1 GB iOS per-file cap),
        // while this measures 3.20 GiB peak RSS.
        //
        // `_c6` is the SIX-chunk build and that suffix is load-bearing, not
        // cosmetic. The 4-chunk sibling (lut8_g32) is the identical precision but
        // peaks at a 654 MB graph, which sits in the 500 MB-1 GB band measured
        // NON-DETERMINISTIC on a real iPhone — the same file passed once and was
        // SIGKILLed twice with nothing else changed. Every graph here is under
        // 411 MB, inside the tier measured 100% reliable (Gate P PASS). Splitting
        // deeper cost no throughput: 38.9 vs 39.1 tok/s.
        await registerLLM(
            id: "lfm2.5-2.6b-ane",
            name: "LFM2.5 2.6B (NeuRT / Neural Engine)",
            // Repo casing is EXACT on purpose. The HF tree API answers 200 for
            // runanywhere/LFM2.5-2.6B_ANE and 307 for the lowercase spelling, so a
            // lowercased id only works if the transport follows redirects.
            url: "hf.co/runanywhere/LFM2.5-2.6B_ANE/lut8_g32_c6",
            framework: .coreml,
            modality: .language,
            // Peak RSS, NOT a download-size claim, even though the URL-form
            // registerModel mirrors memoryRequirement into downloadSizeBytes
            // (RunAnywhere+Storage.swift). For an HF FOLDER ref commons throws
            // that mirrored value away and stamps the resolver's live tree
            // total instead — register_model_from_url.cpp `register_from_hf_folder`,
            // "prefer the resolver's live folder total" — which is 3_257_702_729 B
            // (3.03 GiB) for this folder. So the post-finalize size floor
            // (80% of expected, download_orchestrator.cpp `validate_downloaded_sizes`)
            // compares against the true total and cannot reject this bundle.
            memoryRequirement: 3_450_000_000,
            supportsThinking: true
        )

        // The two small siblings, same engine, same folder-ref rules as above.
        //
        // `int8/` is a PRECISION SIBLING DIR, not a variant probed at runtime.
        // Unlike QHexRT (where v75/v79/v81 is arch-pinned and resolved on
        // device), one Core ML bundle runs on every Apple device, so the
        // precision is a quality/size choice the CATALOG makes — see
        // engines/neurt/neurt_bundle_policy.h, `resolve_variant` is NULL on
        // purpose. Point at `fp16/` instead to A/B the reference bundle.
        //
        // int8 is chosen over fp16 on measurement, not on size alone: linear
        // per-channel int8 scored equal-or-better than fp16 on teacher-forced
        // parity for both models AND had the LOWER on-ANE error floor, because
        // narrowing the weight range narrows what flows into the ANE's fp16
        // accumulation. It is also ~2x the decode rate at half the bytes.
        //
        // Each bundle is TWO graphs (`chunk0` + `lmhead`) and no more: both
        // models are small enough that chunk planning returns a single body
        // chunk, so there are no per-token host round-trips between chunks the
        // way the 6-chunk 2.6B has. Every graph is far inside the size tier
        // measured 100% reliable on an iPhone (Gate P PASS for both).
        //
        // supportsThinking is FALSE for both, deliberately. Their chat template
        // has no `enable_thinking` switch — it only PRESERVES thinking already
        // present in history — and the 230M card explicitly rules out
        // reasoning-heavy use. Declaring it true would make the app offer a
        // toggle that prepends /no_think to a model that never emits <think>.
        await registerLLM(
            id: "lfm2.5-230m-ane",
            name: "LFM2.5 230M (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/LFM2.5-230M_ANE/int8",
            framework: .coreml,
            modality: .language,
            // Peak RSS with ~15% headroom, measured under `neurt_generate` on
            // Apple silicon: 449 MB resident for a full prefill+decode. NOT a
            // download claim — the live HF folder total (369 MB) is what the
            // post-download size floor compares against for a folder ref.
            memoryRequirement: 520_000_000
        )
        await registerLLM(
            id: "lfm2.5-350m-ane",
            name: "LFM2.5 350M (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/LFM2.5-350M_ANE/int8",
            framework: .coreml,
            modality: .language,
            // Measured 575 MB peak RSS + ~15%; HF folder total is 494 MB.
            memoryRequirement: 660_000_000
        )
        logger.info("Apple Neural Engine models registered")

        // --- Speech on the Neural Engine (neurt engine, COREML framework) -------
        // The first ASR bundle on this engine. Same folder-ref rules as the LLM
        // entries above: the last segment has no extension, so the SDK pulls every
        // file under the repo with nested paths preserved, which a .mlpackage
        // needs because it is a DIRECTORY.
        //
        // TWO graphs, `encoder` and `step`, and the decode loop between them runs
        // on the host: the joint predicts a token AND a duration, and the duration
        // decides how many encoder frames to skip. That is a runtime-dependent
        // branch, which a static Core ML graph cannot express.
        //
        // Measured on an M4 Max through the SDK's own speech interface: word error
        // rate 0.0000 against LibriSpeech 1272-128104-0000, 96 ms for a 5.9 s clip.
        // The iOS SIMULATOR HAS NO NEURAL ENGINE, so Core ML runs this on the CPU
        // there and the timing means nothing; a device build is the only place the
        // ANE numbers are real.
        //
        // The repo is PRIVATE, so this entry only downloads for an account with
        // access. Side-load the bundle into the app's Models directory to test
        // without one.
        //
        // memoryRequirement is peak RSS with headroom, not the download. The
        // download is the resolver's live folder total (1.26 GB), which commons
        // stamps itself for an HF folder ref.
        await registerLLM(
            id: "parakeet-tdt-0.6b-v3-ane",
            name: "Parakeet TDT 0.6B v3 (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/parakeet-tdt-0.6b-v3_ANE",
            framework: .coreml,
            modality: .speechRecognition,
            memoryRequirement: 1_600_000_000
        )

        // The first ANE EMBEDDING row. docs/BUNDLE_CONTRACT.md (neurun) listed this exact bundle
        // as the one that "loads, undrivable": its manifest parsed and its encoder graph bound,
        // but the SDK's neurt engine filled no `embedding_ops`, so nothing could drive it. Gate B
        // on an M4 Max: cosine vs the fp32 gold min 0.9588 / mean 0.9890, and relevant ranked
        // above irrelevant in 4/4 gold records.
        //
        // NOTE: this row is only REACHABLE because ModelSelectionSheet's `.ragEmbedding` context
        // gained `.coreml` — its allowedFrameworks was [.llamaCpp, .onnx, .mlx], so the row would
        // have passed the `.embedding` category check and then been dropped from the picker with
        // no error, exactly like the QHexRT models that `list()` used to hide.
        await registerLLM(
            id: "nemotron3-embed-1b-ane",
            name: "Nemotron-3-Embed-1B (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/Nemotron-3-Embed-1B-BF16_ANE",
            framework: .coreml,
            modality: .embedding,
            // Peak RSS with headroom for a 16L/2048-hidden encoder at seq 128. NOT the download —
            // commons stamps the resolver's live folder total (2.1 GB) for an HF folder ref.
            memoryRequirement: 2_600_000_000
        )

        // The first ANE RERANK row. Its `score` graph role was outside NeuRT's manifest role
        // vocabulary, so the published bundle was rejected before a graph was ever touched. Gate on
        // an M4 Max: positive beats negative on 5/5 gold triples, matching the reference exactly.
        //
        // Reachability caveat, deliberately recorded rather than hidden: `.rerank` has NO
        // ModelSelectionContext and no UI surface anywhere in this app, and RAG's own reranking is
        // LLM-pointwise rather than going through the rerank primitive. So this row is selectable
        // through the models browser but nothing consumes it yet.
        await registerLLM(
            id: "nv-rerankqa-1b-v2-ane",
            name: "NV-RerankQA-1B-v2 (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/llama-3.2-nv-rerankqa-1b-v2_ANE",
            framework: .coreml,
            modality: .rerank,
            memoryRequirement: 2_800_000_000
        )

        // The first ANE VLM row. The runtime runs the vision tower, splices its 256 visual tokens
        // over the prompt's <IMG_CONTEXT> positions, then drives the ordinary chunked text decode.
        // Gate on an M4 Max: reproduced all 3 gold generations EXACTLY, word for word, including
        // prompt-token counts. The app's `.vlm` picker context has allowedFrameworks nil, so this
        // row is reachable without a filter change — unlike the embedding row above.
        await registerLLM(
            id: "internvl3_5-1b-ane",
            name: "InternVL3.5 1B (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/InternVL3_5-1B_ANE",
            framework: .coreml,
            modality: .multimodal,
            memoryRequirement: 2_600_000_000
        )

        // The first ANE IMAGE-EMBEDDING row. Pixels -> vector, for retrieval and similarity —
        // distinct from VLM (image + prompt -> text). Serves RAC_PRIMITIVE_EMBED_IMAGE, the slot
        // promoted from reserved_slot_3 in ABI v10. Gate on an M4 Max: cosine vs the fp32 gold min
        // 0.9919 / mean 0.9979, each augmented image ranking its original first (2/2).
        //
        // `.vision` is in the `.vlm` picker context's relevantCategories and that context sets
        // allowedFrameworks nil, so this row is reachable without a filter change.
        await registerLLM(
            id: "siglip2-base-256-ane",
            name: "SigLIP2 base-256 (NeuRT / Neural Engine)",
            url: "hf.co/runanywhere/siglip2-base-patch16-256_ANE",
            framework: .coreml,
            modality: .vision,
            memoryRequirement: 400_000_000
        )

        // --- The SAME model on the other two accelerators -----------------------
        // LFM2.5-2.6B is registered three ways on purpose, so one model can be
        // compared across CPU (llama.cpp), GPU (MLX) and the Neural Engine
        // (neurt) on identical hardware. 4-bit for both: it is the smallest
        // quantization either backend ships for this model and keeps each under
        // ~1.6 GB, well below the ANE bundle's 3.03 GiB download.
        #if canImport(LlamaCPPRuntime)
        await registerLLM(
            id: "lfm2.5-2.6b-q4-k-m",
            name: "LFM2.5 2.6B Q4_K_M (CPU)",
            url: "https://huggingface.co/LiquidAI/LFM2.5-2.6B-GGUF/resolve/main/LFM2.5-2.6B-Q4_K_M.gguf",
            framework: .llamaCpp,
            memoryRequirement: 1_674_575_872
            // Always thinks and has no switch for it, so it does not claim one.
        )
        #endif
        // MLX ships each precision in its OWN SUBFOLDER, so this is a folder ref
        // (last segment has no extension) — the SDK pulls config, tokenizer and
        // weights together. A /resolve/ URL to the .safetensors alone would omit
        // the config and tokenizer and fail to load.
        await registerLLM(
            id: "lfm2.5-2.6b-mlx-4bit",
            name: "LFM2.5 2.6B 4-bit (GPU/MLX)",
            url: "hf.co/LiquidAI/LFM2.5-2.6B-MLX/4bit",
            framework: .mlx,
            memoryRequirement: 1_583_349_760,
            supportsThinking: true
        )
        // Only the ANE and MLX registrations above are unconditional; the CPU one
        // is compiled out when LlamaCPPRuntime is not linked, so do not claim it.
        #if canImport(LlamaCPPRuntime)
        logger.info("LFM2.5-2.6B registered on all three accelerators")
        #else
        logger.info("LFM2.5-2.6B registered on ANE and GPU/MLX; CPU (llama.cpp) not linked")
        #endif

        // --- LoRA adapters ------------------------------------------------------
        // Mirrors Android `ModelBootstrap.seedLora` / `ModelCatalog.loraAdapters`.
        #if canImport(LlamaCPPRuntime)
        // LoRA adapters are not registered: the only adapter shipped is trained for
        // qwen2.5-0.5b, which this catalog no longer carries. Re-add both together.
        logger.info("LoRA adapters skipped: no adapter matches the current catalog")
        #endif

        // The first ANE TEXT-TO-SPEECH row, and NeuRT's last null primitive filled. Kokoro-82M
        // across three Core ML graphs (duration -> decode -> gen) plus two host seams that are not
        // expressible as ANE ops: the duration->alignment expansion and the harmonic source. Ships
        // its own G2P lexicon, so no runtime phonemizer is needed.
        //
        // Requires SDK 0.20.34, not 0.20.33. The slot shipped in .33, but the engine emitted int16
        // PCM where every other engine emits float32 under the same AUDIO_FORMAT_PCM enum -- which
        // names a container and carries no bit depth -- so audio came out half-length and
        // saturated with no error anywhere. Fixed in the 0.20.34 engine.
        //
        // `.tts` sets allowedFrameworks nil, so this row is reachable without a picker change.
        await registerArchive(
            id: "kokoro-82m-ane",
            name: "Kokoro 82M (NeuRT / Neural Engine)",
            url: "https://huggingface.co/runanywhere/Kokoro-82M_ANE/resolve/main/"
                + "kokoro-82m_ANE.zip",
            framework: .coreml,
            modality: .speechSynthesis,
            archive: .zip,
            structure: .nestedDirectory,
            // 145.9 MB download; the three graphs plus a 4.3 MB G2P lexicon resident.
            memoryRequirement: 400_000_000
        )

        // --- Image generation (CoreML diffusion; Apple only) --------------------
        // Apple's palettized Stable Diffusion 1.5. The id matches the built-in
        // diffusion registry (diffusion_model_registry.cpp) and RCLI's `sd15`
        // row, so all three surfaces resolve the same model.
        //
        // `.nestedDirectory` is load-bearing. The published zip extracts to ONE
        // directory -- coreml-stable-diffusion-v1-5-palettized_split_einsum_v2_
        // compiled/ -- holding TextEncoder/Unet/VAEDecoder/VAEEncoder/
        // SafetyChecker .mlmodelc plus vocab.json and merges.txt, all at that
        // single level. That is exactly find_nested_directory()'s one-level
        // descent. `.directoryBased` would hand the engine the extraction root
        // and it would find no models there. (Note the repo TREE is laid out as
        // split_einsum_v2/compiled/ -- a different shape from the zip, and easy
        // to confuse with it.)
        //
        // Registering this row also retires the "Image Generation (coming soon)"
        // placeholder: SimplifiedModelsView hides it as soon as a real
        // .imageGeneration family is registered.
        await registerArchive(
            id: "stable-diffusion-v1-5-coreml",
            name: "Stable Diffusion 1.5 (CoreML)",
            url: "https://huggingface.co/apple/coreml-stable-diffusion-v1-5-palettized/"
                + "resolve/main/"
                + "coreml-stable-diffusion-v1-5-palettized_split_einsum_v2_compiled.zip",
            framework: .coreml,
            modality: .imageGeneration,
            archive: .zip,
            structure: .nestedDirectory,
            // The download is 1.57 GB (HF file metadata). This is the RUNTIME
            // budget, which gates can_run: split-einsum keeps the resident set
            // near the weights, and understating it would offer the model on
            // devices that then OOM mid-denoise.
            memoryRequirement: 2_000_000_000
        )

        logger.info("All modules and models registered")
    }

    // MARK: - Registration helpers

    private struct CatalogModelFile: Sendable {
        let url: String
        let filename: String
        let isRequired: Bool
        let sizeBytes: Int64?
        let checksumSHA256: String?

        init(
            url: String,
            filename: String,
            isRequired: Bool = true,
            sizeBytes: Int64? = nil,
            checksumSHA256: String? = nil
        ) {
            self.url = url
            self.filename = filename
            self.isRequired = isRequired
            self.sizeBytes = sizeBytes
            self.checksumSHA256 = checksumSHA256
        }
    }

    // The upstream OpenVoiceOS export omits three metadata_props entries Sherpa
    // requires, so it cannot be loaded as published. This repo is that export
    // with the entries added; provenance and a reproduction script live in its
    // model card.
    private static let parakeetCTCSherpaFiles: [CatalogModelFile] = {
        let baseURL =
            "https://huggingface.co/runanywhere/sherpa-onnx-nemo-parakeet-ctc-1.1b-int8/resolve/" +
            "48a549f552774db3cd09dd1548f3d1a2b37bc7c5"
        return [
            CatalogModelFile(
                url: "\(baseURL)/model.int8.onnx",
                filename: "model.int8.onnx",
                sizeBytes: 1_110_014_145,
                checksumSHA256:
                    "62f73c17a5301c048c7273cf24ef1cd0c3621d3625c5415fbafe5633d7bf2f98"
            ),
            CatalogModelFile(
                url: "\(baseURL)/tokens.txt",
                filename: "tokens.txt",
                sizeBytes: 10_374,
                checksumSHA256:
                    "ed16e1a4e3a3aa379138c0b1888e5d49f993c9d512b2be4d46e90a87afd54921"
            )
        ]
    }()

    private static func makeDescriptor(
        for file: CatalogModelFile,
        modality: ModelCategory
    ) -> RAModelFileDescriptor? {
        guard let fileURL = URL(string: file.url) else { return nil }
        var descriptor = RAModelFileDescriptor(
            url: fileURL,
            filename: file.filename,
            isRequired: file.isRequired
        )
        descriptor.role = RunAnywhere.inferModelFileRole(
            filename: file.filename,
            modality: modality
        )
        if let sizeBytes = file.sizeBytes {
            descriptor.sizeBytes = sizeBytes
        }
        if let checksumSHA256 = file.checksumSHA256 {
            descriptor.checksumSha256 = checksumSHA256
        }
        return descriptor
    }

    private static func registerLLM(
        id: String,
        name: String,
        url: String,
        framework: InferenceFramework,
        modality: ModelCategory = .language,
        memoryRequirement: Int64,
        supportsThinking: Bool = false,
        supportsLora: Bool = false
    ) async {
        guard framework != .mlx || mlxCatalogEnabled else { return }
        do {
            _ = try await RunAnywhere.models.register(
                .url(
                    url,
                    name: name,
                    framework: framework,
                    category: modality,
                    id: id,
                    memoryRequirementBytes: memoryRequirement,
                    supportsThinking: supportsThinking,
                    supportsLora: supportsLora
                )
            )
        } catch {
            logger.warning("Failed to register model \(id, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func registerArchive(
        id: String,
        name: String,
        url: String,
        framework: InferenceFramework,
        modality: ModelCategory,
        archive: ArchiveType,
        structure: ArchiveStructure,
        memoryRequirement: Int64
    ) async {
        guard framework != .mlx || mlxCatalogEnabled else { return }
        do {
            _ = try await RunAnywhere.models.register(
                .archive(
                    url,
                    structure: structure,
                    name: name,
                    framework: framework,
                    category: modality,
                    archiveType: archive,
                    id: id,
                    memoryRequirementBytes: memoryRequirement
                )
            )
        } catch {
            logger.warning("Failed to register archive model \(id, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private static func registerMultiFile(
        id: String,
        name: String,
        files: [(url: String, filename: String)],
        framework: InferenceFramework,
        modality: ModelCategory,
        memoryRequirement: Int64,
        contextLength: Int? = nil,
        supportsThinking: Bool = false,
        downloadSize: Int64? = nil,
        cuaProfile: String? = nil
    ) async {
        await registerMultiFile(
            id: id,
            name: name,
            files: files.map { CatalogModelFile(url: $0.url, filename: $0.filename) },
            framework: framework,
            modality: modality,
            memoryRequirement: memoryRequirement,
            contextLength: contextLength,
            supportsThinking: supportsThinking,
            downloadSize: downloadSize,
            cuaProfile: cuaProfile
        )
    }

    private static func registerMultiFile(
        id: String,
        name: String,
        files: [CatalogModelFile],
        framework: InferenceFramework,
        modality: ModelCategory,
        memoryRequirement: Int64,
        contextLength: Int? = nil,
        supportsThinking: Bool = false,
        downloadSize: Int64? = nil,
        cuaProfile: String? = nil
    ) async {
        guard framework != .mlx || mlxCatalogEnabled else { return }
        let descriptors = files.compactMap { makeDescriptor(for: $0, modality: modality) }
        guard descriptors.count == files.count else {
            logger.warning("Invalid multi-file URL list for model \(id, privacy: .public)")
            return
        }
        do {
            _ = try await RunAnywhere.models.register(
                .multiFile(
                    descriptors,
                    id: id,
                    name: name,
                    framework: framework,
                    category: modality,
                    memoryRequirementBytes: memoryRequirement,
                    downloadSizeBytes: downloadSize,
                    contextLength: contextLength,
                    supportsThinking: supportsThinking,
                    cuaProfile: cuaProfile
                )
            )
        } catch {
            logger.warning("Failed to register multi-file model \(id, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }
}
