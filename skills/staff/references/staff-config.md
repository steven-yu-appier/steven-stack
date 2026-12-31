# Staff config

Read task-relevant settings from `~/.config/steven-stack/staff-config.toml` and pass them to workers. Use the [template](staff-config.example.toml) for setup. Explicit task instructions override defaults.

- **Git.** Set `git.name` and `git.email` per commit with `git -c user.name=… -c user.email=… commit`. Verify the author and `git.final_trailer`.
- **GitHub and Jira.** Match the authenticated identity to `github.user` or `jira.user` on the target host. Use that same account as the default assignee for new PRs or engineering Tasks. Resolve Jira names to unique accounts. Preserve assignments on updates.
- **Jira team.** Assign or mention a contact only when requested. Use task context to select among role members.
- **Ticket defaults.** Apply the label and sprint at creation when project and team both match. Resolve the sprint's current ID. **wassup** also reads `sprint` as the grooming sprint on its board.

Credentials stay with the CLI or connector. A missing setting blocks only operations that need it. Models are the exception below.

## Models

Each skill names the `models.<key>` setting that its delegated workers use. Read
the key before each launch, because the owner can change it at any time. A key
holds one route, or a list of routes for a pool. A route has `agent` (`codex` or
`claude`), `model` (the model ID) and `effort` (the reasoning effort). The
workflow that names a pool decides how many of its routes run. Launch the route
through [Subagent routing](subagent-routing.md).

A missing key does not block work. Use the same key in the template and say that
the default applied. A route that the user names overrides the config.

`models.cross_model_review` has a different shape. Its keys are the peer routes
of ss-code-review's cross-model reviewer, and its script reads them directly.
