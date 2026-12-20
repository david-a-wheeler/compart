Compart's harnesses

Each file here is one harness: `compart NAME` runs the file NAME. A
file of the same name in your site's harnesses/ directory
(COMPART_SITE_DIR, by default /usr/local/etc/compart) replaces it, and
a new name there adds a harness. A name is lowercase letters, digits,
and "-". Since Compart runs these files outside every sandbox, keep
them where only root can write (as install.sh does).

Compart sources the file (it's POSIX sh) after it has checked the
workspace and taken a snapshot. The file:

- First sets $profile, the harness's nono profile, and then, unless
  $harness_mode is "run", returns at once (`compart check` reads every
  harness's profile that way, so it must do nothing else first).
- May check and set up what the harness needs, outside the sandbox,
  e.g., refuse a credential file that agents could read.
- Sets "$@" to its own nono options, then "--", then the command to
  run, from the harness's arguments (the "$@" it starts with).
- May set $forward to VM ports (space-separated) that the compartment
  may reach (see `compart-enter`'s --forward-port).
- May set $log_output to true, so the command's output (standard output
  and error) goes to the dossier's logs/HARNESS.log, not your terminal;
  e.g., a GUI program's, whose messages are noise there.
- If $yolo is true (the workspace's policy/approvals says "none"),
  turns off the harness's own approval prompts, if it has any.

The profile is a nono profile: a JSON file nono reads from
~/.config/nono/profiles, which this repository's install.sh installs
there from profiles/ (see ../profiles/README.md for what each grants).
A harness of your own usually needs a profile of its own too: start
from the closest file there (a profile extends a nono pack, and adds
only what that harness alone needs), and install it into
~/.config/nono/profiles yourself. Compart doesn't check that a profile
exists; nono fails at launch if it's missing. Compart's shared profile
(`compart.json`) is separate: Compart adds it to every launch, so you
don't name it.

It can use Compart's die MESSAGE (stop with MESSAGE), state_path PATH
(where the compartment's private copy of PATH is; see
compartment-paths), $dossier (the workspace's dossier), $harness
(the name it was run as), and $lib (Compart's lib directory, e.g., for
a file of its own there). Name its own variables with a prefix of its
own, so it can't change Compart's. Put what every compartment shares
in Compart's lib/compartment-paths, and what's private there too.

A harness that runs an AI agent must have its transcripts copied. If
it keeps them where Compart doesn't already look (see
lib/transcript-stores), list them in your site's transcript-stores.

Your site's env.sh, if any, runs (sourced) after Compart has removed
the usual credentials from the environment (e.g., SSH_AUTH_SOCK and
GH_TOKEN), just before the session starts. It may export variables
every session gets, and unset more, e.g., your own secrets.
