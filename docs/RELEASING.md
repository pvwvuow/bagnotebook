# Releasing

Releases go to CurseForge (and a GitHub release) by themselves.

## One-time setup

1. Copy `ci/release.yml` to `.github/workflows/release.yml` on GitHub
   (edit the file there, paste, commit to main).
2. CurseForge API token: CurseForge > account > API tokens > generate.
   On GitHub: Settings > Secrets and variables > Actions > New repository secret,
   name `CF_API_KEY`, value the token.
3. `## X-Curse-Project-ID:` in `BagNotebook.toc` (already set: 1841884).

## Each release

1. Change the code, add a `## <version>` section to `CHANGELOG.md` (that section
   becomes the CurseForge changelog).
2. Raise `## Version:` in `BagNotebook.toc`: `1.3.2` = Release,
   `1.3.2-beta` = Beta, `1.3.2-alpha` = Alpha.
3. Push to main. The workflow runs the tests (`ci/test.sh`); if they pass,
   `ci/release.py` builds the zip (TOC files + README, CHANGELOG, LICENSE),
   uploads it to CurseForge for every game in `## Interface:` (WoW Forever
   included), then tags the version and makes the GitHub release.

A version that already has a GitHub release is never uploaded twice. The tag is
made only after CurseForge took the file, so a failed run can just be run again:
Actions > release > Run workflow. The run's log lists which game version each
interface number was matched to.
