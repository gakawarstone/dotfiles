# Local models

The PC runs local models with llama.cpp. [models.nix](../nix/home/gws/apps/local-models/models.nix)
lists them with their addresses, pinned revisions and checksums. The files live in
`~/.local/share/llama/models`, not in the Nix store.

```sh
make models
```

This downloads the missing files and verifies all of them. An interrupted download
continues on the next run. A file gets its final name only after its checksum
matches. The command stops before downloading if less than 5 GB would stay free.
If a file that is already there does not match, the command reports it and leaves
it alone. Builds, activation and CI never download models.

The laptop profile does not include this module, because the models need the
PC's graphics card.

## Add a model

1. Add an entry to `models.nix` with its own `port`. Take the commit from the
   history of the Hugging Face repository, and `size` and `sha256` from its API:

   ```sh
   curl -s https://huggingface.co/api/models/<owner>/<repo>/tree/<commit> |
     jq '.[] | {path, size, sha256: .lfs.oid}'
   ```

2. Run `make models` and apply the Home Manager profile.
3. Start it with `systemctl --user start local-<name>`. The API is at
   `http://127.0.0.1:<port>/v1`. The server frees its memory after 15 minutes
   without requests.

To remove a model, delete its entry, apply the profile and delete its files.

`local-qwen` opens OpenCode and `local-qwen-pi` opens pi with the `qwen` model.
Both start the server if needed. They expect port 1234 and the alias
`qwen/qwen4-35b-a3b`, and `local-qwen` also repeats the context size.
