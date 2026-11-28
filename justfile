# Personal recipes for this fork (fullerzz/hex, macOS only).
#
# This fork never downloads speech models: every model file, the Silero
# speech detector included, is one you supply (docs/features/own-models.md).
# The model recipes below are for those files. Nothing here touches OpenCode.
#
# Builds are "Hex Local" (/Applications/Hex-Local.app, bundle ID
# anomaly.hex.local, data in ~/Library/Application Support/hex-local), so they
# run beside the official Hex without sharing its permissions, settings,
# models, or instance lock. `just install` copies the official Hex's
# settings.json, models, and ~/.config/hex into Hex Local's own folders once
# (see migrate-data), with listening off, and never writes to the official
# folders.
#
# Builds are signed with a self-signed identity in the login keychain
# (`just signing-identity`, made on first build), because there is no
# Developer ID here, and marked local (HEX_LOCAL_BUILD=1), so the app never
# updates itself back to upstream's release. macOS ties permission grants to
# that certificate, so they survive rebuilds. The first install after
# switching signers, or after the identity is deleted or remade, needs them
# granted once more: run `just reset-permissions`, then grant each again.

set positional-arguments
set shell := ["bash", "-euo", "pipefail", "-c"]

# The installed app's CLI. `models`, `use`, `k-quant`, and `status` talk to the
# running Hex; `import`, `import-detector`, and `remove` run on their own.
# Point HEX_BIN at target/app/Hex-Local.app/Contents/MacOS/hex to use a fresh build.
hex := env("HEX_BIN", "/Applications/Hex-Local.app/Contents/MacOS/hex")
upstream_url := "https://github.com/anomalyco/hex.git"
signing_name := "Hex Local Signing"
bundle_id := "anomaly.hex.local"
official_data := env("HOME") + "/Library/Application Support/hex"
local_data := env("HOME") + "/Library/Application Support/hex-local"
official_config := env("HOME") + "/.config/hex"
local_config := env("HOME") + "/.config/hex-local"
build_env := "HEX_LOCAL_SIGNING_IDENTITY='" + signing_name + "' HEX_LOCAL_BUILD=1"

# List recipes.
default:
    @just --list --unsorted

# --- Build and install -------------------------------------------------------

# Build target/app/Hex-Local.app from this checkout.
build: signing-identity
    {{ build_env }} scripts/build-app.sh

# Build, stop the running Hex Local, replace /Applications/Hex-Local.app, and open it.
install: signing-identity build migrate-data
    HEX_PREBUILT_BUNDLE="{{ justfile_directory() }}/target/app/Hex-Local.app" scripts/install-app.sh

# Stages into a sibling folder and renames it into place only when every step
# succeeds, so a failed or interrupted copy leaves nothing that looks done.
# Models are APFS clones (no extra space until either copy changes); a cloned
# import is a new file, so `hex model repair` rehashes it and writes its own
# receipt. Settings drop the official app's chosen output folders (captures,
# meetings, screenshots), so Hex Local uses its own defaults, and start with
# listening off (honored on macOS by this fork): set Hex Local's own
# shortcuts, then `hex settings set enable_on_launch true`. ~/.config/hex is
# copied to ~/.config/hex-local the same way. The official folders are only
# read, never written.

# Once: copy the official Hex's settings, models, and transforms into Hex Local's own folders.
migrate-data:
    #!/usr/bin/env bash
    set -euo pipefail
    src="{{ official_data }}"
    dst="{{ local_data }}"
    hex_local="{{ justfile_directory() }}/target/app/Hex-Local.app/Contents/MacOS/hex"
    publish() {  # publish <staged dir> <final dir>
      chmod 700 "$1"
      mv "$1" "$2"
    }
    if [ ! -e "$dst" ]; then
      stage=$(mktemp -d "$dst.partial.XXXXXX")
      trap 'rm -rf "$stage"' EXIT
      if [ -f "$src/settings.json" ]; then
        jq '.enable_on_launch = false
          | del(.capture.folder, .meetings.output_folder, .screenshots.folder, .screenshots.export_folder)' \
          "$src/settings.json" > "$stage/settings.json"
        chmod 600 "$stage/settings.json"
      fi
      if [ -d "$src/models" ]; then
        cp -pRc "$src/models" "$stage/models"
        find "$stage/models" -name '*.lock' -delete
        shopt -s nullglob
        for manifest in "$stage"/models/custom/*.json; do
          case "$manifest" in *.verified.json) continue ;; esac
          id="custom-$(basename "$manifest" .json)"
          [ -x "$hex_local" ] || { echo "Build Hex Local first (just build): $id needs a fresh receipt." >&2; exit 1; }
          HEX_APPLICATION_SUPPORT_DIR="$stage" HEX_DISABLE_UPDATES=1 "$hex_local" model repair "$id" >/dev/null \
            || echo "warning: $id didn't verify; use Check again in Hex Local's picker." >&2
        done
      fi
      publish "$stage" "$dst"
      trap - EXIT
      echo "Copied settings.json and models from the official Hex into $dst (listening off)."
    fi
    cfg_src="{{ official_config }}"
    cfg_dst="{{ local_config }}"
    if [ ! -e "$cfg_dst" ] && [ -d "$cfg_src" ]; then
      cstage=$(mktemp -d "$cfg_dst.partial.XXXXXX")
      trap 'rm -rf "$cstage"' EXIT
      cp -pRc "$cfg_src/." "$cstage/"
      publish "$cstage" "$cfg_dst"
      trap - EXIT
      echo "Copied $cfg_src into $cfg_dst."
    fi

# Make the self-signed code-signing identity in the login keychain, once.
signing-identity:
    #!/usr/bin/env bash
    set -euo pipefail
    name="{{ signing_name }}"
    identities=$(security find-identity -p codesigning)
    if grep -qF "\"$name\"" <<<"$identities"; then
      exit 0
    fi
    dir=$(mktemp -d)
    trap 'rm -rf "$dir"' EXIT
    pass=$(/usr/bin/openssl rand -hex 16)
    # LibreSSL's PKCS#12 defaults are ones `security import` reads.
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
      -keyout "$dir/key.pem" -out "$dir/cert.pem" -subj "/CN=$name" \
      -addext "basicConstraints=critical,CA:false" \
      -addext "keyUsage=critical,digitalSignature" \
      -addext "extendedKeyUsage=critical,codeSigning" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -name "$name" -passout "pass:$pass" \
      -inkey "$dir/key.pem" -in "$dir/cert.pem" -out "$dir/identity.p12"
    security import "$dir/identity.p12" -k "$HOME/Library/Keychains/login.keychain-db" \
      -P "$pass" -T /usr/bin/codesign
    echo "Created \"$name\" in the login keychain."

# fmt, clippy, and tests (optionally only those matching a filter).
check filter="":
    scripts/check {{ filter }}

# Clear every permission grant Hex Local holds (never the official Hex's).
reset-permissions:
    tccutil reset All {{ bundle_id }}

# Ask the running Hex for its state.
status:
    "{{ hex }}" status

# --- Your model files --------------------------------------------------------

# Every model, where it comes from, and whether it is on this computer.
models:
    "{{ hex }}" model list

# Check and copy in a GGUF speech model; prints its custom-… id.
import path name="":
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "${2:-}" ]; then
      "{{ hex }}" model import "$1" --name "$2"
    else
      "{{ hex }}" model import "$1"
    fi

# Install the Silero VAD v6.2 speech detector from a file you supply.
import-detector path:
    "{{ hex }}" model import --speech-detector "$1"

# Install Labs › Clean up what I say's model from its release archive you supply.
import-cleanup path:
    "{{ hex }}" model import --cleanup "$1"

# Switch the running Hex to an installed model.
use id language="":
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "${2:-}" ]; then
      "{{ hex }}" model use "$1" --language "$2"
    else
      "{{ hex }}" model use "$1"
    fi

# Remove Hex's copy of an import (never the selected model).
remove id:
    "{{ hex }}" model remove "$1"

# Allow Q6_K, Q5_K, and Q4_K model files (Labs › Smaller model files).
k-quant on="on":
    "{{ hex }}" labs "$1" k-quant-models

# Open Hex Local's models folder in Finder.
models-dir:
    open "{{ local_data }}/models"

# --- Upstream ----------------------------------------------------------------

# Fast-forward dev to upstream's dev, then rebase the current branch onto it.
sync:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
      echo "Working tree has changes; commit or stash them first." >&2
      exit 1
    fi
    git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "{{ upstream_url }}"
    git fetch upstream dev
    branch=$(git branch --show-current)
    if [ "$branch" = dev ]; then
      git merge --ff-only upstream/dev
      exit 0
    fi
    git fetch . upstream/dev:dev
    git rebase dev
    echo "Rebased $branch onto dev ($(git rev-parse --short dev)). Run 'just push' to publish."

# Push dev and the current branch to origin (the branch with --force-with-lease).
push:
    #!/usr/bin/env bash
    set -euo pipefail
    branch=$(git branch --show-current)
    git push origin dev
    if [ "$branch" != dev ]; then
      git push --force-with-lease origin "$branch"
    fi
