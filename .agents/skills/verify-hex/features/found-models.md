# Found on this computer

Hex scans the Hugging Face cache for compatible GGUF files another app
already downloaded. A catalog model's exact file counts as found. Another
compatible file is listed as `custom-…` "not tested by Hex". Using either
checks the full SHA-256 once and loads it where it is. Hex never writes,
moves, or deletes inside the cache.

## Sub-features

- `found-list`: `hex model list` shows `found: owner/name@rev` for a catalog
  match and `(not tested by Hex)` for another file.
- `found-use-catalog`: `hex model use <catalog id>` checks the file in place
  and writes `models/found/<id>.json`.
- `found-use-custom`: `hex model use custom-…` for a found non-catalog file
  checks it and records it under `models/custom/`.
- `found-transcribe`: a found model transcribes the speech fixture.
- `found-forget`: `hex model remove <found custom id>` forgets Hex's record
  and leaves the cache file.
- `found-cache-untouched`: every file in the cache keeps its size and mtime.

## How to get to it (user POV)

- Run `hex model list`, `hex model use <id>`, or `hex model remove <id>`.
- Open the picker: "Found on this computer" groups and cards.

## Driving it with hexv

Preconditions:

- `hexv launch --hub real`. The person's HF cache holds at least one
  transcribe.cpp GGUF. Without one, report "not run: no GGUF in the HF
  cache".
- `hexv doctor` passes. `hexv speech-fixture` has run.

- **Cache before.** Run `hexv hub-snapshot before`.
- **List.** Run `hexv cli model list --json | jq '.models[] |
  select(.source|startswith("found"))'`. Each found file has
  `installed: true`. A catalog match keeps its catalog id, and others read
  `custom-…` with "(not tested by Hex)" in `source`.
- **Use a catalog match.** Run `hexv cli --net model use <catalog id> --json`.
  Expect `status: "done"`; the full check takes about 3 s for 731 MB. Then
  `ls <run>/data/models/found` lists `<id>.json`, and `status --json | jq
  .model` shows that id with `error: null`.
- **Transcribe.** Run `hexv cli transcribe
  <run>/evidence/fixtures/speech.wav --model <catalog id> --json`. `.text`
  matches `fixtures/speech.txt`.
- **Use a non-catalog file** (when one is listed). Run `hexv cli model use
  custom-<id> --json`. Expect `status: "done"`. Its receipt appears under
  `<run>/data/models/custom/`, and no `.gguf` copy appears there.
- **Forget.** Switch back to the catalog match, then run `hexv cli model
  remove custom-<id>`. It exits 0 and the custom id leaves `model list`
  (or reads as not found).
- **Cache after.** Run `hexv hub-snapshot after`, then `diff
  <run>/evidence/hub-before.txt <run>/evidence/hub-after.txt`. Expect no
  output.

## Gotchas

- The scan runs in the app, so the cache it reads is the app's
  `HF_HUB_CACHE` at launch. Choose it with `launch --hub`, not by exporting
  a variable for one CLI call.
- A 2 GB found file takes several seconds to hash on first use. Poll
  `status --json` until `preparing` is `null`.
- `--hub real` reads the person's real cache. Run `hub-snapshot` before and
  after every such run, never only after.
- Labs-hidden catalog models (for example Parakeet Ultra with its lab off)
  are dropped from the list by design.
