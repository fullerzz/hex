---
name: verify-hex
description: Drive this checkout's Hex (the offline-models fork, macOS only) in an isolated, disposable instance beside the person's own Hex, and prove user-facing behavior with evidence. Focus is the supplied-model contract (never download; import, use, found-in-cache, speech detector, cleanup model) through the real `hex` CLI and the window's Accessibility tree. Use it to verify a change to models, the picker, onboarding's model step, or anything `docs/features/own-models.md` describes, before calling it done.
---

# Verify Hex (supplied models)

You drive the real app: this checkout's `hex` binary, started as its own
instance with an empty data folder, while the person's official Hex keeps
running untouched. Every action goes through one helper, `hexv`, which sets
the isolation environment, records evidence, and refuses commands that could
reach the person's Hex, microphone, screen, or focused app.

The feature map in [`features/README.md`](features/README.md) is the source of
journeys. Read it, then the feature file you are proving.

## Identity and isolation (read first)

The person runs the official Hex (`/Applications/Hex.app`, bundle ID
`anomaly.hex`, data in `~/Library/Application Support/hex`) and this fork's
daily build, Hex Local (`/Applications/Hex-Local.app`, `anomaly.hex.local`,
data in `…/hex-local`). Neither may be launched, quit, signalled, or have its
permissions, data, or settings touched.

- **Binary.** Verify with the binary `hexv build` makes: the bare checkout
  binary, compiled with `HEX_TEST_BUILD=1` and copied into the run's own
  `bin/hex`. The copy pins the run to the exact build, and its path tells
  this run's processes apart from any other. It calls itself
  "Hex Test". Its fallback bundle ID is `anomaly.hex.test` (used by the
  permission guide and managed preferences), and it reads `~/.config/hex-test`
  and never updates. It is ad-hoc signed as `hex` with no app bundle, so macOS
  attributes its permission prompts to the terminal, never to either app's
  grants. Never verify with `/Applications/Hex-Local.app`: it holds the
  person's daily settings, models, and grants.
- **Data.** Each run owns `HEX_APPLICATION_SUPPORT_DIR=<run>/data`. That
  folder holds settings, models, the instance lock, the `local-api.json`
  discovery file, and logs, so the CLI talks only to this run's instance.
  `HEX_DISABLE_UPDATES=1` is always set.
- **Hugging Face cache.** It defaults to an empty per-run hub. `--hub real`
  points the scan at the person's cache. Hex reads that cache only; prove it
  with `hub-snapshot` before and after.
- **Listener.** It stays off (`enable_on_launch: false`, which this fork's
  macOS runtime honors), so there is no microphone, shortcut tap, or paste.
  After launch and after every `cli` command, `hexv` checks
  `listener.running`. If it ever reads `true`, `hexv` stops the instance and
  exits 92. Never press `permission-microphone-allow`, and never set
  `HEX_AUDIO_FIXTURE`: on macOS it marks the microphone ready.
- **CLI allowlist.** `hexv cli` forwards only these commands: `status`,
  `model`, `models`, `transcribe`, `window`, `labs`, `settings`, `quit`,
  `logs`, `history`, `vocabulary`, and `--version`/`--help`. Everything else
  is refused (for example `listen`, `meeting record`, `dictation`, `start`,
  `onboarding`, `commands`). On macOS, `hex start` opens the person's
  installed `Hex.app`.
- **Name.** The instance's menus read "Hex Test" ("Quit Hex Test"), and
  doctor asserts it. It still adds a menu bar item while it runs, and the
  window title reads "Hex".
- **Two runs side by side** are fine with different run IDs: each has its own
  lock, data folder, and API port. Never point two runs at one data folder.

## Setup

Resolve the helper from this skill's real location, not from the cwd:

```sh
VERIFY_DIR="$(cd "$(dirname "$(realpath "<path to this SKILL.md>")")" && pwd)"
TARGET_REPO="$(git -C <the hex checkout> rev-parse --show-toplevel)"
RUN_ID="models-$(date +%Y%m%d-%H%M%S)"
hexv() { "$VERIFY_DIR/scripts/hexv" "$TARGET_REPO" "$RUN_ID" "$@"; }
```

Requirements: macOS, Rust toolchain, `jq`, `swiftc` (Xcode CLT), `say`,
`afconvert`. The terminal needs the Accessibility permission for `ax`
commands; `ax` exits 3 without it. Screen Recording is not assumed:
`screencapture` of the window fails here, so UI proof is Accessibility text.

Run state lives in `${HEX_VERIFY_HOME:-~/.local/state/hex-verify}/<run-id>/`.

## Launch

```sh
hexv build                      # cargo build as Hex Test, copied to <run>/bin/hex; HEAD → evidence/build.txt
hexv launch                     # empty data folder + empty hub, `hex app --hidden`
hexv launch --hub real          # same, scanning the person's HF cache (read-only)
hexv launch --first-run         # writes onboarding-pending instead of onboarding-complete
```

`launch` refuses an existing data folder, so every launch starts from empty
state. It seeds only `settings.json` (listener off) and a marker. It is ready
when `hex status --json` answers with the launched pid, which takes about
2 s with a debug build. Ready state at launch: `listener.running=false`, the
default model `parakeet_unified_en` with `installed=false`, and no
`models/` folder.

`--first-run` makes the tour start. The tour draws as an overlay
(`key=first-run`) inside the window, after the Settings subtree, so look for
it with `ax find key=first-run` after `cli window show`. `--show` launches
without `--hidden`.

## Doctor

Run it first, and again whenever anything looks off. It is read-only.

```sh
hexv doctor
```

Exit 0 only if every check passes:

- The recorded pid is alive.
- That pid runs this checkout's binary.
- Its app menu reads "Quit Hex Test".
- The binary is neither `anomaly.hex` nor `anomaly.hex.local`.
- `status` answers from that pid.
- `local-api.json` is in the run's data folder.
- The listener is off.
- The build's HEAD equals the checkout's HEAD.
- The person's own Hex processes are unchanged since launch.

A `WARN` line means the build had uncommitted tracked changes. Rebuild after
editing source: `hexv build`, then use a new run.

## Drive

**CLI** (primary). Every model journey has a CLI path:

```sh
hexv cli model list [--json]
hexv cli model import <file> [--name N]        # prints: imported<TAB>custom-…<TAB><name>
hexv cli model import --speech-detector <file>
hexv cli model import --cleanup <archive>
hexv cli model use <id> [--language L] --json
hexv cli model install <id> | rename <id> <name> | repair <id> | remove <id>
hexv cli transcribe <audio> --model <id> --json
hexv cli status --json
hexv cli --net <any of the above>   # samples this run's sockets until no model has been
                                    # preparing for 3 s in a row; exit 90 on a connection
                                    # to a non-loopback peer, 91 when observation was
                                    # inconclusive (lsof couldn't see the app, or still preparing)
```

Supplied files: `hexv gguf` prints a speech GGUF (`HEX_VERIFY_GGUF`, else a
Parakeet GGUF in the HF cache). `hexv detector` prints the Silero file
(`HEX_VERIFY_DETECTOR`, else the person's installed copy, read only). The
cleanup archive has no default: set `HEX_VERIFY_CLEANUP_ARCHIVE`. hexv never
downloads anything. A missing file is a failed precondition, so report it.

`hexv speech-fixture ["text"]` writes a 16 kHz WAV of `say` speaking the
text, so a transcript can be checked against known words.

**Window** (Accessibility, by AccessKit key). Open it with
`hexv cli window show [settings|models]`. Then:

```sh
hexv ax press key=transcription-control     # waits up to 10 s for the element
hexv ax find  key=transcription-picker      # exit 0 once present
hexv ax press key=more-models               # compare view -> Every model
hexv ax find  "key=all-view >> text=Verify import"   # `a >> b`: b inside a
hexv ax texts                               # every visible string, for assertions
hexv ax tree [depth]                        # role, key, title, value
```

Stable keys: `transcription-control` (Speech model row, value = model in
use), `transcription-add-file`, `transcription-picker`, `more-models`,
`all-view`, `compare-view`, `picker-back`, `close-picker`, `add-model-file`,
`add-model-in-place` (lab on), `choose-model-file`, and `model0…` (compare
columns). First run: `first-run`, `choose-file-head`, `models`,
`model-list` (radio rows named by model), `use-file`, and `continue`. Scope
text matches to the view you opened (`key=all-view >> …`): the in-use
model's name also shows on the Settings row behind it. Press and poll in one call. Never trust a single dump: the
Accessibility tree builds lazily, so the first read after the window opens
can be empty. Pane switches can also close the picker. `window show` brings
Hex forward, so warn the person before driving the window while they type.

## Evidence

Everything goes to `<run>/evidence/`. Cleanup keeps it. It survives
`cargo clean` and scratchpad clearing.

- `build.txt` and `launch.txt`: HEAD, binary identity, and launch state.
- `NNN-cli-*.txt`: the exact command, exit code, stdout, stderr, and with
  `--net` the non-loopback sockets seen.
- `NNN-ax-*.txt`: each Accessibility action and its output.
- `hub-<label>.txt`: the cache listing for before/after diffs.
- `fixtures/`: the speech WAV and its expected text.
- `logs/`: the instance's `live.ndjson`, `process.log`, and stdout, copied at stop.
- `NOTES.md`: `hexv note "<finding>"` lines, one per assertion or finding.

Proof standards:

- **Exercise the user path.** Use the CLI the person runs or the window
  control they press. Never write `settings.json`, receipts, or manifests by
  hand to fake a state.
- **Pair action with state.** Record the command, then a second read-only
  view of the result: `model list` or `status` after `use`, files under
  `data/models/` after an import, the cache listing after a found-model use.
- **Check side effects.**
  - The original file's size and mtime are unchanged after an import.
  - No `models/` writes appear after a refused import.
  - No non-loopback sockets appear during a "never downloads" step.
- **Assert the documented contract**, even where it fails today; see
  `features/README.md` › Known failures. Never weaken a journey to pass.
- **Know what fixtures prove.** `target/debug/hex app -- --snap <png>
  --scene <scene>` renders fixtures, not this run's state. Label any such
  image "fixture" and never use it as proof.
- **Keep the open-panel tree out of evidence.** Never `ax tree` while a
  native open panel is up: it lists the person's folder contents.

## Cleanup

```sh
hexv stop       # copies logs to evidence, `hex quit --force` our pid, then TERM/KILL only that pid
hexv cleanup    # stop, then delete data/ (model copies), hub/, bin/; keeps evidence/
hexv where      # prints the run and evidence folders
```

Cleanup never kills by name. It signals only the recorded pid, and only
while that pid runs this run's own `bin/hex`; it rechecks before each
signal. It deletes only inside a folder marked `.hexv-run` that sits directly
under the hexv root (only `build` creates that marker). Run IDs must start with a letter or digit. Run `cleanup`
after every failed attempt too. Confirm no strays, before cleanup removes
`bin/`, with `pgrep -fl "^<run>/bin/hex"`.
The evidence folder must still list its files afterwards.

## Helpers

- `scripts/hexv`: the only route to the instance; usage is at the top of the
  file. It takes the target repo and run ID as arguments and reads nothing
  from its own folder except `ax.swift`.
- `scripts/ax.swift`: compiled on first use into `<run>/bin/ax`. It is scoped
  to one pid. It reads windows, plus the app's own menu for `appmenu`, never
  the Apple menu (that holds the person's recent files). It also has `keys`,
  which posts key events to our pid only. They do not reach a native open
  panel, so that path is not driven.

Keep the map honest as the app changes with `/maintain-verification-skill`.
