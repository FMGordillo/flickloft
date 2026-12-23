# Changelog Fragments

Each pull request adds a single fragment file in this directory instead of editing `CHANGELOG.md` directly, avoiding merge conflicts between parallel PRs.

## Convention

Add one file named `<PR-number>.<type>.md`, where `<type>` is one of:

- `added` — new features
- `changed` — changes in existing functionality
- `fixed` — bug fixes
- `removed` — removed features

The file content should be a single Markdown bullet line describing the change, for example:

```markdown
- Add support for chapter thumbnails in the video player.
```

CI checks that every pull request adds a fragment file in `changelog.d/`. Add the `no-changelog` label to a pull request to opt out for changes that do not belong in the changelog (such as CI or documentation tweaks).

## Releases

On `v*` tag pushes, `.github/workflows/release-apk.yml` automatically runs `scripts/build-changelog.sh <version> <date>` to fold all fragments into `CHANGELOG.md`, commits the updated `CHANGELOG.md` back to `main`, and uses the generated section as the GitHub release notes.

You can also run it manually:

```sh
scripts/build-changelog.sh <version> [YYYY-MM-DD]
```
