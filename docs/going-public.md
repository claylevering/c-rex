# Going public

<img src="../assets/sleepy.png" alt="C-Rex asleep, hugging a glowing cursor" width="160" align="right">

The repository is private for now. Work through this list on the day that changes.

## Before

- [ ] Review `git log --all -p` and all branches and tags. Check examples, screenshots, author and committer addresses with `git log --all --format='%ae %ce' | sort -u`. Switching to a GitHub noreply address only affects future commits.
- [ ] Scan history and the working tree with `gitleaks git . --redact --log-opts="--all --full-history --diff-merges=first-parent"` and `gitleaks dir . --redact`.
- [ ] Check that no Rex artwork slipped in. C-Rex is original, and the Rex logo belongs to Superlogical.
- [ ] Confirm that MIT is still the license you want.
- [ ] Review and merge the workflow and site changes to `main`. Run `bun run check` and check the deploy output for private files.
- [ ] In Actions settings, keep workflow permissions read-only, disable approval of pull requests by Actions and require full-length action SHAs. Leave write tokens and secrets for forks disabled.

## The switch

```sh
gh repo edit claylevering/c-rex --visibility public --accept-visibility-change-consequences
```

## After

- [ ] Turn on private vulnerability reporting, which [SECURITY.md](../SECURITY.md) relies on.
- [ ] Turn on secret scanning and push protection.
- [ ] Require approval for all outside contributors before running workflows. Review workflow changes, tests, dependency updates and scripts before approving.
- [ ] Protect `main` with pull requests, code owner review and both `check (preview)` and `check (snapshot)` status checks. Confirm the names in the first run.
- [ ] Restrict creation, updates and deletion of `v*` and `*--v*` tags to release maintainers. Old tags may point at different workflows. Confirm the [release tags](../CONTRIBUTING.md#release) exist for the advertised versions, including Amber's `v0.1.0`.
- [ ] Upload `assets/banner.png` as the social preview in the repository settings. GitHub has no API for it.
- [ ] Test the [install steps](install.md) from a clean account, including Amber and both Claude Code plugins.
- [ ] Set the repository homepage to [c-rex.claxx.gg](https://c-rex.claxx.gg/), verify guide links anonymously and [redeploy without the preview flag](../site/README.md#publish).
- [ ] Add the `rex-plugin` and `rex-terminal` topics. [rexplugins.dev](https://rexplugins.dev) lists every public repository with the first one.
- [ ] Submit the plugin to the [Rex plugin registry](https://github.com/bedirhangull/rex-plugin-registry), which feeds [rexpluginmarketplace.com](https://rexpluginmarketplace.com).
- [ ] Tell the Rex Discord.
