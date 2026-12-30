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

The models need the PC's graphics card, so the laptop only gets the launchers.
See [Use the PC from the laptop](#use-the-pc-from-the-laptop).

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
`qwen/qwen4-35b-a3b`, and `local-qwen` also repeats the context size. The pi
model entry is in [local-models.json](../configs/pi/local-models.json).

## Use the PC from the laptop

`local-qwen` and `local-qwen-pi` also work on the laptop. The agent runs on the
laptop with its files, and only the model runs on the PC. The launcher starts the
server on the PC over SSH. `local-qwen-tunnel.service` then forwards port 1234, so
the API stays closed to the network. The tunnel reconnects after sleep or a lost
connection and closes with the last window. After a restart of the PC, open the
launcher again to start the server.

This works only in the home network, with the PC switched on. The server handles
one request at a time, so agents on both machines wait for each other.

The name of the PC is `dotfiles.localModels.remoteHost` in
[laptop.nix](../nix/home/gws/profiles/laptop.nix).
