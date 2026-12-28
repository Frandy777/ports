# AGENTS.md

- Build with `./build.sh` and verify the UI in `build/Ports.app`. Keep the `-platform_version` linker flag.
- Use system materials and text styles. Reuse `Metrics` and `PanelControlStyle`. Avoid `glassEffect`, `.accessoryBar`, and hardcoded font sizes.
- Give icon buttons accessible names and hit targets of at least 20 × 20 pt. Keep the close button focusable by VoiceOver at all times. Respect Reduce Motion.
- Run read-only scans in the background without elevated privileges. Use only `lsof` and `ps` to inspect processes. Send only the final results to the main thread.
- To stop a server, send `SIGTERM` first and escalate to `SIGKILL` only if needed. Clean up associated wrapper and child processes.

## Conventional Commits

- Use `<type>(<scope>): <subject>` or `<type>: <subject>` when omitting the scope.
- Common types include `feat` (new feature), `fix` (bug fix), `refactor` (code restructuring), `style` (visual changes), `docs` (documentation), and `chore` (build, dependencies, or repository configuration).
- Use the scope to identify the affected area, such as `ui`, `scanner`, `detector`, `terminator`, `assets`, `build`, or `readme`.
- Write a short imperative subject in English. Start with a lowercase verb and omit the final period.
- Examples include `fix(scanner): ignore duplicate ports` and `docs: clarify build instructions`.
- Do not tag or publish a release for changes limited to documentation or repository configuration.
