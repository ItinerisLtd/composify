# Releasing

Releases are published to npm as [`@itinerisltd/composify`](https://www.npmjs.com/package/@itinerisltd/composify) and listed on [GitHub Releases](https://github.com/ItinerisLtd/composify/releases).

## Prerequisites

- An npm login with publish rights to `@itinerisltd/composify` (check with `npm whoami`).
  Have a one-time password ready if your npm account uses 2FA.
- The GitHub CLI (`gh`), authenticated.
- `jq`, which the release checks use.
- Git signing set up for commits and tags.
  `master` only accepts signed commits, and release tags are signed too.

## Choosing the version

Review the changes since the last release, where `vPREVIOUS` is the latest existing tag:

```sh
git log --oneline vPREVIOUS..master
```

While the project is below 1.0.0, bump the minor version for new features and breaking changes, and the patch version for fixes and dependency updates.

## 1. Bump the version on a branch

```sh
git checkout master && git pull --recurse-submodules
git checkout -b chore/release-X.Y.Z
npm ci
npm run build
npm run verify-release
npm version X.Y.Z -m 'chore(release): %s' --sign-git-commit --sign-git-tag
git push --no-follow-tags -u origin chore/release-X.Y.Z
```

`npm version` updates `package.json` and `package-lock.json`, runs the `version` script (`oclif readme`), then creates a signed commit and a signed `vX.Y.Z` tag.

`oclif readme` loads the compiled commands, so `dist/` must be built first.
`npm version` stops if the working tree has uncommitted changes.
Push only the branch for now, not the tag.

## 2. Open and merge a pull request

Open a pull request for the branch.
Once the `Node` check passes and the PR is approved, merge it with **Create a merge commit**.

Squash and rebase merges rewrite the release commit, which leaves the tag pointing at a commit that is not on `master`.
If GitHub asks you to update the branch, use the merge option rather than rebase.
Any push after approval needs a fresh approval.

## 3. Push the tag

```sh
git checkout master && git pull --recurse-submodules
npm ci
npm run build
npm run verify-release
git push origin vX.Y.Z
```

If the branch was updated or the release commit changed after `npm version` ran, re-create the tag on `master` before pushing it.
Do this before publishing, since the published package and the tag should match:

```sh
git tag -d vX.Y.Z
git tag -s vX.Y.Z -m 'chore(release): X.Y.Z' master
```

## 4. Publish to npm

From `master`:

```sh
npm ci
npm run build
npm publish
```

`prepack` generates `oclif.manifest.json` from `dist/`, and `postpack` removes it afterwards.

The package sets `bundleDependencies`, so the tarball ships the production `node_modules` tree exactly as installed.
Consumers running `npx` therefore get the versions in `package-lock.json`, not a fresh resolve.
Always publish after `npm ci`, so the bundled versions match the committed lockfile.
The tarball is about 1 MB because of the bundled tree.

`prepublishOnly` runs `npm run verify-release`, which calls `scripts/verify-release.sh`.
It checks that installed production versions match `package-lock.json`, that `npm audit --omit=dev` reports no advisory, and that the packed tarball bundles exactly the installed production tree.
Step 1 rehearses it before tagging, after `npm ci` and the build, because packing needs `dist/`.

Bundled packages are frozen in the tarball, so a Dependabot fix on `master` reaches consumers only through a new release.
`overrides` do not apply to bundled packages, so `verify-bundled-dependencies.sh` rejects them.
To fix a transitive advisory, bump or replace the direct dependency that pulls it in.
`npm audit fix` cannot update bundled packages, even when `npm audit` suggests it.
A dependency that needs platform-specific optional packages cannot be bundled, because the tarball would hold only the packer's platform.

To pick up an advisory fix, update the lockfile, run `npm ci`, review `npm audit --omit=dev`, and publish a new release.
Use `npm update <package> --package-lock-only` for a transitive package within its range.
Use `npm install <package>@<patched-version> --package-lock-only` for a direct dependency, which also rewrites its exact pin in `package.json`.
Add a new production dependency with `npm install <package> --save-bundle`, so it lands in `bundleDependencies` too.
`.npmrc` sets `save-exact`, and every dependency and devDependency is pinned to an exact version.

The verification scripts need `jq`.
Format them with `shfmt -w scripts tests/test_helper.bash`, not `shfmt -w .`, which would also rewrite the bats-core submodule.
Their bats tests run with `git submodule update --init` then `./tests/bats/bin/bats tests/*.bats`.

## 5. Create the GitHub release

```sh
gh release create vX.Y.Z --generate-notes --verify-tag
```

Then check that npm shows the new version:

```sh
npm view @itinerisltd/composify version
```
