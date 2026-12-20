# Contributor guide for agents

This file indexes existing project guidance; consult the linked sources for
details and task-specific requirements.

## Quality gates

- Before pushing, check [PR Quality Checks](.github/workflows/pr-quality.yml):
  analysis must be clean at CI strictness (`flutter analyze --no-pub
  --fatal-infos`) and the applicable tests must pass. The workflow includes
  additional verification and test configurations.
- For release PRs, use [CODE_QUALITY_CHECKLIST.md](CODE_QUALITY_CHECKLIST.md)
  and [docs/CHECKLIST.md](docs/CHECKLIST.md).
- For Windows host verification, see [HOST_ENV_REQUIREMENTS.md](HOST_ENV_REQUIREMENTS.md),
  including native `dart.exe` resolution and task-owned `TMPDIR`, `TEMP`, and `TMP`.

## Workflow

- Work on a branch and open a PR; do not push directly to `main`.
- Use Conventional Commits for commit messages.
- For work spanning sessions, follow the existing root `HANDOFF-*.md` pattern.
  Related plans and reviews are in [docs/plans/](docs/plans/),
  [docs/reviews/](docs/reviews/), and [.hermes/plans/](.hermes/plans/).

## Boundaries

- Never commit API keys, access tokens, or other secrets.
- Do not hand-edit generated localization Dart files. Edit the ARB sources in
  `lib/l10n/` and regenerate with `flutter gen-l10n`; see [l10n.yaml](l10n.yaml).
