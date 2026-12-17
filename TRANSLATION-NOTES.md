# Translation automation notes

Goal: automate all of the translation work, except the translators.
Resolve or delete this file before the branch goes upstream.

## How it works today
1. `bin/create_pot.sh` reads the ClassicPress code and writes the English
   lists (`.pot` files).
2. A person commits the `.pot` files. Crowdin gets them.
3. Volunteers translate on Crowdin. Crowdin pushes `.po` files to the
   `l10n_vX.Y` branch.
4. A person runs `bin/build_zip.sh <locale>` one time for each language.
5. A person edits `translations-hr.json` and `translations.json` by hand.
6. A person uploads the zips and `translations.json` to
   `api-v1.classicpress.net`. We do not know how.
7. Core asks for `core/<major>.<minor>/translations.json`, for example
   `core/2.8/`. All 2.8.x sites use the same packs.

## Facts we checked
- Core removes the patch number before it calls the API
  (`src/wp-admin/includes/translation-install.php`). `core/2.8/` returns
  200. `core/2.8.0/` returns 404.
- `translations-hr.json` was empty on `v2.6`, `v2.7` and `v2.8`. The real
  data was only on the server. This branch copies the live 2.8 data in.
- The `.pot` files are made one time for each minor version, never for a
  patch.
- Patch releases sometimes add new text. Examples: 2.7.0 to 2.7.1 and
  2.7.3 to 2.7.4 added security notes and error messages. 2.3.1 and 2.4.1
  added no text. New text shows in English until the packs are rebuilt.

## Target flow
For every release (patch, minor or major), with the release version as
the only input, for example `2.8.2`:
1. release-builder runs `create_pot.sh 2.8.2` and opens a PR with the new
   `.pot` files on this repo.
2. Volunteers translate (human, days).
3. `bin/build_all.sh 2.8.2` builds all zips and the menu. It checks that
   the `2.8.2+dev` tag exists and that this branch has the 2.8 text. It
   uses `2.8` in the package URLs.
4. The same command publishes the zips and the menu.
5. Step 3 and step 4 run on every release and again later, for example on
   a schedule, to pick up the translations that come in after a release.

## Open questions
- **How do the zips get to the server today?** Ask mattyrob. This blocks
  step 4.
- Can the zips and the menu live in `ClassicPress-APIs`, next to the other
  API files? Then a publish is a git push or a PR, and the repo and the
  server cannot drift again. release-builder already updates that repo.
- Who must agree to change this repo's process? Probably mattyrob.
- Does core read the `version` field (`1.0.0`)? Not checked.
- Where does step 5 run on a schedule? The release process is local only,
  with no GitHub Actions.

## Known limits
- A new minor or major version (for example 2.9) needs a new `v2.9`
  branch and a Crowdin setup for it. A person does this one time.
- A new language needs a manual entry in `translations-hr.json` (names,
  ISO codes, `strings`). The script skips it and prints a warning.
- `build_zip.sh` leaves a working folder if it fails. A second run then
  fails on `mkdir`.
- `build_all.sh` needs `jq` and WP-CLI.

## Draft message to mattyrob
> Hi Matt. I want to automate the translation packs, so they rebuild on
> every release. How do the zips and `translations.json` get to
> `api-v1.classicpress.net` today? Could they live in `ClassicPress-APIs`,
> so a publish is a PR?
