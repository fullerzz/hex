# Import a model file

A person adds a GGUF speech model they already have. Hex checks its header,
copies it into `models/custom/` with a receipt and manifest, lists it as
`custom-<16 hex>`, and can switch to it and transcribe with it. The original
file is never touched. A file made for another program is refused with its
reason.

## Sub-features

- `import-copy`: `hex model import <file> [--name N]` copies, hashes, and
  prints `imported<TAB>custom-…<TAB><name>`.
- `import-refuse`: a non-speech GGUF (for example Silero VAD) is refused,
  names its architecture, and writes nothing.
- `import-list`: the import is listed as installed with source `imported`.
- `import-use`: `hex model use custom-…` switches to it and `status` names it.
- `import-transcribe`: `hex transcribe <wav> --model custom-…` returns the spoken words.
- `import-picker`: the live picker lists the import by its name.
- `import-rename`: `hex model rename <id> <name>` changes the listed name.
- `import-remove`: removing the selected import is refused. After switching
  away, `remove` deletes only Hex's copy, receipt, and manifest.
- `import-dialog`: Settings' and the picker's "Add model file…" open a file
  dialog. Not driven (Gotchas).

## How to get to it (user POV)

- Run `hex model import <path> [--name N]`, then `hex model use <id>`.
- In Settings › General › Speech model, press "Add model file…"
  (`transcription-add-file`).
- In the picker, open Every model and press "Add model file…" (`add-model-file`).

## Driving it with hexv

Preconditions:

- A fresh `hexv launch` (empty hub). `hexv doctor` passes.
- `SRC=$(hexv gguf)` succeeds. A Parakeet Q8_0 file is about 731 MB, and
  the copy takes about 3 s.
- `hexv speech-fixture` has run.

- **Original before.** Record the source. Run `hexv note "src $(stat -L -f
  '%z %m' "$SRC")"`.
- **Refuse a non-speech file.** Run `hexv cli model import "$(hexv
  detector)"`. It exits 1, stderr says "its architecture is silero_vad, so it
  was made for another program", and `<run>/data/models/custom` holds no
  `.gguf`.
- **Import.** Run `hexv cli model import "$SRC" --name "Verify import"`. It
  exits 0. Stdout is `imported	custom-<16 hex>	Verify import`; save the id
  as `ID`. `ls -la <run>/data/models/custom` shows `<16 hex>.gguf` of the
  source's size, plus `.gguf.verified.json` and `.json`.
- **Original after.** Run `stat -L -f '%z %m' "$SRC"`. It matches the
  "src" note.
- **List.** Run `hexv cli model list --json | jq --arg id "$ID" '.models[] |
  select(.id == $id)'`. Expect `installed: true`, `source: "imported"`, and
  `name: "Verify import"`.
- **Use.** Run `hexv cli model use "$ID" --json`. Expect `status: "done"`
  and `changed: true`. Then `hexv cli status --json | jq .model` shows
  `id == $ID`, `installed: true`, and `error: null`.
- **Transcribe.** Run `hexv cli transcribe <run>/evidence/fixtures/speech.wav
  --model "$ID" --json`. `.text` equals `evidence/fixtures/speech.txt`,
  case-insensitively and ignoring punctuation.
- **Picker.** Run `hexv cli window show settings`, `hexv ax press
  key=transcription-control`, `hexv ax press key=more-models`, and `hexv ax
  find key=all-view`. Then run `hexv ax find "key=all-view >> text=Verify
  import"`. All exit 0. An unscoped match is not proof: the name also shows
  on the Settings row once the import is in use.
- **Rename.** Run `hexv cli model rename "$ID" "Verify renamed"`, then `model
  list --json`: the name is now "Verify renamed".
- **Remove while selected.** Run `hexv cli model remove "$ID"`. It exits 1:
  "is the selected model; choose another with `hex model use` first". The
  files remain.
- **Remove.** Import a second file or use a found model (found-models.md),
  switch to it, then run `hexv cli model remove "$ID"`. It exits 0. The
  `<16 hex>.*` files are gone from `models/custom`, and the source is
  unchanged.

## Gotchas

- **Native open panel not driven.** "Add model file…" opens an `NSOpenPanel`
  sheet (`key=open-panel`). Key events posted to Hex's pid do not open its
  Go-to-folder field, and global keystrokes would land in the person's
  focused app. Report `import-dialog` as not driven. CLI import does not
  prove it. Never `ax tree` while the panel is up: it lists the person's
  Downloads.
- `model import` has no `--json` flag. Parse the tab-separated stdout line.
- Importing the same file again keeps the first import's id and name.
- An import's id is the first 16 hex of its SHA-256, so every run of the same
  file gets the same id.
- `model use` on an import is fast (under 1 s). `transcribe` with Hex
  running uses the app's engine.
