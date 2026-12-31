---
name: wassup
description: Summarizes the staff-config Jira user's active-sprint Tasks, and the PM Stories that involve them (including grooming-sprint Stories that are assigned to the user, hold their Tasks, or mention them), as a short status table with next steps.
---

# Wassup

Report where the owner's active-sprint work stands, one row per Story or standalone Task. The scope matches the board filter on the owner and the PM. The owner reads this to decide what to pick up next, so each row must say what changed and who moves next.

This skill is read-only. It makes no Jira, GitHub, or branch changes.

For account-specific settings, use [Staff config](../staff/references/staff-config.md). `jira.user` is the owner. `jira.team` names the PM, BE, and QA contacts.

## 1. Collect

Hand the read to **using-jira**. The operation is this one read-only command, run outside the sandbox through a login shell, and the result is its JSON:

```zsh
python3 <this skill>/scripts/collect.py [--board <id>]
```

The default board is 406 (AI project, active sprint). A board ID or board URL in the invocation arguments overrides it.

The script returns JSON:

- `active[]`: one entry per row. `story` is the Story, or `null` for a standalone Task. `tasks[]` lists every Task linked to that Story or under it, from any sprint and any assignee. `mine` marks the owner's Tasks.
- `source` says why the row exists:
  - `my_task`: the owner has an issue in the active sprint.
  - `pm_story`: an open Story in the active sprint assigned to a `jira.team.pm` person. It has a Task assigned to the owner in any sprint, or it @mentions the owner.
  - `groom_story`: an open Story in the grooming sprint, `jira.ticket_defaults.sprint` on the same board. It is assigned to the owner, or it is assigned to a `jira.team.pm` person and has a Task assigned to the owner in any sprint or @mentions the owner. `groom_sprint` names that sprint, or is `null` when the board has no sprint by that name.
- Each issue has its Jira `url`, `status`, `closed`, `assignee_role`, and `mine`. Open issues, Stories, and the owner's issues also have `updated`, linked `prs` (title contains the key, authored by `github.user`), and `comments.recent[]` with `author`, `role` (`owner`, `pm`, `be`, `qa`, `other`), `created`, `updated`, and `text`.
- Stories also have `owner_mentions`: whether the description @mentions the owner, and the latest comments that do.
- `closed[]`: keys of rows whose Story and owner Tasks are all Done or Won't Do.

A Task belongs to a Story through its parent or a linked Story. The script does that grouping, so do not regroup rows.

If the script exits with an error (wrong Jira account, no active sprint, acli signed out), report that one line and stop.

## 2. Judge each row

For each row, read the Story and all its Tasks together. Comments often carry the real state, so use them as well as the Jira status.

Leave Done items out of the table. Done means Jira's done status category, which includes Won't Do. Rows in `closed` get no row.

Describe the row from the owner's side when the owner still has open work in it. Otherwise describe the whole Story and name who moves next. For example, the owner's Tasks are Done but BE is still building and QA has not tested: status `FE 完成，BE 實作中`, next step `等 BE 完成後 QA 驗收`. A Story that waits only on a release gets a next step like `等 12/15 release`. A `pm_story` or `groom_story` row with no owner Task, whose Story the owner is not assigned, exists because the Story @mentions the owner. Read `story.owner_mentions` for what the mention asks. If the only mention is in the description, describe the whole Story. A `groom_story` usually waits on grooming, so a row with no owner reply often reads like status `PM 邀請 groom`, next step `讀 Story 準備 groom`.

1. **Order the comment events.** Merge the Story's and Tasks' recent comments by time. A comment whose `updated` is later than `created` was edited. Treat the edit as a new event.
2. **Find who moves next.**
   - PM, BE, QA, or others commented after the owner's latest comment and the comment concerns the owner's work or asks the owner: the owner must read and respond. For example, status `PM 已回覆`, next step `review impl. plan again`. Say what the reply affects if the text shows it, such as AC, plan, or scope.
   - The owner's comment is the latest and asks a question or proposes or revises a plan: the row waits on the people who must confirm it. Use the people the comment names. Otherwise infer them from the topic: scope and AC go to PM, API and data go to BE, test plans go to QA. For example, status `已發佈 open question 留言`, next step `等待 PM/BE 確認`. If no one has replied for more than three working days before today's date, make the next step a follow-up, such as `催 PM 回覆 plan`.
   - The owner's comment is the latest and revises a plan only to adopt answers already given: the owner moves next, usually to implement.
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
- Count each CJK character as one unit and each English word, key, or slash group such as `PM/BE` as one unit. Punctuation does not count. For example, `已發佈 open question 留言` is 7 units. Cut a longer cell down instead of listing every action.

Put rows where the owner moves next first. Then put rows waiting on others, then rows not started. Within each group, put the earliest ETA first. An ETA can appear in an issue or PR title, such as `[ETA: 12/09]`. Rows without an ETA go last in their group.

Below the table, add at most one line each:

- Keys in `closed`, as a count: `另有 N 項已結案`.
- A row where the Story grouping was ambiguous (`other_stories` is not empty), named by key.

Do not add other prose. The owner asked for the table.
