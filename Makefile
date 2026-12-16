.PHONY: help kit image backup recover logs config import pull install validate size export test check clean docs gamedata consumable-lines uids release lint wago
.DEFAULT_GOAL := help
IMAGE ?= localhost/aurasync:dev
PODMAN ?= podman
BACKUP_DIR ?= backups
export AURA SELECT PICK STDOUT DRY_RUN DEBUG BACKUP LINES WOW_SAVEDVARIABLES WOW_ADDONS GAMEDATA Q VERSION TRAPKIT

# The rule for every target: anything that is not completely trivial runs in the tools container
# (Lua, $(run)), with no network and only the mounts it needs (read-only where it only reads). The
# host does only what the container cannot: plain file copies, and git where your identity,
# credentials or the network are needed (make release).

# With an init process in the container Ctrl+C can stop a run: the tool would otherwise be process 1,
# which the kernel does not let a signal kill. Used only where this podman has one (catatonit).
# Asked once per make run, the first time a recipe needs it.
init = $(eval init := $(shell $(PODMAN) run --rm --init --pull=never --network=none $(IMAGE) -e '' >/dev/null 2>&1 && echo --init))$(init)
# VERSION=v1.2.3 (given by the release workflow from the git tag) makes a release build; without it
# the build says "develop".
run = $(PODMAN) run --rm $(init) --pull=never --network=none --userns=keep-id --security-opt label=disable --env VERSION
ro = --mount "type=bind,source=$$(pwd),target=/work,ro"
rw = --mount "type=bind,source=$$(pwd),target=/work,rw"
saved = --mount "type=bind,source=$$WOW_SAVEDVARIABLES,target=/game-saved,ro"
fa = --mount "type=bind,source=$$WOW_ADDONS/ForeverAuras,target=/game-fa,ro"
dest = --mount "type=bind,source=$$WOW_ADDONS/AuraSync,target=/game-aurasync,rw"
selectors = --env AURA --env SELECT
# COMMIT: the git commit being installed (set by install, on the host), shown in the game by AuraSync.
debugenv = --env DEBUG --env RESET_CONFIG --env RELOAD --env COMMIT
check_saved = case "$$WOW_SAVEDVARIABLES" in /*) test -d "$$WOW_SAVEDVARIABLES" || { echo 'WOW_SAVEDVARIABLES is not a directory' >&2; exit 2; };; *) echo 'Set WOW_SAVEDVARIABLES to an absolute directory' >&2; exit 2;; esac
check_fa = case "$$WOW_ADDONS" in /*) test -d "$$WOW_ADDONS/ForeverAuras" || { echo 'ForeverAuras not found under WOW_ADDONS' >&2; exit 2; };; *) echo 'Set WOW_ADDONS to an absolute directory' >&2; exit 2;; esac
pick_tty = tty=; if [ -z "$$AURA$$SELECT" ]; then [ -t 0 ] || { echo 'Interactive selection requires a terminal; use AURA or SELECT' >&2; exit 2; }; tty='--interactive --tty'; fi

help:
	@printf '%s\n' \
	  'make image                      Build the rootless Podman tools image (once)' \
	  'make kit [KIT_REV=commit]       Copy TrapKit in from $$TRAPKIT (rebase-target unless given) into vendor/trapkit' \
	  'make backup                     Copy game SavedVariables to backups/<timestamp>/ (install does this first)' \
	  'make recover [BACKUP=<name>]    Print commands to point make pull at a backup (newest by default)' \
	  'make logs [LINES=100]           Show AuraSync status and the debug log saved by the game' \
	  'make config                     Write the settings the game saved to build/config.lua (to diff with config.local.lua)' \
	  'make import [AURA=UID]          Discover and enroll persisted game auras' \
	  'make pull                       Update enrolled source from persisted game auras' \
	  'make install [DRY_RUN=1] [DEBUG=0] [RESET_CONFIG=1] [RELOAD=1]  Stage complete source (debug on unless DEBUG=0; RELOAD=1: AuraSync asks to do the second /reload)' \
	  'make uninstall [DRY_RUN=1] [RESET_CONFIG=0]  Stage an empty set: AuraSync deletes every aura it manages (and resets settings)' \
	  'make export [AURA=path] [PICK=1] [STDOUT=1]  Export everything (or AURA, or pick from a list) to build/exports' \
	  'make validate                   Validate source definitions and dependencies' \
	  'make size                       Show how much code each built aura carries, and the export size' \
	  'make uids                       Give new auras their UID (do this before committing one)' \
	  'make docs                       Reformat the Markdown files (80 columns, links at the bottom)' \
	  'make gamedata GAMEDATA=dir Q=ids  Look items up in game data tables (CSV exports)' \
	  'make consumable-lines GAMEDATA=dir  Regenerate the elixir, scroll and flask table' \
	  'make test                       Run Lua host and mocked game tests' \
	  'make lint                       Run luacheck over the built code, as wago.io reviews it' \
	  'make check                      Run test, validate and lint at once; fails if any does' \
	  'make wago [TAG=v1.2.3] [WAGO_DESCRIPTION_ONLY=1]  Upload a GitHub release to the wago.io import (or only its description)' \
	  'make clean                      Remove generated build/ only' \
	  'make release [SHA=commit] [VERSION=v1.2.3] [REMOTE=origin]  Tag a commit and push the tag (GitHub builds the release)' \
	  'AURA selects one UID, display name or path; SELECT is newline-separated.' \
	  'Set WOW_SAVEDVARIABLES and WOW_ADDONS externally; see docs/developing.md.'

image:
	$(PODMAN) build -t $(IMAGE) .

# TrapKit, the code TrapAuras shares with the other Trap projects, copied from its repository
# (TRAPKIT: a clone or the bare one) at KIT_REV into vendor/trapkit, with the commit in VERSION. A
# plain file copy and git on the host, as git needs no container. Commit the result on its own.
KIT_REV ?= rebase-target
kit:
	@[ -n "$$TRAPKIT" ] || { echo 'Set TRAPKIT to a TrapKit repository (a clone or the bare one)' >&2; exit 2; }
	@git -C "$$TRAPKIT" rev-parse --verify --quiet "$(KIT_REV)^{commit}" >/dev/null || { echo "No $(KIT_REV) in $$TRAPKIT" >&2; exit 2; }
	@rm -rf vendor/trapkit && mkdir -p vendor/trapkit
	@git -C "$$TRAPKIT" archive "$(KIT_REV)" lib addon/shim.lua tests/mock.lua README.md docs/settings.md | tar -x -C vendor/trapkit
	@git -C "$$TRAPKIT" rev-parse "$(KIT_REV)^{commit}" > vendor/trapkit/VERSION
	@echo "TrapKit $$(cat vendor/trapkit/VERSION) in vendor/trapkit"

# Plain host copy of the game-owned files; log out first so they are current.
backup:
	@$(check_saved); \
	  test -f "$$WOW_SAVEDVARIABLES/ForeverAuras.lua" || { echo 'ForeverAuras.lua not found in WOW_SAVEDVARIABLES' >&2; exit 2; }; \
	  dir="$(BACKUP_DIR)/$$(date +%Y%m%d-%H%M%S)"; mkdir -p -- "$$dir" || exit $$?; \
	  for f in ForeverAuras.lua ForeverAuras.lua.bak AuraSync.lua AuraSync.lua.bak; do \
	    if [ -f "$$WOW_SAVEDVARIABLES/$$f" ]; then cp -p -- "$$WOW_SAVEDVARIABLES/$$f" "$$dir/" || exit $$?; fi; \
	  done; \
	  echo "Backed up to $$dir (the game's last saved state; /reload or log out first for newer):"; ls -l -- "$$dir"

# Print two commands for a backup: an export for this shell, and a one-off
# make pull with the variable inline. Nothing is run or written.
recover:
	@b="$$BACKUP"; \
	  if [ -z "$$b" ]; then b=$$(ls -1d -- "$(BACKUP_DIR)"/*/ 2>/dev/null | sort | tail -n 1); fi; \
	  b=$${b%/}; \
	  case "$$b" in /*|"$(BACKUP_DIR)"/*) ;; *) b="$(BACKUP_DIR)/$$b";; esac; \
	  test -n "$$b" && test -f "$$b/ForeverAuras.lua" || { echo 'No such backup; run make backup first' >&2; exit 2; }; \
	  p=$$(cd "$$b" && pwd); \
	  case "$$p" in *\'*) echo 'backup path contains a quote' >&2; exit 2;; esac; \
	  { echo 'Backups:'; ls -1 -- "$(BACKUP_DIR)"; echo "Using $$b. Run ONE of these (do not eval both):"; } >&2; \
	  printf "export WOW_SAVEDVARIABLES='%s'\n" "$$p"; \
	  printf "WOW_SAVEDVARIABLES='%s' make pull\n" "$$p"

# Read-only: what the game last saved for AuraSync (after /reload or logout).
logs:
	@$(check_saved); $(run) --env LINES $(ro) $(saved) $(IMAGE) tools/main.lua log

# The settings the game saved, in config.local.lua's shape, to build/config.lua.
config:
	@$(check_saved); $(run) $(rw) $(saved) $(IMAGE) tools/main.lua config

import:
	@$(check_saved); $(pick_tty); \
	  $(run) $$tty $(selectors) $(rw) $(saved) $(IMAGE) tools/main.lua import

pull:
	@$(check_saved); $(run) $(rw) $(saved) $(IMAGE) tools/main.lua pull

install:
	@$(check_saved); $(check_fa); \
	  COMMIT=$$(git rev-parse --short HEAD 2>/dev/null)$$(git diff --quiet HEAD 2>/dev/null || echo -dirty); export COMMIT; \
	  if [ "$$DRY_RUN" = 1 ]; then \
	    $(run) $(debugenv) $(ro) $(saved) $(fa) $(IMAGE) tools/main.lua install dry; \
	  else \
	    $(MAKE) --no-print-directory backup || { echo 'Backup failed; nothing was installed' >&2; exit 2; }; \
	    test ! -L "$$WOW_ADDONS/AuraSync" || { echo 'AuraSync destination is a symlink' >&2; exit 2; }; \
	    if [ ! -d "$$WOW_ADDONS/AuraSync" ]; then \
	      $(run) $(debugenv) $(ro) $(saved) $(fa) $(IMAGE) tools/main.lua install check && \
	      mkdir -p -- "$$WOW_ADDONS/AuraSync" || exit $$?; \
	    fi; \
	    $(run) $(debugenv) $(rw) $(saved) $(fa) $(dest) $(IMAGE) tools/main.lua install; \
	  fi

# The same, with nothing in the set: the game deletes every aura AuraSync manages, and leaves the
# rest. Only where AuraSync is installed (it is the one that applies it).
uninstall:
	@$(check_saved); $(check_fa); \
	  test -d "$$WOW_ADDONS/AuraSync" -a ! -L "$$WOW_ADDONS/AuraSync" || { echo 'AuraSync is not installed: nothing manages auras there' >&2; exit 2; }; \
	  if [ "$$DRY_RUN" = 1 ]; then \
	    $(run) $(debugenv) $(ro) $(saved) $(fa) $(IMAGE) tools/main.lua uninstall dry; \
	  else \
	    $(MAKE) --no-print-directory backup || { echo 'Backup failed; nothing was staged' >&2; exit 2; }; \
	    $(run) $(debugenv) $(rw) $(saved) $(fa) $(dest) $(IMAGE) tools/main.lua uninstall; \
	  fi

validate:
	@$(run) $(ro) $(IMAGE) tools/validate.lua

size:
	@$(run) $(ro) $(IMAGE) tools/main.lua size

# Give new auras their UID in the source, so they can be committed complete.
uids:
	@$(run) $(rw) $(IMAGE) tools/main.lua uids

# Reformat the Markdown (README, AGENTS and docs/) (80 columns, links at the bottom; tools/mdfmt.lua).
docs:
	@$(run) $(rw) $(IMAGE) tools/mdfmt.lua $(wildcard *.md docs/*.md)

# Developer aids over the game data tables (CSV exports in the directory GAMEDATA; see tools/gamedata).
gamedata_mount = --mount "type=bind,source=$$GAMEDATA,target=/gamedata,ro" --env GAMEDATA=/gamedata
check_gamedata = test -d "$$GAMEDATA" || { echo 'Set GAMEDATA to the directory of the CSV tables' >&2; exit 2; }
gamedata:
	@$(check_gamedata); $(run) $(ro) $(gamedata_mount) --env Q $(IMAGE) tools/gamedata/q.lua

consumable-lines:
	@$(check_gamedata); $(run) $(ro) $(gamedata_mount) $(IMAGE) tools/gamedata/consumable-lines.lua

export:
	@if [ "$$STDOUT" = 1 ]; then \
	    test -n "$$AURA$$SELECT" || { echo 'STDOUT=1 requires an explicit selection' >&2; exit 2; }; \
	    $(run) $(selectors) --env STDOUT $(ro) $(IMAGE) tools/main.lua export; \
	  elif [ "$$PICK" = 1 ]; then \
	    $(pick_tty); $(run) $$tty $(selectors) --env PICK --env STDOUT $(rw) $(IMAGE) tools/main.lua export; \
	  else \
	    $(run) $(selectors) --env STDOUT $(rw) $(IMAGE) tools/main.lua export; \
	  fi

# Quiet on success: output appears only when something fails.
# luacheck over every code field of a release build (tools/lint.lua); needs `make image` once since
# luacheck joined the image.
lint:
	@$(run) --env JOBS $(ro) $(IMAGE) tools/lint.lua

test:
	@out=$$($(run) --env TEST_TIMING --env JOBS $(ro) $(IMAGE) tests/test.lua 2>&1) || { printf '%s\n' "$$out" >&2; exit 1; }; \
	  if [ -n "$$TEST_TIMING" ]; then printf '%s\n' "$$out" | grep '^timing:'; fi

# test, validate and lint at once, each in its own container, with each one's output kept together.
# -k lets all three finish when one fails; make exits non-zero if any did.
check:
	@$(MAKE) --no-print-directory -k -j3 -O test validate lint

# Tag a commit (SHA, default HEAD) and push the tag; .github/workflows/release.yml then builds and
# publishes the release. The version is chosen in the container (tools/release.lua: it suggests the
# next patch release, takes VERSION=v1.2.3 or a pre-release like v1.2.3-rc1, and asks before going
# ahead), which sees only the tools, read-only, and build/ for its answer. git runs here on the
# host, before and after: tagging needs your git identity, and pushing your credentials and the
# network, none of which the container has.
SHA ?= HEAD
REMOTE ?= origin
release:
	@set -e; \
	commit=$$(git rev-parse --verify --quiet "$(SHA)^{commit}") || { echo "No such commit: $(SHA)" >&2; exit 2; }; \
	url=$$(git remote get-url "$(REMOTE)" 2>/dev/null) || { echo "No remote '$(REMOTE)' (set REMOTE=name; see git remote -v)" >&2; exit 2; }; \
	RELEASE_TAGS=$$(git tag -l 'v*'); RELEASE_COMMIT=$$(git log -1 --format='%h %s' "$$commit"); \
	RELEASE_REMOTE="$(REMOTE) ($$url)"; RELEASE_PUSHED=$$(git branch -r --contains "$$commit" | grep -q . && echo 1 || echo 0); \
	export RELEASE_TAGS RELEASE_COMMIT RELEASE_REMOTE RELEASE_PUSHED; \
	tty=--interactive; [ -t 0 ] && tty='--interactive --tty'; \
	mkdir -p build; rm -f build/release-tag; \
	$(run) $$tty --env RELEASE_TAGS --env RELEASE_COMMIT --env RELEASE_REMOTE --env RELEASE_PUSHED \
	  --mount "type=bind,source=$$(pwd)/tools,target=/work/tools,ro" \
	  --mount "type=bind,source=$$(pwd)/build,target=/work/build,rw" $(IMAGE) tools/release.lua; \
	version=$$(cat build/release-tag); rm -f build/release-tag; \
	if git ls-remote --exit-code --tags "$(REMOTE)" "refs/tags/$$version" >/dev/null 2>&1; then \
	    echo "The tag $$version already exists on $(REMOTE)" >&2; exit 2; fi; \
	git tag -a "$$version" -m "TrapAuras $$version" "$$commit"; \
	git push "$(REMOTE)" "refs/tags/$$version" || { echo "The push failed; the tag is still local. Remove it with: git tag -d $$version" >&2; exit 1; }; \
	echo "Pushed $$version. GitHub Actions now builds the release."

# Put a GitHub release's import string up on wago.io as a new version of the import WAGO_ID. Wago
# has no upload API, so this sends the two requests its website sends, with your session token: the
# first time (or when it has expired) it opens wago.io in your browser and asks you to paste the
# token from there, and keeps it in WAGO_TOKEN_FILE (yours only). The changelog is the link to the
# release's page on GitHub, and the page's description is set from .github/wago.md.
#
# Everything comes from GitHub, never from this checkout: the release (TAG, else GitHub's latest
# release), the exact commit GitHub has for its tag, and .github/wago.md and README.md as they are
# in that commit. Anything missing stops it with a message; nothing falls back to something else.
# tools/wago.lua checks the string, chooses the version and asks before anything is sent; curl does
# the network part here.
TAG ?=
WAGO_REPO ?= trap0xcc/auras
WAGO_ID ?= qCBANI8ij
# WAGO_DESCRIPTION_ONLY=1: set only the page's description, from the release's .github/wago.md.
WAGO_DESCRIPTION_ONLY ?=
WAGO_TOKEN_FILE ?= $(or $(XDG_CONFIG_HOME),$(HOME)/.config)/trapauras/wago-token
wago:
	@set -e; \
	fail() { echo "wago: $$*" >&2; exit 2; }; \
	repo=$(WAGO_REPO); tag="$(TAG)"; \
	if [ -z "$$tag" ]; then \
	  tag=$$(curl -fsS "https://api.github.com/repos/$$repo/releases/latest" | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1) \
	    || fail "could not ask GitHub for the latest release"; \
	  test -n "$$tag" || fail "GitHub has no latest release (set TAG=v1.2.3)"; \
	fi; \
	sha=$$(curl -fsS -H 'Accept: application/vnd.github.sha' "https://api.github.com/repos/$$repo/commits/$$tag") \
	  || fail "GitHub has no tag $$tag"; \
	printf '%s' "$$sha" | grep -Eq '^[0-9a-f]{40}$$' || fail "GitHub did not give a commit for $$tag: $$sha"; \
	dir=build/wago; mkdir -p "$$dir"; rm -f "$$dir"/*.json; \
	only="$(WAGO_DESCRIPTION_ONLY)"; \
	if [ "$$only" != 1 ]; then \
	  curl -fsSL -o "$$dir/TrapAuras.txt" "https://github.com/$$repo/releases/download/$$tag/TrapAuras.txt" \
	    || fail "no TrapAuras.txt on the release $$tag (is it published?)"; \
	fi; \
	curl -fsSL -o "$$dir/description.md" "https://raw.githubusercontent.com/$$repo/$$sha/.github/wago.md" \
	  || fail "no .github/wago.md in $$tag ($$sha)"; \
	curl -fsSL -o "$$dir/readme.md" "https://raw.githubusercontent.com/$$repo/$$sha/README.md" \
	  || fail "no README.md in $$tag ($$sha)"; \
	echo "https://github.com/$$repo/releases/tag/$$tag" > "$$dir/changelog.txt"; \
	current=; \
	if [ "$$only" != 1 ]; then \
	  current=$$(curl -fsS "https://data.wago.io/lookup/wago?id=$(WAGO_ID)" | grep -o '"versionString":"[^"]*"' | head -n 1 | cut -d '"' -f 4) \
	    || fail "could not ask wago for the import $(WAGO_ID)"; \
	  test -n "$$current" || fail "wago did not say which version the import $(WAGO_ID) is at"; \
	fi; \
	token=; [ -f "$(WAGO_TOKEN_FILE)" ] && token=$$(cat "$(WAGO_TOKEN_FILE)"); \
	if [ -n "$$token" ] && ! curl -fsS -H "x-auth-token: $$token" https://data.wago.io/api/user/me 2>/dev/null | grep -q '"user_id"'; then token=; fi; \
	if [ -z "$$token" ]; then \
	  echo 'Log in to wago.io in the browser that opens. Then copy the value of the cookie "token" there'; \
	  echo '(developer tools: Storage or Application, Cookies, https://wago.io, token).'; \
	  echo "https://wago.io/$(WAGO_ID)"; xdg-open "https://wago.io/$(WAGO_ID)" >/dev/null 2>&1 || echo '(open that address yourself)'; \
	  printf 'Paste the token (it is not shown): '; stty -echo 2>/dev/null || true; read -r token; stty echo 2>/dev/null || true; echo; \
	  test -n "$$token" || { echo 'No token, nothing uploaded.' >&2; exit 1; }; \
	  mkdir -p "$$(dirname "$(WAGO_TOKEN_FILE)")"; (umask 077; printf '%s' "$$token" > "$(WAGO_TOKEN_FILE)"); \
	fi; \
	tty=--interactive; [ -t 0 ] && tty='--interactive --tty'; \
	$(run) $$tty --env WAGO_TAG="$$tag" --env WAGO_SHA="$$sha" --env WAGO_CURRENT="$$current" --env WAGO_ID="$(WAGO_ID)" --env WAGO_DESCRIPTION_ONLY="$$only" \
	  --mount "type=bind,source=$$(pwd)/tools,target=/work/tools,ro" \
	  --mount "type=bind,source=$$(pwd)/$$dir,target=/work/$$dir,rw" $(IMAGE) tools/wago.lua; \
	desc=$$(curl -sS -H "x-auth-token: $$token" -H 'content-type: application/json' --data @"$$dir/desc.json" https://data.wago.io/wago/update/desc); \
	case "$$desc" in *'"success":true'*) ;; *invalid_user*|*forbidden*) rm -f "$$dir"/*.json "$(WAGO_TOKEN_FILE)"; fail "wago did not accept the login; run make wago again to log in" ;; \
	  *) rm -f "$$dir"/*.json; fail "wago did not take the description: $$desc" ;; esac; \
	if [ "$$only" = 1 ]; then rm -f "$$dir"/*.json; echo "Description of https://wago.io/$(WAGO_ID) set from .github/wago.md ($$tag)"; exit 0; fi; \
	scan=$$(curl -fsS -H 'content-type: application/json' --data @"$$dir/scan.json" https://data.wago.io/import/scan); \
	id=$$(printf '%s' "$$scan" | sed -n 's/.*"scan":"\([^"]*\)".*/\1/p'); \
	test -n "$$id" || { echo "wago did not take the string: $$scan" >&2; exit 1; }; \
	answer=$$(sed "s/@SCANID@/$$id/" "$$dir/update.json" | curl -sS -H "x-auth-token: $$token" -H 'content-type: application/json' --data @- https://data.wago.io/import/update); \
	case "$$answer" in *'"success":true'*) \
	    echo "Uploaded $$tag to https://wago.io/$(WAGO_ID), with the description from .github/wago.md"; \
	    rm -f "$$dir"/*.json ;; \
	  *invalid_user*) rm -f "$$dir"/*.json "$(WAGO_TOKEN_FILE)"; echo 'wago did not accept the login; run make wago again to log in.' >&2; exit 1 ;; \
	  *) rm -f "$$dir"/*.json; echo "wago said: $$answer" >&2; exit 1 ;; esac

clean:
	@$(run) $(rw) --entrypoint /bin/sh $(IMAGE) -ec 'rm -rf -- build'
