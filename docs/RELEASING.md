# Releasing

Releases go to CurseForge (and a GitHub release) by themselves.

## One-time setup

1. Copy `ci/release.yml` to `.github/workflows/release.yml` on GitHub
   (Add file > Create new file, paste, commit to main).
2. CurseForge API token: CurseForge > account > API tokens > generate.
   On GitHub: Settings > Secrets and variables > Actions > New repository secret,
   name `CF_API_KEY`, value the token.
3. `## X-Curse-Project-ID: <id>` in `BagNotebook.toc` (the number on the
   project's CurseForge page).
4. GitHub Actions must be able to run on this repo (free minutes for private
   repos, or make the repo public).

## Each release

1. Change the code, add a section to `CHANGELOG.md`.
2. Raise `## Version:` in `BagNotebook.toc`: `1.3.2` = Release,
   `1.3.2-beta` = Beta, `1.3.2-alpha` = Alpha.
3. Push to main. The workflow runs the tests; if they pass it tags the version,
   builds the zip without `tests/`, `docs/` and `ci/`, and uploads it for every
   game version listed in `## Interface:`.

A version that already has a tag is never uploaded twice. To retry a failed
upload, delete the tag and run the workflow again (Actions > release > Run workflow).
