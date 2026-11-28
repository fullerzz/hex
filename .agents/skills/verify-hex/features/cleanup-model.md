# Cleanup model

Labs › Clean up what I say needs a 26 MB Core ML model. This fork installs it
only from the release archive the person supplies (`HexCleanupTagger-1.mlpackage.zip`).
`hex model import --cleanup <file>` copies it, checks size (25906154 bytes)
and SHA-256, unpacks, and compiles it into `models/cleanup/`. A wrong file
installs nothing. Without the model, a dictation pastes words as heard and
History says to add the file.

## Sub-features

- `cleanup-refuse`: a wrong file is refused with the expected size named,
  and nothing is installed.
- `cleanup-import`: the pinned archive installs a compiled model under
  `models/cleanup/`.
- `cleanup-absent-dictation`: with the lab on and no model, History says
  "the cleanup model isn't installed; add it with `hex model import
  --cleanup`". Not driven (Gotchas).

## How to get to it (user POV)

- Run `hex model import --cleanup <archive>`, or `just import-cleanup <archive>`.
- Turn on Labs › Clean up what I say, then dictate.

## Driving it with hexv

Preconditions:

- A fresh `hexv launch`. `hexv doctor` passes.
- For `cleanup-import`, `HEX_VERIFY_CLEANUP_ARCHIVE` names the archive.
  Without it, report "cleanup-import not run: no archive supplied". Never
  fetch one.

- **Refuse.** Run `head -c 1000 /dev/urandom >
  <run>/evidence/fixtures/junk.zip`, then `hexv cli --net model import
  --cleanup <run>/evidence/fixtures/junk.zip`. It exits 1 with "That isn't the
  cleanup model (HexCleanupTagger-1.mlpackage.zip): the file has 1000 bytes;
  the cleanup model has 25906154. Choose another file." `find
  <run>/data/models/cleanup -type f` must list nothing. It fails today:
  `.install.lock` is left.
- **Import.** Run `hexv cli --net model import --cleanup
  "$HEX_VERIFY_CLEANUP_ARCHIVE"`. It exits 0. `find <run>/data/models/cleanup
  -maxdepth 2` shows the compiled model. The archive's size and mtime are
  unchanged.

## Gotchas

- `cleanup-absent-dictation` needs a real dictation, and `hexv` refuses
  `hex dictation`: it would open the microphone and paste into the focused
  app. Report it as not driven.
- The lab is macOS only. Labs toggles go through `hexv cli labs on|off <id>`,
  which edits this run's `settings.json` only.
- No archive is on this machine as of 2026-11-28, so `cleanup-import` is
  expected to report not run.
