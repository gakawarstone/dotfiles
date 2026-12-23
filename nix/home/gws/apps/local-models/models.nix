# Local models for llama.cpp. This is plain data: Home Manager turns each entry
# into the user service local-<name>, and `make models` downloads the files.
# See docs/local-models.md before adding a model.
let
  # A commit in the URL keeps a later upload from changing the file.
  huggingFace =
    repo: revision: name:
    "https://huggingface.co/${repo}/resolve/${revision}/${name}";

  qwen4 = huggingFace "lmstudio-community/Qwen4-35B-A3B-GGUF" "bfb8d610311d828f233e15a756c7e99210ec1bf2";
in
{
  qwen = {
    title = "Qwen";
    # OpenCode and pi look for this name on the LM Studio port.
    alias = "qwen/qwen4-35b-a3b";
    port = 1234;
    model = rec {
      name = "Qwen4-35B-A3B-Q4_K_M.gguf";
      url = qwen4 name;
      size = 36078191840;
      sha256 = "f471cd0986419792f35f7f8459f710490375c91eec7960a3a72bbde8fd50b88b";
    };
    # Optional: the projector for image input.
    mmproj = rec {
      name = "mmproj-Qwen4-35B-A3B-BF16.gguf";
      url = qwen4 name;
      size = 902821984;
      sha256 = "af28c20c2a8a0f2f1779f0bef109178724cac9c6c257e17d2e178c217c55e26a";
    };
    args = [
      "--ctx-size 32768 --parallel 1 --flash-attn on --jinja"
      # Fill free VRAM, keep the other MoE experts in RAM, and leave room for the desktop.
      "--fit on --fit-target 1536"
      "--spec-type draft-mtp --spec-draft-n-max 2"
    ];
  };
}
