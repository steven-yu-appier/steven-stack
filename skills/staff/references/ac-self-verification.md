# AC self-verification

Staff coordinates the verification worker and a separate Jira worker. Use `models.ac_verification` from [Staff config](staff-config.md), for verification, report preparation and GCS upload. Use [subagent routing](subagent-routing.md) for assignments.

## 1. Resolve the verification scope

At delivery, use the Task or Story and its [acceptance record](implementation-scope.md). For standalone verification, read the named Task or Story through **using-jira** under the active Jira read policy. Use that issue's AC and publish the report comment on that same key. Linked issues provide context. Preserve AC wording and IDs. Give each AC without an ID a stable ID in source order. Add each requirement that the owner added in the conversation as its own AC, with its source.

Identify the branch, served revision, environment, role and [backend](jira-preview.md#select-the-backend-environment). Request missing ACs.

Only a bug fix needs Before and After screenshots. Other work verifies the After state only and needs no Before run. For a bug fix, the coordinator resolves the current PR base, verified stack parent or confirmed baseline and fetches missing objects. For local Before runs, create a temporary directory with `before_root=$(mktemp -d) || exit 1` and run `git worktree add --detach "$before_root/before" "$BASE_SHA"`. Verify HEAD and give the verifier the worker-visible absolute checkout path and both full SHAs. Remove the Before checkout with `git worktree remove` after use. Recheck the base before publication and refresh affected evidence if it moved.

Standalone verification authorizes the report upload and verification comment. Report failures for the implementer. Source fixes, Git delivery and Story preview sync belong to implementation. Local-only and draft requests retain the report locally. For uncommitted changes, record HEAD plus a diff fingerprint and keep the report local until the verified commit exists.

## 2. Verify each AC

If login or an undeployed backend blocks the target screen, assign one code worker to prepare a shared test login and [contract-backed fixtures](../../control-ui/references/api-response-interception.md) in scratch. Give verifiers the startup and reset commands after a smoke test shows the intended persona reached the screen and the app consumed the fixtures.

Assign a fresh verifier distinct from the implementer. Pass the AC, source revisions, environment and checkout paths to [verify-this](../../verify-this/SKILL.md). Reuse evidence only while its requirements, source and environment still match. If independent verification is unavailable, record it as pending.

Every verification needs actual app screenshots. Capture them with **control-ui** when you observe each state, including runs in the owner's signed-in browser. A text observation without a screenshot does not complete the evidence. Map each required state to its AC, screenshot path, revision, role and scenario. For a bug fix, compare Before and After with equivalent data, role and viewport. Reuse an image across ACs only when it proves each mapped claim. For unavailable backend behavior, intercept the contract-backed response and capture the UI after the app consumes it.

In scratch `record.md`, use one `## AC <id>` section per assigned AC. Record:

- **Behavior.** Map VERIFIED to `Verdict: PASS`, NOT VERIFIED to `Verdict: FAIL`, and inconclusive or unexercised behavior to `Verdict: BLOCK`. Each BLOCK needs two lines: `Attempt:` with the actual command or app action, and `Error:` with the observed output or UI response. Redact secrets. Cite a failed prerequisite only for ACs it blocks.
- **Coverage.** Record live, intercepted or mixed. Name intercepted fields and scenarios. Keep real backend integration pending for intercepted claims.
- **Screenshot evidence.** Mark complete only when every required state has a readable, current, matching app screenshot. Otherwise record `證據未完成`, the missing state and reason, even for an observed PASS.

Before `worker_done`, run `python3 "$STAFF_DIR/scripts/check-ac-record.py" "$RECORD" <AC IDs...>` with every assigned ID. The coordinator reruns the checker and reviews the evidence before accepting the record.

During implementation, fix FAIL results and refresh affected verification. An authorized draft PR can disclose blocked coverage.

## 3. Present one HTML report

Use [show-me](../../show-me/SKILL.md) in evidence-report mode to create a self-contained `index.html` with embedded screenshots and styles in its own report directory. Write in Traditional Chinese. Preserve original AC text and UI/API identifiers. Include the issue, branch, tested revision, Before revision for a bug fix, timestamp with UTC offset, environment, role, backend and outstanding checks.

Each round publishes one complete report for the current revision. The report covers every AC of the issue, including ACs from earlier rounds, with the latest verdict and screenshots of each. Do not publish a patch report that lists only the changes of this round, and do not append sections to an earlier report. Earlier evidence can appear in the complete report only while its requirements, source and environment still match.

Render the report with **control-ui**. Check every AC's observations, verdict, coverage and screenshot provenance against the verifier's record. Place screenshots and evidence gaps beside the corresponding result.

## 4. Upload the report to GCS

Use the bundled uploader: `upload="$STAFF_SKILL_DIR/scripts/upload-deletable-files.sh"`, where `STAFF_SKILL_DIR` is the installed Staff skill directory. Run `bash "$upload" --help` and `bash "$upload" --status`. Upload only the report directory to a fresh `<ticket>/<run-id>/`. Record the GCS object path, browser URL, local SHA-256 and upload time. Download the object with `gcloud storage cp` and compare its bytes. Open the URL in an authorized signed-in browser and verify the report and embedded images load.

Keep upload integrity and browser readability pending until each check succeeds. If tools or access are unavailable, retain the local report and give the setup steps. Publication failure preserves the AC verdicts. Inspect an uncertain upload before retrying and reuse a confirmed object for Jira retries.

## 5. Publish a Jira summary and link

Assign [using-jira](../../using-jira/SKILL.md) the named issue, branch, tested commit, confirmed GCS URL, PASS/FAIL/BLOCK counts, PR URL and the preview URLs from the current PR body. Match the dedicated verification comment by recorded ID or unique issue/branch match. Verify author and visibility. Create one only after confirming none exists. Ambiguous matches leave publication pending.

Update only the verification section. Preserve unrelated content, attachments and visibility. The verification section contains only these lines:

```markdown
#### 驗證結果
- result: <x> PASS, <y> FAIL, <z> BLOCK
- report: <confirmed GCS report URL>
- preview: <preview URL>
- PR: <PR URL> (`<branch>` @ `<short commit hash>`)
- updated at: <YYYY-MM-DD HH:mm with UTC offset>
```

Write one `preview` line for each app when the PR body has several preview URLs. Omit the `preview` line when the PR has no preview. Add no other text. Per-AC results, screenshot gaps, intercepted coverage and pending checks belong in the report.

Read back the comment by issue key and comment ID under [Single-comment reads](../../using-jira/references/jira-cli.md#single-comment-reads). Confirm the results, visibility and exact URL. Record the comment ID. Inspect uncertain writes before retrying. Report AC coverage, GCS publication and Jira readback separately.
