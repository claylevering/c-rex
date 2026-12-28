# Going public

<img src="../assets/sleepy.png" alt="C-Rex asleep, hugging a glowing cursor" width="160" align="right">

The repository is private for now. Work through this list on the day that changes.

## Before

- [ ] Read the whole history, not just the latest files: `git log -p`. Everything in it becomes public.
- [ ] Check the author email on the commits with `git log --format='%ae' | sort -u`. To hide it, switch to a GitHub noreply address and rewrite the history while nobody else has a clone.
- [ ] Scan the history for secrets, for example with `gitleaks git .`.
- [ ] Check that no Rex artwork slipped in. C-Rex is original, and the Rex logo belongs to Superlogical.
- [ ] Confirm that MIT is still the license you want.

## The switch

```sh
gh repo edit claylevering/c-rex --visibility public --accept-visibility-change-consequences
```

## After

- [ ] Turn on private vulnerability reporting, which [SECURITY.md](../SECURITY.md) relies on.
- [ ] Turn on secret scanning and push protection.
- [ ] Protect `main`: require a pull request and the `check` job.
- [ ] Require approval before Actions runs workflows from outside contributors.
- [ ] Upload `assets/banner.png` as the social preview in the repository settings. GitHub has no API for it.
- [ ] Follow the install steps in the README from an account that has never seen the repository.
- [ ] Install the Rex plugin through Amber from the public repository.
- [ ] Tell the Rex Discord.
