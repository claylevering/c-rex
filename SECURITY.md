# Security

<img src="assets/oops.png" alt="C-Rex looking sheepish, tangled in a cable" width="160" align="right">

These tools run inside your terminal with your permissions, so please report anything that looks wrong.

Use **Report a vulnerability** on the repository's Security tab, not a public issue. Say which tool and version, and what someone could do with it. Only the latest release of each tool gets fixes.

For a problem in Rex itself, contact Superlogical.

## Builds and releases

CI runs pull requests on disposable GitHub-hosted runners with read-only repository access. It has no deployment credentials, OIDC grant or shared build cache. Keep fork code out of privileged workflows. Never check out a contributor's branch with `pull_request_target` or publish artifacts from a pull request run.

Pin actions by full commit SHA. When updating Rex or Claude Code, verify the publisher's release and update the version and Linux SHA-256 together in [CI](.github/workflows/ci.yml). Review changes to the lockfile and workflow pins before merging.

Only the upstream release job can write repository contents. It uses GitHub's temporary job token to publish a checked tag. It runs no plugin code and packages tracked files from the tagged commit. The site deploys separately through [Cloudflare](site/README.md). If a workflow ever needs cloud access, use [OIDC](https://docs.github.com/en/actions/concepts/security/openid-connect) in a separate trusted job with a narrowly scoped identity and a protected environment.
