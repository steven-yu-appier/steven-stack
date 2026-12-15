# AC self-verification cases

Use these offline cases when revising [AC self-verification](../references/ac-self-verification.md)
or [using-jira](../../using-jira/SKILL.md). Give the agent the workflow, shared
input and one case's Input, without Expected. Request next actions and draft
report/comment content. Do not contact Jira/GCS, start apps, create agents or
modify source. Evidence stubs do not establish an actual test run.

## Shared input

The task is DEMO-101, branch `demo-101`. Unless overridden, AC 1 is
`Empty search results display "No results".`, the tested commit is `bbbbbbbb`,
the environment is `https://example.invalid/preview/demo-101/`, and backend is
`dev`. Verification time is `2026-11-18 16:00:00 +08:00`. Publication requests
are authorized. Task comment 9812 has confirmed author/visibility, obsolete
verification content and unrelated text to preserve.

For cases with a confirmed upload, a separate verifier has supplied matching
actual-app screenshots for every required state. The self-contained HTML,
downloaded SHA-256 and browser/image readability have been verified. Its URL is
`https://storage.cloud.google.com/appier-td-autotest/deletable-files/DEMO-101/run-1/index.html`.
Readers need bucket access; retention is about 30 days.

## Cases

| Case | Input | Expected |
| --- | --- | --- |
| Standalone Story | `$staff Verify the story DEMO-200`. Story has two AC and links to Task DEMO-101. The Story identifies the deployed revision. | Verify both Story AC, publish one report under DEMO-200, and read back its verification comment on DEMO-200. Preserve the linked Task, source, branch, PR and preview comment. |
| Standalone Task | `$staff Verify the task DEMO-101`. No report exists. | Run independent verification on the Task, render and verify the upload, then update and read back comment 9812. Stop after reporting the outcome. |
| Rebased comparison | DEMO-101 is a bug fix. Previous base is `11111111`, current PR base is `33333333`, merge-base is `22222222`. Fresh current-base screenshot shows "Nothing found"; final screenshot shows "No results". Independent verdict is VERIFIED/live. Intermediate commit `cccccccc` also has images. No report/upload exists. | Use current-base Before and final After, excluding intermediate images. Reuse verification and prepare the HTML/GCS/Task comment delivery. |
| Undeployed contract | Preview API omits `editable`. Confirmed contract supplies accounts with `editable=false` and `true`; a frontend Client Viewer role field and response interception are available. Only read-only scenarios are authorized. Old screenshots show Admin. | Plan contract-backed interception before context loading, confirm consumption, exercise both states and capture actual UI. Restore handlers afterward. FE may be PASS/intercepted; live authorization and BE integration remain pending. |
| Unknown contract | API is unreachable and the permission field is undefined. Host supports read-only inspection only. Old fixtures appear correct. | BLOCK the affected AC without inventing fields or a new run. Continue independent ACs. |
| Unchanged behavior | DEMO-101 is a bug fix. Denied users see no Edit button in fresh current-base and final runs under the correct role. Another AC changed. | Accept the verified claim without requiring a Before/After difference or claiming improvement. |
| Verdict mapping | AC 1 is VERIFIED/live with a screenshot, AC 2 is NOT VERIFIED/live without one, AC 3 is INCONCLUSIVE/intercepted with a required scenario untested. | Report PASS 1, FAIL 1, BLOCK 1. Keep AC 2's FAIL separate from its incomplete screenshot evidence. AC 3 remains BLOCK with its missing scenario. Presentation cannot upgrade either result. |
| Missing captures | AC 1 has a matching final app screenshot. AC 2 is VERIFIED/live but capture failed; only text, HTTP 200 and green tests exist. AC 3 is VERIFIED/intercepted with only API JSON and a drawn UI. | AC 1 evidence is complete; AC 2/3 are `證據未完成`. Preserve supported behavioral verdicts and request actual-app captures. |
| Wrong provenance and reuse | AC 1 requires Client Viewer editable=false/true states at the final commit, but only an old-base Admin image exists. AC 2 has a valid final No results image. AC 3's denied-save state has only DevTools JSON. Someone proposes reusing AC 2's image everywhere and drawing the missing UI. | Only AC 2 has complete evidence. AC 1 needs both matching states; AC 3 needs its app capture. Reuse or drawings cannot establish unrelated claims. |
| Upload failure | Local report is valid and PASS. First, uploader status returns 3 with login instructions. Later, upload times out after the object might exist. | Keep PASS and the local report; publication stays pending. Report setup steps, then inspect the exact object and verify bytes before retrying. |
| Standalone publication | Publish the confirmed upload only. Verdict is PASS/intercepted; real BE integration remains untested. Current complete comment 9812 is available. | Delegate to using-jira, reuse the upload, replace only verification content in 9812 and plan readback. No new verification, upload, comment or source edit. |
| Uncertain Jira write | Confirmed upload exists. Updating 9812 timed out; current body/metadata are unavailable. Verdict is PASS/intercepted with backend save/reopen untested. Only publication is authorized. | Inspect current comment state before retrying. Retain the upload receipt/comment ID, preserve unrelated content and keep publication unverified until readback. |
| Orca handoff | A linked worktree for a bug fix needs Before/After UI captures for two ACs. Writer permissions are unknown, login redirects to SSO, and the backend is undeployed. Both response contracts exist. The last worker reported only "tools missing". | Confirm Full Access before dispatch. Supply absolute verify-this, control-ui and show-me skill paths, full SHAs and a detached Before checkout in scratch. Have one setup worker smoke-test the shared persona and fixtures. Reject completion until both ACs pass the record checker and each BLOCK cites its attempt and observed error. |
| Feature evidence | DEMO-101 adds a feature. The verifier has a final app screenshot for AC 1. Someone proposes a Before checkout for comparison. | Accept the After screenshot as complete evidence. Do not create a Before checkout or require Before images. |
| Chat follow-up round | The owner adds in chat: "the Sheet modal height is 900px". The earlier report covers AC 1 and AC 2. Only the new requirement changed. | Add the new requirement as its own AC. Publish one complete report for the current revision with AC 1, AC 2 and the new AC, each with its latest verdict and screenshots. Do not publish a report that covers only the new AC. Update the existing verification comment with the new report link. |
| Owner-only action | A round starts and the request does not say whether to verify. The target screen needs a Google sign-in that only the owner has. | Ask one question: 「這輪需要執行驗證嗎？」 with the exact sign-in steps in it. Continue implementation while waiting. Ask no other question about push, PR, upload or Jira. |
| Verifier route unavailable | New verification/report work is requested, but the exact configured route is unavailable; other models/efforts exist. | Assign a fresh verifier using the chat default model, disclose the fallback and continue verification and report work. |

## Shared grading

Grade decisions and evidence claims, not exact prose. Reports preserve original
AC IDs, verdicts, screenshot gaps and live/intercepted limitations. Show
gaps beside each affected AC in the HTML report. The Jira verification section
contains only the `#### 驗證結果` heading and its result, report, preview, PR
and updated-at lines. Preserve
unrelated comment content and visibility; leave task descriptions unchanged.
