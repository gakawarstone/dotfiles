#!/usr/bin/env node

import { LMStudioClient } from "@lmstudio/sdk";

const [model, contextLength] = process.argv.slice(2);
const client = new LMStudioClient({ baseUrl: "ws://127.0.0.1:1234" });

try {
  await client.llm.load(model, {
    identifier: model,
    config: {
      // Keep attention on CUDA while the MoE expert weights stay in system RAM.
      gpu: { ratio: "max", numCpuExpertLayersRatio: "max" },
      llamaCppArgumentsOverride: {
        enabled: true,
        disabledParameters: ["--n-gpu-layers", "--fit"],
        overrideParameters: [
          { key: "--n-gpu-layers", value: "auto" },
          { key: "--fit", value: "on" },
          { key: "--fit-target", value: "1024" },
        ],
        excludeAllConfig: false,
      },
      contextLength: Number(contextLength),
      maxParallelPredictions: 1,
      flashAttention: true,
      offloadKVCacheToGpu: true,
      speculativeDraftMtp: true,
      speculativeDraftMaxTokens: 2,
      llamaKCacheQuantizationType: false,
      llamaVCacheQuantizationType: false,
    },
    verbose: false,
  });
} catch (error) {
  console.error(error.message);
  process.exitCode = 1;
}
