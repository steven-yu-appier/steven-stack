# Preview links and Jira sync

Use this reference to select the backend for frontend verification and PR delivery. Preview derivation and Jira synchronization below apply only to new PRs in `ad-cloud-portal` or `idash-mono`; ordinary existing-PR maintenance preserves preview URLs. Resume pending synchronization for the same PR.

## Select the backend environment

Choose from the task scope before verification. Honor an explicit user choice;
otherwise apply the table without asking. Skip repositories without a selectable backend.

| Backend | When | How |
| --- | --- | --- |
| `stg` | Pure FE work using existing backend behavior | No configuration or title prefix required |
| `dev` | FE work requiring backend integration | Prefix the PR title with `[use dev]` |

The title convention applies to `idash-mono` and `ad-cloud-portal`; use other
repositories' own conventions. Record the backend in the PR body and use it for
verification. Preview URLs remain unchanged.

## Derive preview URLs before creation

For `ad-cloud-portal`, use `https://adcloud-stg.appier.info/preview/<branch-name>#`, substituting the exact PR head branch name and retaining the trailing `#`.

For `idash-mono`, run the repository's existing helper from its root:

```sh
node .agents/skills/create-draft-pr/pr-facts.cjs --base <target-base>
```

Use the returned `previewLinks` verbatim. The URL shape is `https://idash-staging.appier.org/pr/<branch>/<folder>/#/`, always on staging regardless of the selected backend. `configs/appNameToFolderName.js` owns app-to-folder mapping; the helper owns changed-app detection. Include one link per changed app.

**Campaign Rules library-only exception.** Inspect `git diff --name-only origin/<target-base>...HEAD` against the same base used by the helper. When the nonempty diff contains only paths under `libs/campaign-rules/`, include the same preview as `apps/campaign-rules`, even if the helper returns `noApps: true`. Reuse that preview if already returned. Otherwise read the package name from `apps/campaign-rules/package.json` and call the helper's exported `buildPreviewLink(branch, packageName)` with its returned branch. This reuses the canonical folder mapping without hand-building a URL. Do not extend this exception to other libraries or mixed diffs.

Apply that exception before interpreting `noApps`. If no app or exception produces a preview, omit preview links, report the reason, and skip Jira preview synchronization. A missing helper, nonzero exit, or missing package/mapping leaves preview generation pending; resolve it before creating the PR.

Include the derived URLs in the PR body before creation. After creation or pickup, verify the remote PR matches the repository and head branch. Read its body before reconciling the Story comment. Record its ID and verified outcome.

## Synchronize the Story comment

Delegate preview synchronization to [using-jira](../../using-jira/SKILL.md).
Its assigned child performs Story/comment reads, updates,
and readback under [Jira operations](../../using-jira/references/jira-cli.md),
following active Jira tool and cache instructions.

1. Read the preview URLs from the current remote PR body and use them exactly. For multiple iDash apps, preserve all app labels and URLs. Missing or ambiguous links block only synchronization; ask for the unresolved choice.
2. Resolve the Jira Story from the conversation, branch, task documents, or PR. Validate keys against `^[A-Z][A-Z0-9]+-[0-9]+$` before use. Resolve a subtask's parent through acli or REST API. Ask only when the Story is unresolved or ambiguous.
3. Read the current comment under [Single-comment reads](../../using-jira/references/jira-cli.md#single-comment-reads). With a known preview comment ID, read only that comment. Otherwise list the Story's comments to locate it. Obtain complete ADF before editing an existing comment.
4. Match a preview comment associated with this PR URL; otherwise use a single preview comment with no PR association. Leave other PRs' comments untouched. Ask which comment to use if multiple candidates remain.
5. Update only the preview entries, preserving other content. If already current, make no write. If no comment exists, create one containing `Preview: <preview-url>` and `PR: <pr-url>` on separate lines; for multiple apps, put one labeled preview entry per app before the PR line.

Write the complete ADF body to a temporary file. Use `/opt/homebrew/bin/acli jira workitem comment update --key <STORY_KEY> --id <COMMENT_ID> --body-adf <FILE>` for a match, or `create --key <STORY_KEY> --body-file <FILE>` otherwise. Jira REST API is also supported. Preserve visibility, unrelated content, and media. Remove the temporary body file after use.

After writing, read back that comment by ID under [Single-comment reads](../../using-jira/references/jira-cli.md#single-comment-reads) and verify the Story, comment ID, PR association, and every preview URL. If a write fails or its outcome is uncertain, inspect current state before retrying to avoid duplicates. Report the verified outcome or pending inputs and failures without claiming synchronization succeeded.
