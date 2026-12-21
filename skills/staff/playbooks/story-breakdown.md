### Story breakdown and planning

Use to clarify a Jira Story, plan its engineering tasks, or review its plan. Apply
[Staff's planning scope](../SKILL.md#autonomy) to every workflow call.

Use `models.jira_story_planner` for the planner and `models.jira_story_plan_reviewer` for the reviewer from [Staff config](../references/staff-config.md).
Dispatch them through [Subagent routing](../references/subagent-routing.md).

1. Have the Jira Story planner run
   [jira-dev-task-from-story](../../jira-dev-task-from-story/SKILL.md) with
   the Story, repositories, and requested scope. Relay clarification questions
   and confirmed answers between the planner and the user.
2. Have the independent Jira Story plan reviewer check the draft against the
   acceptance record and source pointers. For review-only requests, start here
   with the existing draft and return the findings.
3. Present the [review package](../../jira-dev-task-from-story/references/breakdown-format.md),
   for review. For a draft-only request, return the package and open questions here.
4. Show the owner the complete draft of each task to publish. Create a task only
   after the owner approves that draft. Show a draft again if it changes after
   approval. Pass only the approved drafts' Jira fields, Story relationships, and publication authorization to [Jira operations](jira-task.md).
