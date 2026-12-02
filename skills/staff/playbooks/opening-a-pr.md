### Opening a PR

Use for authorized code delivery. Investigation, Story breakdown and planning,
and Jira-only workflows stop at their own outputs and do not invoke this playbook.

## Contents

- Delivery scope, worktree, and commits
- Delivery addon
- Test audit, commit, and push
- AC self-verification
- PR writing and required body sections
- FE AC reviewer targets and freshness
- Preview synchronization, publication, and readback
- Forge, stacks, readiness, and babysitting

For implementation and fix work, follow Staff's **Automatic delivery** scope in [`../SKILL.md`](../SKILL.md#autonomy). Read-only playbooks and explicitly limited requests perform only their authorized actions. During [Task complete](task-complete.md), workers execute their assigned sections and return results to Staff. Use [Staff config](../references/staff-config.md) for GitHub identity. For new PRs, set `pr_assignee` to the requested GitHub login or default to `github.user`.

**Acceptance gate.** Apply [Acceptance and delivery](../references/implementation-scope.md#acceptance-and-delivery) before drafting readiness claims. Use its acceptance record to build Verification. Keep authorized draft publication separate from QA readiness when coverage is pending.

**Backend environment.** Reuse the selection made for verification, or [select it from the task scope](../references/jira-preview.md#select-the-backend-environment) for PR-only work. Apply it to the PR body and repository title convention on creation or update.

**Worktree.** Reuse the task's current branch and worktree for delivery, including follow-up fixes to an existing PR. Create any needed isolated worktree during task setup, before implementation; give concurrent writers separate worktrees or disjoint files. Preserve unrelated work and published history. Delivery does not reset the checkout, reconstruct the change from main, or move it onto a fresh branch.

**Commits.** Keep commits small, ordered, and independently landable. Rebase or amend only unpublished task commits; append follow-up commits to a published branch so delivery remains a normal push. Follow the format in [`/playbooks/writing-a-commit.md`](writing-a-commit.md).

## Delivery addon

Run `ss-simplify-code` once after implementation and before final verification for every delivery, including local handoffs without a PR. Supply the settled code scope, constraints, and prior cleanup outcomes. Reuse the Staff delivery result when the scoped code and constraints are unchanged, rather than dispatching the addon twice. Every code delivery runs the pass regardless of size; empty or non-code scopes report a no-op. Finish `deslop` and `no-comments` cleanup within the authorized delivery diff, refresh the addon only for code changed since its pass, then run the caller's applicable final checks on the resulting source. A pending or failed final verification is not a successful delivery. The addon does not replace `interrogate`, and `ss-code-review` remains standalone.

**Test audit.** When preparing or committing implementation changes, or reviewing task tests, invoke `test-audit` in audit mode. Account for every task-added or modified test using its candidate evidence and value/retention bars. Apply its authoring gate to new or rewritten tests. Remove only task-added tests proven to lack distinct coverage; keep unchanged pre-existing tests intact. Use repository verification and review policy in place of external tooling or landing flows. Run focused checks after audit edits and report test dispositions and failed or unavailable verification in the handoff and PR. If the skill is unavailable, mark the audit pending. A task with no added or modified tests reports that disposition without adding tests for the audit.

**Commit.** After cleanup, test audit, and applicable final checks pass, inspect `git status --short`, `git diff --cached`, and the task diff. Identify the exact task paths and hunks before staging. When the index contains only task changes, stage those changes, inspect the complete staged diff, and commit under repository conventions. When unrelated staged changes occupy disjoint paths, inspect the full `HEAD`-to-working-tree diff of the task paths and use `git commit --only ... -- <task-paths>`; this commits those paths while retaining unrelated index entries. Add intended new files by explicit path first. If unrelated hunks share a task path and cannot be isolated confidently, leave commit pending rather than including them or clearing the user's index. After commit, inspect the committed diff and remaining staged diff to verify task isolation.

**AC self-verification.** For Jira task numbered AC, run [AC self-verification](../references/ac-self-verification.md) against the stable tested source. Follow its rules for preview dependencies, reruns, and publication limits.

**Push.** Resolve the current branch and its required remote or existing upstream; use `git push -u origin HEAD` only when no repository rule or upstream specifies another destination. Attach a detached worktree to the intended task branch before pushing. An ambiguous destination leaves push pending. Use a normal push and verify that the intended commit reached the remote branch. If the push is rejected or its outcome is uncertain, inspect the remote before retrying; forced updates require a separate explicit user instruction. A failed push leaves publication of that change pending.

**Continue to the PR.** After a verified push, find the open PR for the exact repository and head branch through `gh`. For an existing PR, preserve its base and preview URLs, refresh its body from the complete current change and verification evidence, and correct its environment title prefix if needed. Apply changed metadata with `gh pr edit` using `--body-file` or `--title` as needed, then perform the freshness and readback checks below. If the title and body are current, verify them without an edit. If no open PR exists, resolve the base from the user, repository convention, or verified remote default and create a draft; ask only if that choice remains ambiguous. Do not modify a closed or merged PR. Report the delivered commit, remote branch, PR URL, verification results, and any pending actions after completing the authorized delivery steps.

**PRs.** Write every PR title, PR description, and commit body with `/technical-writing`, then apply `/unslop`. Apply every technical-writing layer except Diátaxis. Use one word for each action, keep articles, and avoid `-ing` when a plain verb works.

**Titles.** Use Conventional Commits in the form `type(scope): subject`. Use `feat`, `fix`, `docs`, `refactor`, `test`, `chore`, or `perf` as the type. Use the changed app scope in the commits as the scope. Omit the scope if none exists in the commits. Keep the subject short and imperative. Name a real symbol when one carries the change. Append exact head branch name. For example, `AI-30704 feat: add persisted codex task recovery foundation`. Do not add a trailing period.

**Description ownership.** This playbook owns the complete PR body. Do not invoke another PR-description skill on its behalf. When the user explicitly names one, use its requested presentation conventions within this playbook's gathering, evidence, freshness, publication, and readback requirements; do not transfer ownership of the body or publication workflow. Read [`../references/pr-change-outline.md`](../references/pr-change-outline.md) for the visual conventions used below.

Explicit user instructions may replace the default body format or request a retained copy. They do not waive reading the complete change, labeling evidence truthfully, checking freshness, or reading the published result back. When the repository supplies a required pull-request template, use it as the outer structure and map the content below into its closest sections. Do not append a second template.

**Voice.** Write as one human talking to another. Avoid jargon and slang. Use simple, coherent, concise language. Use the repository's domain terms and real code symbols when they are the clearest words. Explain an unfamiliar term once. Do not compress the description into fragments that make the reviewer reconstruct the meaning.

**Purpose.** The PR body is a briefing, not the lab notebook. A reviewer and the future reader of the squash commit should learn why the change exists, the shape of the implementation, what deserves scrutiny, and how the author proved that the behavior works. The squash commit body is the PR body. Keep it near 40 lines. Use at most one compact `text` or `diff` block that remains readable as raw Markdown. Do not use Mermaid, HTML, task-artifact blocks, or a standalone link header.

Use this default template:

````markdown
- [ ] QA

## Why

<State the observable before and after in one or two short sentences. Name the approach only when it helps explain the result. Link the ticket or motivating review comment from the relevant sentence.>

## Change outline

<Use one short paragraph or the smallest useful structural view. Show relationships, ownership, order, or data flow. Do not repeat the file diff.>

<State a material out-of-scope boundary when needed.>

## Significant change

| Path | Symbol / component / hook / route | Breaking change and role |
|---|---|---|
| <repository-relative path> | <stable name> | <breaking change and concise role> |

## Tradeoffs and risk

- <Explain a non-obvious decision or rejected alternative.>
- <Name a compatibility, migration, rollout, rollback, or blast-radius concern.>
- <When the base branch is failing, state the continuing cost of leaving it unfixed.>

## Verification

| # | FE acceptance criterion |
|---|---|
| <source AC number> | <Criterion with the concrete state/action and confirmed expected result for the reviewer to check> |

<Brief author coverage with tested source/environment, plus any pending checks and reasons. For tasks without FE AC, omit the table and describe the relevant behavioral verification here.>
````

`Why`, `Change outline` and `Verification` are required in the default template. Omit `Tradeoffs and risk` when it has nothing material to say. Do not write `None.`.

The first non-empty line of every PR body must be exactly `- [ ] QA`, including when using a repository template. Include `## Significant change` with the breaking-change table above; when there are no breaking changes, retain the heading and table headers, omit the example row, and state that there are no breaking changes. Map the remaining content into the repository template without duplicating sections. Keep the body concise, but retain all required FE AC rows even when they exceed the approximate line budget. The tables do not count toward the change outline's one-visual limit.

**FE AC reviewer targets.** In Verification, list every FE-scope AC in source order using the confirmed numbering. Include enough precondition, action, and expected result for a reviewer to target the check, preserving the source meaning and recorded clarifications. Link the source story or relevant Figma state when useful. Exclude BE-only AC and omit the table when no FE AC apply. This is a requirements list, not a passed checklist; author coverage and pending checks belong in the brief prose below it. Do not add a separate FE AC section, screenshot column, image attachments, or screenshot upload step. Local visual acceptance still follows Implementation scope.

**Gather before writing.** Read the linked ticket or specification, the complete diff, the commit list, changed files, and enough surrounding code to understand ownership and behavior. For an existing PR, also read its current body, the motivating review comment, any accepted comment that changed scope, and any verification-evidence comment. Treat the existing body as context; rebuild its claims from the current full diff. Do not read every comment by default. Capture the current PR or branch head as `draftHead` before drafting.

**Change outline.** Use prose when prose is clearer. Use at most one visual. Split the PR when one bounded view cannot explain its independent changes.

**Verification coverage.** Report author-run behavioral coverage from the current source state, separate from the reviewer targets. Describe failed, blocked, unexecuted, or incomplete checks with their concrete reasons; assigning a reviewer target does not complete them. Do not include type-check, lint, git diff, build, compile, or routine test commands. For a performance change, report one primary number with its unit in `before → after` form. Do not claim that old evidence applies to the current head because later changes appear unrelated. State the tested source when the evidence comes from a different source state.

**Freshness gate.** Immediately before creating or updating the PR, read the current head again. If `currentHead != draftHead`, refresh the commits and diff, revise every affected section and set `draftHead = currentHead`. Do not publish until the draft describes the current head.

**Preview and Jira.** For a new PR in `ad-cloud-portal` or `idash-mono`, derive the preview URLs under [Preview links and Jira sync](../references/jira-preview.md), including its library-only exception, and include them in the body. After PR readback, return the preview URLs to Staff for Jira worker dispatch, or delegate the sync directly for standalone PR work. On pickup, finish a recorded pending preview sync for this delivery. Ordinary existing-PR updates preserve preview URLs. Report the Story key, preview URLs, comment ID and outcome, or the concrete pending reason.

**Body file.** Use a task-specific temporary file for the forge command. Do not retain one file per PR by default. When the user requests a retained copy, save it separately, keep it synchronized with the reviewed draft after every refresh, and still use a temporary forge input. Remove only the temporary file after publication. For a preview-only request, show the body without creating or updating the PR.

**Task files.** Apply [Task files and cleanup](task-artifacts.md) at handoff, including local-only delivery and blocked publication. Keep plans, task progress and useful screenshots in the task archive; consume forge inputs and execution logs from scratch. Confirm retained evidence links survive cleanup before declaring the handoff complete.

**Publish and read back.** Create or update the PR, then read its title, body, and head from the forge. Confirm that the title and body reflect the selected backend, the published body matches the reviewed draft, the selected template's headings appear once and in order, fenced blocks and links survived escaping, and the PR head still equals `draftHead`. If the head changed, refresh and publish again. For a new PR, run `gh pr view "$pr_url" --json assignees --jq '.assignees[].login'` and confirm the list includes `$pr_assignee`. If missing, run `gh pr edit "$pr_url" --add-assignee "$pr_assignee"` and recheck. Report any unresolved assignment. Remove the temporary file after successful readback.

Attach videos when they prove a claim. Do not paste full SHAs, swarm or arena lane recitals, lever-correction essays, file-by-file checklists, metric tables, or "CLEAN" verdicts. Put these details in a linked artifact. Do not use `## Summary` or `## Test plan` boilerplate. A commit body does not restate its subject.

**Forge.** Use `gh` for every PR operation, including create, edit, view, watch, and merge. Run every `gh` command outside the sandbox with escalated permissions; credentials are stored in the macOS Keychain. A sandboxed authentication failure is not evidence that the user needs to log in. Rerun outside the sandbox first.

**Size and stacks.** Prefer five narrow PRs to one large PR. A stack is a base-branch chain. The root PR targets trunk. Each child starts from its parent's exact tip and its PR targets the parent branch. Apply the Commits policy above when arranging later changes; published branches retain their history. Create a child with `gh pr create --draft --assignee "$pr_assignee" --base "$parent_branch"`. Retarget an existing child with `gh pr edit <pr> --base <parent-branch>`. Branch from trunk only for independent work. Rebase unpublished commits on trunk before substantial stack work.

**Readiness.** Open every PR as a draft with `gh pr create --draft --assignee "$pr_assignee"`. Run `gh pr view <number>` before you refer to PR status.

**Babysit.** Opening a PR does not start a babysit. Post the URL and keep building. Finish the phase or stack first. Run a separate babysit pass only when the user asks for one after the whole stack exists. A babysit for each new PR stalls the build and spends checks on commits that later waves restart. Push back when feedback drifts from intent.

For contested designs, confirm the `interrogate` review covered the resulting code before publication. Accepted review fixes require refreshed addon coverage and final checks. Return the verified PR to the coordinator.
