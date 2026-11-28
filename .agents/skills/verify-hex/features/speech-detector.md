# Speech detector

Hex uses the Silero VAD v6.2 speech detector only after the person supplies
the pinned file. `hex model import --speech-detector <file>` copies it,
checks the copy's size and SHA-256, and installs it into `models/`. A wrong
file is refused, and its staged copy is removed. Without the detector, Hex
falls back to a level-only silence check and never fetches it.

## Sub-features

- `detector-absent`: a fresh data folder has no detector, and nothing
  fetches one.
- `detector-import`: the pinned file installs as
  `models/silero-vad-v6.2-F32.gguf` with a `.verified.json` receipt.
- `detector-refuse`: a wrong file is refused with "That isn't the speech
  detector", and nothing is installed.
- `detector-original`: the supplied original is unchanged.

## How to get to it (user POV)

- Run `hex model import --speech-detector <file>`, or `just
  import-detector <file>` with this fork's justfile.

## Driving it with hexv

Preconditions:

- A fresh `hexv launch`. `hexv doctor` passes.
- `DET=$(hexv detector)` succeeds.

- **Absent.** Run `ls <run>/data/models 2>&1`. It shows no `silero-vad-*`
  (or no folder at all).
- **Refuse.** Make a junk file: `head -c 1000 /dev/urandom >
  <run>/evidence/fixtures/junk.gguf`. Run `hexv cli --net model import
  --speech-detector <run>/evidence/fixtures/junk.gguf`. It exits 1, and
  stderr starts "That isn't the speech detector
  (silero-vad-v6.2-F32.gguf). Choose another file." `ls -la
  <run>/data/models` shows no `silero-vad-*` and no staged partial.
- **Import.** Run `hexv note "det $(stat -L -f '%z %m' "$DET")"`, then
  `hexv cli --net model import --speech-detector "$DET"`. It exits 0 and
  stdout reads `installed	speech-detector	<run>/data/models/silero-vad-v6.2-F32.gguf`.
  The file is 1241056 bytes and has a `.verified.json` beside it.
- **Original.** Run `stat -L -f '%z %m' "$DET"`. It matches the note.

## Gotchas

- The wrong-file message ends with "downloaded 1000 bytes for the speech
  detector". That download wording is a known failure, so assert the first
  sentence separately.
- The import runs in the CLI process, not the app. `--net` samples the CLI
  process too.
- `hexv detector` defaults to the person's installed copy in the official
  Hex's data folder. The import reads it only. Prefer `HEX_VERIFY_DETECTOR`
  pointing at a separate copy when one exists.
