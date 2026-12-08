---
name: wassup
description: Summarizes the staff-config Jira user's Stories and Tasks in the active sprint as a short status table with next steps.
disable-model-invocation: true
---

# Wassup

Report where the owner's active-sprint work stands, one row per Story or standalone Task. The owner reads this to decide what to pick up next, so each row must say what changed and who moves next.

This skill is read-only. It makes no Jira, GitHub, or branch changes.

For account-specific settings, use [Staff config](../staff/references/staff-config.md). `jira.user` is the owner. `jira.team` names the PM, BE, and QA contacts.

## 1. Collect

Hand the read to **using-jira**. The operation is this one read-only command, run outside the sandbox through a login shell, and the result is its JSON:

```zsh
python3 <this skill>/scripts/collect.py [--board <id>]
```

The default board is 406 (AI project, active sprint). A board ID or board URL in the invocation arguments overrides it.

The script returns JSON:

- `active[]`: one entry per row. `story` is the Story, or `null` for a standalone Task. `tasks[]` are the owner's Tasks under that Story.
- Each issue has its Jira `url`, `status`, `updated`, linked `prs` (title contains the key), and `comments.recent[]` with `author`, `role` (`owner`, `pm`, `be`, `qa`, `other`), `created`, `updated`, and `text`.
- `closed[]`: rows whose owner items are all Done or Won't Do.

A Task belongs to a Story through its parent or a linked Story. The script does that grouping, so do not regroup rows.

If the script exits with an error (wrong Jira account, no active sprint, acli signed out), report that one line and stop.

## 2. Judge each row

For each row, read the Story and its Tasks together. Comments often carry the real state, so use them as well as the Jira status.

Leave Done items out of the table. Done means Jira's done status category, which includes Won't Do. Rows in `closed` get no row. In a Story row, describe only the owner's open Tasks; a finished Task matters only if it unblocks the next step.

1. **Order the comment events.** Merge the Story's and Tasks' recent comments by time. A comment whose `updated` is later than `created` was edited. Treat the edit as a new event.
2. **Find who moves next.**
   - PM, BE, QA, or others commented after the owner's latest comment: the owner must read and respond. For example, status `PM 已回覆`, next step `review impl. plan again`. Say what the reply affects if the text shows it, such as AC, plan, or scope.
   - The owner's comment is the latest and asks a question or proposes or revises a plan: the row waits on the people who must confirm it. Use the people the comment names. Otherwise infer them from the topic: scope and AC go to PM, API and data go to BE, test plans go to QA. For example, status `已發佈 open question 留言`, next step `等待 PM/BE 確認`. If no one has replied for more than three working days, make the next step a follow-up, such as `催 PM 回覆 plan`.
   - The owner's comment is the latest and reports progress: the owner continues the work it describes. The comment counts as delivery evidence.
   - No relevant comments: decide from Jira status and PRs.
3. **Add delivery evidence.**
   - Open or draft PR: implementation is under way or done. Use the PR title and state.
   - Merged PR: implemented. The next step is usually verification, QA, or release.
   - In Progress with no PR: claim code exists only if a comment or local evidence says so.
   - Backlog or To Do with no comments: not started.
4. **Use fresher local evidence when the session has it.** A worker report, an Orca item, or a Story chat can show progress that Jira does not show yet. Jira and PRs are the baseline. Never invent progress that no source shows.

When the evidence conflicts, trust the latest dated event. A PM reply after the PR opened can reopen the plan.

## 3. Report

Write the table in Traditional Chinese, in the plain, short style of **bro**. Keep domain words in English when they read better, such as PR, impl. plan, AC, and QA.

```
| story/task | status | next step |
| --- | --- | --- |
| [CAMD-29109 margin goal ui](https://appier.atlassian.net/browse/CAMD-29109) | 已開 PR | 補齊驗證 |
| [CAMD-27261 tiered adj.](https://appier.atlassian.net/browse/CAMD-27261) | PM 已回覆 | review impl. plan again |
| [CAMD-29077 SSH batch edit survey](https://appier.atlassian.net/browse/CAMD-29077) | 已發佈 open question 留言 | 等待 BE 確認 |
```

- **story/task**: The Story key and a short title for Story rows. The Task key and a short title for standalone Tasks. Keep the short title to a few words a reader recognizes. Make the whole cell a Markdown link to the row's issue `url`: the Story for a Story row, the Task for a standalone Task. The link lets the owner open the issue straight from the table.
- **status**: 15 units or fewer. State what is true now.
- **next step**: 20 units or fewer. Name the action, and the person if it is not the owner.
- Count each CJK character as one unit and each English word or key as one unit. For example, `已發佈 open question 留言` is 7 units.

Put rows where the owner moves next first. Then put rows waiting on others, then rows not started. Within each group, put the earliest ETA first. An ETA can appear in the title, such as `[ETA: 12/09]`.

Below the table, add at most one line each:

- Rows in `closed`, as a count: `另有 N 項已結案`.
- A row where the Story grouping was ambiguous (`other_stories` is not empty), named by key.

Do not add other prose. The owner asked for the table.
