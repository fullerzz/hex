# Hex supplied-model verification map

This folder is the maintained source for verifying Hex's supplied-model
behavior on this fork. The fork never downloads a speech model, detector, or
cleanup model. Every model is a file the person supplies
(`docs/features/own-models.md`). Read this index first, then use the
matching feature file as the recipe.

## Baseline preconditions

- macOS. Run `hexv build`, then `hexv launch` on a new run ID. Each feature
  says whether it needs `--hub real` or `--first-run`.
- `hexv doctor` exits 0.
- Supplied files:
  - `hexv gguf` prints a transcribe.cpp GGUF speech model.
  - `hexv detector` prints the Silero VAD v6.2 file.
  - `HEX_VERIFY_CLEANUP_ARCHIVE` names `HexCleanupTagger-1.mlpackage.zip`, for the cleanup model only.
- `hexv speech-fixture` has written `evidence/fixtures/speech.wav` for the
  transcribe steps.
- Never drive an instance this run did not launch. Never drive the person's
  `Hex.app` or `Hex-Local.app`.

## Driving conventions

- Every action goes through `hexv cli …` or `hexv ax …`. Both log to `evidence/`.
- Treat commands as literal. Read ids such as `custom-…` from command output,
  never from this map. The id depends on the file's SHA-256.
- Assert with `--json` output and `jq` where the command offers it. Human
  output is for the person.
- Each mutation is followed by a read-only second view: `model list`,
  `status --json`, or `ls -la` of `<run>/data/models`.
- Record each assertion's result with `hexv note "<feature-id>: PASS|FAIL …"`.

## Proof and skip reporting

- **CLI proof** is the evidence file with command, exit code, stdout, and stderr.
- **UI proof** is an `ax find` or `ax texts` record from this run's window.
  `--snap` fixture renders are never proof.
- **"Never downloads" proof** needs three things together:
  - `cli --net` saw no non-loopback socket.
  - `status.model.error` asks for a file.
  - No model file appeared under `data/models`.
- **A missing precondition**, such as no cleanup archive, is reported as not
  run, with the reason. It never counts as a pass.
- **An entry point that cannot be driven** is reported as not driven. Never
  substitute another entry point: CLI import does not prove "Add model file…".

## Known failures (2026-11-28, HEAD 99509f68)

The contract says no copy offers a download. These outputs contradict it.
Journeys assert the contract, so these steps fail until fixed:

- `hex model install <missing id>` prints "Downloading … (731 MB); Hex
  switches to it once it's ready" and exits 0. Nothing downloads.
- `hex model use <missing id>` errors with "`hex model install …` downloads it (731 MB)".
- `hex model list` shows `(download)` and JSON `"source": "download"` for
  catalog models not on this computer.
- Importing a non-speech GGUF says "for a model in Hex's list, download it from the list instead".
- A wrong `--speech-detector` file says "downloaded 1000 bytes for the speech detector".
- A wrong `--cleanup` file leaves `models/cleanup/.install.lock`. The docs
  say "nothing left behind".
- The fixture scene `picker-custom-models` still reads "A big download" for
  Cohere. The live picker reads the same.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the
user-visible behavior. It then has exactly four H2 sections, in this order:

1. `Sub-features`
2. `How to get to it (user POV)`
3. `Driving it with hexv`, which starts with `Preconditions:` and uses
   labeled bullets: action, exact command, observable result.
4. `Gotchas`

## Features

- [Supplied only, never downloads](./supplied-only.md): a missing model
  asks for a file, and nothing is fetched.
- [Import a model file](./import-model-file.md): copy in a GGUF, list it,
  use it, transcribe with it, rename it, and remove it.
- [Found on this computer](./found-models.md): HF cache scan, use in place,
  receipts, forget, with the cache untouched.
- [Speech detector](./speech-detector.md): Silero only from a supplied
  file, checked, and a wrong file refused.
- [Cleanup model](./cleanup-model.md): Labs › Clean up what I say's archive
  only from a supplied file.
- [Onboarding model step](./onboarding-model-step.md): the first run asks
  for a file or lists found ones, starts nothing by itself, and Continue
  checks the pick in place.
