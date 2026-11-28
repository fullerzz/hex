# Onboarding model step

On first run Hex scans for models and starts nothing by itself. With nothing
compatible found, it shows "Choose your model file" and says Hex doesn't
download speech models. With files found, it lists them as radio rows, and
Continue starts the selected one where it is. It never offers a download.

## Sub-features

- `onboarding-no-model`: an empty hub shows "Choose your model file" with
  only a file button. Nothing downloads.
- `onboarding-found-list`: a hub with files shows "Choose a speech model",
  one radio row per found file, the recommended model marked, and no
  download.
- `onboarding-nothing-starts`: nothing is preparing until the person picks
  or presses Continue.
- `onboarding-continue`: Continue checks the selected row in place
  (`models/found/<id>.json`) and moves the tour on.
- `onboarding-file-dialog`: "Choose your model file…" opens the native
  panel. Not driven (see import-model-file.md).

## How to get to it (user POV)

- Hex's first launch shows the tour in its window.
- `hex onboarding reset` replays it. `hexv` refuses that command, because it
  relaunches through the installed app.

## Driving it with hexv

Preconditions:

- `hexv launch --first-run --hub empty` for the no-model case.
  `hexv launch --first-run --hub real` for the found list; that one needs a
  GGUF in the person's HF cache.
- `hexv doctor` passes.

- **Open the tour.** Run `hexv cli window show`, then `hexv ax find
  key=first-run 15`. The overlay "Setting up Hex" is present.
- **No model (empty hub).** Run `hexv ax find "key=choose-file-head >>
  text=Choose your model file"` and `hexv ax find "key=choose-file-head >>
  text=Hex doesn't download speech models."`. Then `hexv ax find
  "key=first-run >> key=use-file"`. All exit 0, and `hexv ax find
  "key=first-run >> text=Download" 1` exits 1. `<run>/data/models` does not
  exist.
- **Found list (real hub).** Run `hexv hub-snapshot before`. Then `hexv ax
  find "key=models-head >> text=Choose a speech model"`, and `hexv ax tree`
  piped through `sed -n '/key=model-list/,/key=action/p'`. That shows one
  `AXRadioButton key=radio` per found file, titled by model name, and the
  `recommended` group after the recommended row.
- **Nothing starts.** Run `hexv cli status --json | jq .model.preparing`. It
  is `null`, and `ls <run>/data/models` shows no `found/`.
- **Continue.** Run `hexv ax press "key=first-run >> key=continue"`. Then
  poll `hexv cli status --json | jq -c '.model|{id,preparing,error}'` until
  `preparing` is `null`: within a few seconds for 731 MB, with `error:
  null`. `ls <run>/data/models/found` lists `<id>.json`, and `hexv ax gone
  key=model-list 10` exits 0 as the tour moves on.
- **Cache untouched.** Run `hexv hub-snapshot after` and diff it with
  `hub-before.txt`. Expect no output.

## Gotchas

- The tour is an overlay inside the Settings window's tree, listed after the
  sidebar and pane. Reading only the top of `ax tree` shows Settings and
  misses it.
- The selected radio row has `value="1"`. Press another row's radio (`ax
  press "title=<model name>"`) to switch the pick before Continue.
- After Continue the tour reaches the practice and permission pages. Never
  press `permission-microphone-allow`. Stop the journey once the model step
  has passed.
- A 2 GB found file takes several seconds to check. Poll; don't sleep.
- `--snap` scenes (`onboarding-no-model`, `onboarding-model-found*`) are
  fixtures for copy review, not proof of this run.
