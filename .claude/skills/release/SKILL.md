---
name: release
description: Version, review and publish the rivership packages to pub.dev. Use when asked to cut, prepare or publish a release.
---

# Release

Melos writes the versions and changelogs from conventional commits. Run melos through the Flutter version pinned in `.fvmrc`: `fvm exec dart run melos …`.

## 1. Prepare

```sh
git fetch origin
git checkout -B chore/release origin/main
git branch --set-upstream-to=origin/main   # melos version runs `git pull --tags`
fvm exec dart run melos version --yes --no-git-tag-version
```

This makes one `chore(release): publish packages` commit and no tags. The preCommit hook fails if `melos` isn't on PATH. That's harmless, because `generate` is a no-op.

## 2. Check the commit

`git show --stat HEAD`, then `git show HEAD`:

- **Files.** Only `pubspec.yaml` and `CHANGELOG.md` files belong in the commit. The hook runs `git add .`, so untracked files, such as stale goldens, end up in the commit. Remove them with `git rm --cached <file>` and `git commit --amend --no-edit --no-verify`.
- **Versions.** Each bump fits the commits since the last release: prereleases stay on `-dev.N`, and a breaking change bumps accordingly. Dependents' constraints point at the new versions.
- **Changelogs.** Valid Markdown: one `## <version>` heading per release, followed by terse bullets. Never rewrite an entry by hand. If one reads badly, the commit message was wrong.

## 3. Open the PR

```sh
git push -u origin chore/release --force-with-lease
gh pr create --base main --head chore/release --title "chore(release): Publish packages"
```

List the bumped packages in the body.

## 4. Sign-off

Stop. Show the user the versions and changelog entries, and wait for their explicit sign-off before going further.

## 5. Publish

1. Check pub auth with `dart pub token list` and by looking for `~/Library/Application Support/dart/pub-credentials.json` (on Linux: `~/.config/dart/pub-credentials.json`). If you're not logged in, stop and ask the user to run `dart pub login`.
2. Merge the PR: `gh pr merge <n> --squash`. Keep `chore(release)` in the squash title. The **Tag release** workflow (`tag-release.yaml`) creates the git tags from it.
3. Check out the updated main, then run `fvm exec dart run melos publish --no-dry-run --yes`.
4. Confirm the new versions on pub.dev.
