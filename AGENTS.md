# AGENTS.md

Notes for AI coding agents working on Compart. `README.md` says what
it is; `design.md` says why it's built as it is (read the entry for
anything you'd change); `compartments.md` (long) says how it works.

- Compart is an early prototype for now, though it's meant for others
  to use eventually: commit to `main`, not a branch, unless the human
  asks for one.
- Don't push. The human decides what's ready to share.
- Run `./ci.sh` after every change. Add a new script to its `SCRIPTS`.
- Keep the security code (`bin/` and `lib/`) small and clear, since a
  human reviews it: if a change there is complicated, look for a
  simpler design first. Prefer data (e.g., `lib/compartment-paths`, or
  a profile entry) over code.
- Nothing here may depend on one site's setup; a site adds its own
  through its site directory (see `harnesses/README.md`). `ci.sh` checks
  for the obvious cases.
- Every harness that runs an AI agent must have its transcripts (what
  the agent did, said, and thought) copied out of the compartment: add
  its stores to `lib/transcript-stores` (`ci.sh` checks there's one;
  a site's harness uses the site's `transcript-stores`),
  and confirm with a real session that the copies appear without
  warnings.
- Record a decision a later reader might undo by mistake in
  `design.md`.
- Shell scripts are POSIX `sh`; awk programs are POSIX awk.
- Mark code that only moves an older setup to a newer one (e.g., a
  renamed setting or file) with a `TRANSITION(YYYY-MM-DD):` comment,
  dated when you add it, so we can find and remove it later
  (`grep -rn 'TRANSITION('`).
- Name a harness's graphical app HARNESS-gui, whatever its project
  calls it ("Desktop", "app", ...), so you can guess the command; say
  the project's own name in its comment.
- Code that runs outside the sandbox must never run, keep, or mount
  files from a workspace, since its agent could change them meanwhile;
  only `compart-git-check` and `compart-snapshot` read them, without
  running anything or following symlinks (see `ASSURANCE_CASE.md`).
