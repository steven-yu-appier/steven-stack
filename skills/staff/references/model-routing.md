# Model routing

If the host cannot run any configured route for a role, use the current chat's default model and continue the task. Omit unsupported model and effort overrides and report the fallback.

Read this file before choosing a delegated worker's model or reasoning effort.
Skills name workflow roles and link here instead of copying model IDs, effort
levels or model pools. Resolve the route here, then apply
[Subagent routing](subagent-routing.md) for host controls and access.

## Routes

The `[models.routes]` table in `~/.config/steven-stack/staff-config.toml` defines
each route. A route has an `agent` kind (`codex` or `claude`), a `model` ID and a
reasoning `effort`. Read the file before each launch, because the owner can change
it at any time. When the file, the `[models]` table, a role or a route is missing,
use the same key in the [template](staff-config.example.toml), and report that
the default applied. Look up each route name in the user's `[models.routes]`
first, then in the template. The workflow that names a pool decides how many of
its routes run.

Use the model and effort as separate native tool parameters. For CLI arguments,
Codex uses `-m <model> -c model_reasoning_effort="<effort>"`; Claude uses
`--model <model> --effort <effort>`. A route label is not a model ID.

## Workflow roles

Each key of `[models.roles]` names one route, or a list of routes for a pool.

| Workflow / role | Config key |
| --- | --- |
| Default code work | `default_code` |
| Exploration, general code review | `exploration_review` |
| how explorers | `how_explorer` |
| why investigators | `why_investigator` |
| how explainer | `how_explainer` |
| why synthesizer | `why_synthesizer` |
| Jira Story planner | `jira_story_planner` |
| Jira Story plan reviewer | `jira_story_plan_reviewer` |
| recall history workers | `recall_history_worker` |
| no-comments Comment Sicko | `comment_sicko` |
| ss-simplify-code reuse and efficiency reviewers | `simplify_reviewer` |
| architect candidate pool | `architect_candidates` |
| interrogate Reviewer A | `interrogate_reviewer_a` |
| interrogate Reviewer B | `interrogate_reviewer_b` |
| arena default runners | `arena_runners` |
| arena cross-judge pool | `arena_cross_judges` |
| AC self-verification and report work | `ac_verification` |

AC self-verification's route covers verification, report preparation and GCS
upload.

For other workflows, preserve their required independence, model diversity and
fallback rules. An explicit user route takes precedence over defaults. A task
configuration may override defaults only where its workflow supports that input.
These are requested routes, not availability claims. Check host support before
launch; do not silently downgrade required work.

## Local code-review tiers

For ss-code-review, the orchestrator and `correctness-reviewer`,
`security-reviewer`, and `adversarial-reviewer` inherit the session model without
an override. Other personas and bundled local prompt assets use the platform's
balanced mid-tier model. In Claude Code this is the Sonnet class. In Codex,
request that tier only when the native dispatch primitive supports an explicit
model or custom-agent selector; otherwise inherit the session model.
Record the resolved selection for each reviewer and apply it on every dispatch.
Task wording alone cannot change the serving model.

## External review providers

The ss-code-review cross-model worker has a separate provider/intermediary
contract. Its executable defaults are maintained in the model/effort mapping in
[cross-model-adversarial-review.sh](../../ss-code-review/scripts/cross-model-adversarial-review.sh).
Use that mapping rather than the native-worker table above. The worker's
`route_model` and `route_effort` functions resolve requested provider settings;
existing checkout configuration and explicit user overrides retain precedence
under [Cross-model review](../../ss-code-review/references/cross-model-review.md).
Skills and references consult that mapping rather than duplicating its defaults.
This policy does not change permitted recipients or attest model independence.
