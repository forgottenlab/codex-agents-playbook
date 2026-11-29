# Git review procedure

Applies: reviewing Git changes, staging, commits or GitHub operations (issues, PRs, reviews, Actions and releases).
Load before those operations. Prerequisite: entry safeguards; no module imports.

Prefer `git add path/to/file` or `git add -p`.
Before any commit:

1. Check `git status`.
2. Inspect the relevant working-tree and staged diff.
3. Ensure unrelated user files are excluded.
4. Apply repository-specific privacy and validation requirements.

The broad-staging conditions, prohibited commit contents and push authorization
are owned by the entry, not redefined here. A suggested commit message or proposed
next objective is not permission to commit or push.

Never push, rewrite history, or delete branches without explicit permission.

## GitHub operations

Use Git CLI for local version control, diffs, staging, commits, branches and
ordinary Git remote operations. Prefer gh CLI for GitHub issues, pull requests,
reviews, Actions and releases. Use `gh api` when a native gh command cannot
perform the API operation. Use the GitHub Connector or official API as a fallback
only when authorized. Use browser or desktop controls only when necessary and
authorized.

Use the existing account and authentication. Verify Git HTTPS or SSH transport
separately from GitHub API authentication. A successful push does not establish
gh authentication or API reachability. Do not change credentials, token scopes,
authentication methods, account identity or repository permissions on your own.
Changing tools neither grants write permission nor bypasses a permission denial.
Existing authorization boundaries apply to commits, pushes, opening, merging or
closing pull requests, releases, and creating or closing issues. After a failed,
timed-out or ambiguous remote write, inspect the actual remote state before
deciding whether to retry.

For owned projects, check project guidance and applicable central GitHub engineering
standards. For external contributions, follow the target project's contribution
guide, templates and conventions. Search for duplicates before opening an issue.
Use the appropriate native issue type and omit labels that duplicate it. Open or
close issues and pull requests only with authorization. Review all public text
and attachments for privacy before submission.
