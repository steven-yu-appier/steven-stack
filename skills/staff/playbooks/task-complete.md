# Task complete

Staff dispatches [workers](../references/subagent-routing.md) within the task's delivery limits. Workers return their results to Staff.

**One question per round.** When a Jira Task or Story implementation round starts, ask the owner once: 「這輪需要執行驗證嗎？」 Skip the question when the request already says whether to verify. If verification needs an action that only the owner can do, such as a sign-in, opening a third-party screen, or a physical display, list the exact steps in the same question. Continue implementation while you wait for the answer. Push, PR updates, report upload and Jira sync run without a question. If the owner answers no, skip step 2 and the verification comment, and record in the PR and the handoff that verification did not run.

1. **Cleanup.** Run the [delivery addon, cleanup and test audit](opening-a-pr.md#delivery-addon), then final checks. Commit when authorized and return the tested revision.
2. **Verification.** For every Jira Task or Story round, assign an independent [AC verifier](../references/ac-self-verification.md) to verify the revision, prepare one complete report and confirm its upload. When verification runs on the preview, complete step 3 first.
3. **PR.** Follow [Opening a PR](opening-a-pr.md) for push, remote commit verification and PR readback. Refresh the PR body after verification.
4. **Jira.** Dispatch [using-jira](../../using-jira/SKILL.md) when each input is ready. The verified report URL goes in the verification comment of the verified Task or Story. Applicable preview URLs from the verified PR body go in the Story preview comment.
5. **Handoff.** Complete the handoff without polling or waiting for CI. Staff sends failed ACs back for repair and rechecks affected evidence. Record the revision, URLs, comment IDs and pending work. Reconcile uncertain writes before retrying. The round is complete only when the report upload and Jira readback succeed, or when the handoff names the reason each one is pending.
