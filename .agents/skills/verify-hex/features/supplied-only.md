# Supplied only, never downloads

When the saved or requested model isn't on this computer, Hex says so, asks
the person for a model file, and fetches nothing. No CLI command, Settings
row, or picker offers a download.

## Sub-features

- `supplied-missing-status`: with no model files, `status` names the missing
  model and asks for a file.
- `supplied-install-missing`: `hex model install <id>` for a missing catalog
  model checks, asks for a file, and fetches nothing.
- `supplied-use-missing`: `hex model use <id>` for a missing model refuses
  and points at a supplied file.
- `supplied-list-wording`: `hex model list` marks missing catalog models
  without offering a download.
- `supplied-picker-wording`: the live picker offers "Use a model file…",
  never Download.

## How to get to it (user POV)

- Run `hex status`, `hex model install <id>`, `hex model use <id>`, or `hex model list`.
- Open Settings › General › Speech model, the picker, then Every model.

## Driving it with hexv

Preconditions:

- A fresh `hexv launch` (empty hub). `hexv doctor` passes.
- `<run>/data/models` does not exist.

- **Missing status.** Read status. Run `hexv cli status --json | jq .model`.
  `installed` is `false`. After the install step, `error` reads "<model>
  isn't on this computer. Choose your model file: Hex doesn't download speech
  models."
- **Install a missing model.** Run `hexv cli --net model install
  parakeet_unified_en`. Exit code 90 fails (a socket was opened). Then run
  `hexv cli status --json | jq .model`: `error` asks for a file and
  `downloaded_bytes` is `0`. `ls <run>/data/models` shows no `.gguf`. Also
  assert the install output: it must not claim a download. It fails today
  (Known failures).
- **Use a missing model.** Run `hexv cli --net model use parakeet_v3 --json`.
  It exits non-zero with `code: not-installed`, and the message must not say
  "downloads". It fails today.
- **List wording.** Run `hexv cli model list --json | jq '[.models[] |
  select(.installed == false) | .source] | unique'`. The contract expects no
  `download` source. It fails today.
- **Picker wording.** Run `hexv cli window show settings`, `hexv ax press
  key=transcription-control`, and `hexv ax press key=more-models`. Then
  `hexv ax texts > /dev/null` and check the logged texts file: each catalog
  row offers "Use a model file…", and no button reads "Download".
- **Proof.** Keep the `--net` evidence files, the status JSON, and an
  `ls -la <run>/data` listing, saved with `hexv note`.

## Gotchas

- `model install` returns at once (exit 0). The check runs in the app, so
  read `status` afterwards, not install's own output.
- A missing model isn't an error until something asks for it. A freshly
  launched status has `error: null`.
- Blurbs such as Cohere's "A big download" are model descriptions, not
  download buttons. Report them under wording, not as a fetch.
- `--net` samples every 100 ms, from the command's start until the app
  stops preparing a model plus 3 s, so a very short connection can be
  missed. Also check `logs/live.ndjson` for `download` events after
  `hexv stop`.
