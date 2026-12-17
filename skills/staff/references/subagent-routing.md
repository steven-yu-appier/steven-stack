# Subagent routing

Use this contract whenever a skill delegates work. The workflow chooses the role and whether delegation is required. [Staff config](staff-config.md#models) names each role's model. This file chooses the control method. Explicit independence or model-diversity gates remain required.

## Contents

- Select a control method
- Model routes
- Enforce access
- Build the child prompt
- Stop delegated work
- Use a native subagent tool
- Handle unavailable routes

## Select a control method

1. Check the actual tool schema and host policy before planning a fan-out. Apply the fallback in **Model routes** before checking whether an authorized Orca worker or native subagent supports the resolved route, access mode and working directory. For supervised Orca work, follow the installed orchestration skill for worker launch and result collection. A skill does not override host restrictions on spawning or model selection.
2. Otherwise, follow **Handle unavailable routes**. Do not silently substitute a model or claim that an independent worker ran.

The host decides its own native tool syntax. `Task`, `Agent`, and similar names are examples of host APIs, not portable instructions.

## Model routes

When a workflow prescribes a model route, read it from
[Staff config](staff-config.md#models). This file owns launch, access control
and result collection.

Pass the model and effort as separate native tool parameters. For CLI launches,
Codex takes `-m <model> -c model_reasoning_effort="<effort>"`. Claude takes
`--model <model> --effort <effort>`. Check that the host supports the route
before launch. If the host cannot run it, use the current chat's default model,
omit the unsupported overrides and report the fallback.

## Enforce access

For direct CLI launches, append the access arguments to the model arguments. A prompt alone does not restrict tools.

| Agent kind | Read-only arguments                                                             | Write arguments            |
| ---------- | ------------------------------------------------------------------------------- | -------------------------- |
| `codex`    | `-s read-only -c approval_policy="never"`                                       | `-s danger-full-access`    |
| `claude`   | `--permission-mode plan --disallowedTools Edit Write NotebookEdit ExitPlanMode` | `--permission-mode manual` |

Confirm Full Access on the target Codex writer before dispatch. If its effective permissions are restricted or unknown, pause that dispatch and identify the worker setting that needs Full Access.

Keep read-only workers in that mode for the whole task. Do not approve a switch to write access. Claude plan mode restricts tools through its permission system. It is not an OS sandbox. Disable mutating MCP tools and other write-capable extensions for either kind. If the available controls cannot enforce the required access, treat the route as unavailable.

Keep source edits in the delegate's assigned worktree. Choose a writable report path outside every worktree.

## Build the child prompt

Every child prompt includes:

- Give the worker absolute paths to staff's and each required leaf skill's `SKILL.md` on its host. Tell it to read them.
- For interactive prompts, start with the registered Codex selector or Claude Code's `/steven-stack:staff` (plugin) or `/staff` (standalone). For injected prompts or an unavailable selector, send plain text with the paths.
- The role and any prescribed route name.
- Read-only or write access.
- The working directory or assigned worktree.
- File pointers instead of copied bulk context.
- The task's check scope and the absolute path to [Scoped checks](scoped-checks.md), with a required read before running or recommending checks.
- Success criteria and the expected output. Give each write delegate an absolute scratch file path for its complete report. Require it to finish the file before replying with the path. The report names changed files, verification results, and unresolved issues.

Read-only children return text. The parent saves long replies to the assigned report path. Never relax read-only access to obtain a report file. Collect results through the selected host.

Tell a write-capable child which files it owns. Give concurrent writers separate worktrees or disjoint files. The parent reads every report and reviews every diff. The parent writes the final synthesis.

## Stop delegated work

When the owner asks to stop, acknowledge the request immediately in the original conversation. Stop the affected workers and any jobs they started. Check their status and report which stopped and which are still running or unconfirmed. Continue only work outside the stopped scope that the owner still authorizes.

## Use a native subagent tool

When a route is prescribed, use its model and reasoning effort as native tool parameters. Translate the CLI settings in the tables into native tool controls; CLI arguments are not native tool parameters. A prompt-only access instruction does not satisfy **Enforce access**. Launch independent children before waiting for any child. A native tool is valid only when it can preserve any requested route, the access mode, and the working directory. Confirm each result belongs to the assigned task before accepting it.

## Handle unavailable routes

For Orca reviews, use a native Codex subagent or an attached terminal with enforced read-only access. If neither is available, apply the caller's fallback, including the [simplification review fallback](../../ss-simplify-code/SKILL.md#step-2-review-reuse-and-redundant-work).

For optional helper work, continue in the parent and state that delegation was unavailable. For required delegation or independent judgment, including **architect**, **arena**, and **interrogate**, mark the affected step pending and name the unmet independence or access requirement. Continue only work that does not depend on that step; do not ship while required work is pending. Never replace independent review with the parent's opinion, silently downgrade a route, or label a write-capable child read-only because its prompt asks it not to edit.
