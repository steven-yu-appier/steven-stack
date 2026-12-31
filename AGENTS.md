# Repository instructions

## Update the plugin version before pushing

Before you push plugin changes, bump the `version` field to the same new value
in each manifest. Bump the minor version and reset the patch to 0, for example
0.2.0 to 0.3.0.

- `plugin.json`
- `.codex-plugin/plugin.json`
- `.claude-plugin/plugin.json`

Commit the version bump with the plugin changes. Before you push, verify that
all three committed versions match.
