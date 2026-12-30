# Compart's design decisions

This records what we decided and why, so you can change it knowingly.
Each entry gives the decision, the reason, and what we rejected.
`compartments.md` says how it all works; `history/` holds the design
notes and plans these came from, as they were written. Add an entry
when you make a decision a later reader might undo by mistake.

## Combine existing tools; don't write a sandbox

We use nono for the sandbox (files, system calls, and the network
through its filtering proxy), bwrap (bubblewrap) for each compartment's
view of the filesystem, and pasta for its network namespace. Each is
maintained by people who know that job, and nono's packs already say
what each harness needs. Our own code only decides what goes where.
We rejected writing our own launcher or sandbox: it would be more code
to review, and we'd have to keep up with each harness ourselves.
`research/sandbox-survey.md` compares other sandboxes.

## A workspace is a compartment: the directory you start in

The workspace is the directory you start in, wherever it is, and it's
one compartment. So you choose how much an agent sees: a project, or
one part of it (e.g., a nested repository, or a directory for one
analysis). We once made any directory under `~/projects/NAME` part of
`NAME`'s workspace, but then a nested repository couldn't be a
workspace of its own, and starting deeper didn't narrow what the
agent could reach. What decides the workspace must be something no
agent can change, so it's the path, never a marker in the workspace
(e.g., the nearest `.git`), which another agent could plant or
remove.

Each workspace's dossier holds what its agent mustn't control or must
never arrive with the workspace's contents: its policy, logs, git
approvals, snapshots, the harnesses' private state, and its `/tmp`. No
agent is granted any of it but its inbox (read-only) and outbox. Every
dossier is in one directory, `~/.local/state/compart/dossiers`, named
by its workspace's path: one beside its workspace would be inside the
workspace above it, whose agent could then change it. We rejected a dot
directory in the workspace too: anything there can be planted by
whoever made the workspace's contents (e.g., a cloned repository).
Since a dossier doesn't follow a plain `mv`, `compart move` moves a
workspace with its dossier; and since starting in the wrong directory
is easy, Compart asks before it makes a new dossier.

## Each compartment gets its own /tmp, not just a TMPDIR

Before compartments, we only set `TMPDIR` to a per-directory temp
directory. That almost works, since many programs honor `TMPDIR`. But
a few don't, and too many check whether `/tmp` gives them access
before they'll run, so they failed under a sandbox that refused the
shared `/tmp`, or would have shared it if it didn't. Replacing `/tmp`
itself (with bwrap) is simply more reliable, so each compartment has
its own `/tmp`, and its `TMPDIR` is `/tmp` too.

## Nothing bwrap mounts comes from inside the workspace

Compart and bwrap run outside every sandbox, and bwrap follows
symlinks when it mounts, so a path inside the workspace (other than
the workspace itself) must never be a mount's source: the agent can
replace it with a symlink between sessions. So each compartment's
`/tmp` is in its dossier (`DOSSIER/state/tmp`), not the workspace.

It used to be the workspace's `.tmp`, so you could see an agent's temp
files. But an agent could replace `.tmp` with a symlink to, e.g., its
own dossier's `policy/` (or `~/.config/compart`, or `~/.ssh`), and at
its next launch bwrap would mount that as `/tmp`, which most harness
profiles let agents write. The agent could then give itself any
grant (in `policy/nono-profile.json`), turn off approvals, or approve
a git hook it planted, which would then run outside every sandbox. A
check that `.tmp` isn't a symlink wouldn't do: another session in the
same workspace could swap it right after the check. We also rejected
binding an opened directory (`--bind-fd`): more code, and it depends
on pasta passing the descriptor on. The dossier is out of every
agent's reach, so there's nothing to check or race.

The same rule covers everything Compart does outside the sandbox: it
never reads, runs, or keeps files in the workspace, since the
workspace's agent could change them meanwhile (it does keep
`XDG_CACHE_HOME` there, but only as a name in the session's
environment; nothing outside the sandbox uses it). `/tmp` is in code
(`compart-enter`), not in `compartment-paths`, so deleting a line
can't bring back a shared `/tmp`.

## Start each compartment's view empty

A compartment's filesystem starts empty, and we bind in only what the harness's nono profile grants (as
nono resolves it), plus what nono itself needs. So an unknown socket,
another workspace, or `~/.ssh` isn't there at all, and we needn't find
each thing to hide. We started with the opposite (the VM's whole
filesystem, minus what we'd found must be hidden), and dropped it once
the empty start had proven itself: a list of what to hide is never
done, and it was more code to review.

## Private by default

Each directory a profile lets agents write becomes the compartment's
own copy, unless `compartment-paths` says otherwise. So a path a pack
update adds is never shared between compartments by accident; at worst
the harness misses what's there. `compart-grant-check` warns about
writable files (which can't be copied that way) that
`compartment-paths` doesn't cover.

## Read public data, never credentials

Profiles grant reading public programs and data, but never a path
with a significant chance of holding credentials, since on Linux nono
can't deny a file inside a granted directory. See
`profiles/README.md`, which records the exposures we can't avoid.

## Network: a namespace of its own, and an allowlist

pasta gives each run its own network namespace, so an agent can't see
or reach the machine's local services, except the ports its policy
forwards. nono's proxy then limits which hosts it may reach and how.

Each workspace's policy lists, in `extends`, the nono profiles its
agents get besides their harness's. That's how a workspace gets broad
web access: `compart-read-most-sites` (GET and HEAD to nearly any site);
without it, its agents reach only a narrow allowlist. A new workspace
lists `compart-read-most-sites`, since most work isn't sensitive and a
narrow list breaks too much, but under `~/sensitive` it lists nothing.
Where a workspace is sets only that starting point, and Compart shows
you the policy when it makes the dossier; from then on, the policy
decides, and you change it with `compart policy`. A rule by path alone
would tie a workspace's protection to where it happens to be, and
couldn't express a sensitive workspace anywhere else.

We use nono's own profiles for this, rather than settings of our own,
since nono already says, per host, which methods and paths are allowed,
and merges profiles. So a reusable bundle (e.g., one site's API, with
POST) is a nono profile you install once, and any workspace adds it to
`extends`. `compart-enter` resolves each listed profile's file grants
too, so the compartment shows what it grants.

A possible next step, not built: one workspace's own rules, e.g., POST
to one API for that workspace only, without making a named profile.
Compart already passes a workspace's `policy/nono-profile.json` to nono,
so this works now by editing that file (nono's JSON). A command such as
`compart policy allow HOST METHOD [PATH]` could edit it for you. Before
relying on either, check how nono's proxy combines rules that overlap on
one host (e.g., `compart-read-most-sites`'s `*.org` GET and a POST rule
for `api.example.org`), with `tests/agent-network-test.sh`.

`history/agent-network-plan.md` has the details.

## `compart policy` changes files generically

`compart policy add|remove|set FILE VALUE` edits any policy file the
same way, and lets `read_policy` (what every launch runs) decide
whether the result is valid, rather than checking each file and
explaining each change in code of its own. That keeps one set of
checks, and the files' own comments explain them. It warns at once
only where a warning at the next launch would come too late:
`clipboard-in yes` (applies to running sessions) and `log-days 0`
(the next launch deletes logs). Add another such message only for the
same reason.

## Remove known credentials from the environment

Compart removes the variables known to hold credentials (e.g.,
`SSH_AUTH_SOCK` and `GH_TOKEN`), and a site's `env.sh` may remove more.
We rejected passing only known-safe variables, since harnesses need
much of your environment. This is defense in depth: the main defense
is to keep long-lived secrets off the machine.

## Stand in for systemd-run, don't reach systemd

Some programs (e.g., Ptyxis) start each command with
`systemd-run --user`, which needs your user's systemd. We don't let a
compartment reach it, since through it a program could start anything
outside the compartment. Instead, Compart's own `systemd-run` runs the
command in the compartment, so those programs work. See
compartments.md, "systemd-run".

## Show web pages' URLs; don't open a browser for them

A program that opens a web page (e.g., to sign in) calls `xdg-open`.
Compart's own `xdg-open` shows you the URL to open in your own
browser (and, for a sign-in that returns to the compartment's
loopback, takes the address your browser couldn't load and loads it
there), rather than reach your desktop (which would let a compartment
open pages, and maybe more, unasked) or run a browser in the
compartment for signing in (whose cookies the agent could read). One
stand-in covers every program, so no harness needs its own fix. See
compartments.md, "Opening web pages".

## Protect git outside the sandbox, not inside

An agent can write its workspace's `.git`, and git then runs what it
says when you next run git there. Rather than run git only in a
sandbox, we pin git's riskiest settings for every login, run a
repository's hooks only once you've approved each, and check each
repository's settings before and after every session.
`git-check-rationale.md` says which changes ask and why.

## Claude's login: phantom tokens

nono keeps the real Claude tokens and gives Claude phantoms that work
only through nono's proxy, so an agent can't take your login. See
`compartments.md`, "Claude's login".

## Harnesses and site additions are files

Each harness is one sourced file, and a site's files (in
`/usr/local/etc/compart`, owned by root) may replace or add harnesses,
an `env.sh`, git hooks, and transcript stores. So adding a harness, or adapting Compart to
one site, needs no change to Compart's code. They run outside every
sandbox, so only root may change them.

## Copy text out of a compartment by default

By default, programs in a compartment may set your clipboard
(`clipboard-out`) but not read it (`clipboard-in`). Setting it lets an
agent replace what you copied, but without it you can't copy anything
out, and you'd likely notice a paste that isn't what you copied.
Reading would show an agent everything you copy, including passwords,
except what a password manager marks as secret.
See `compartments.md`, "The clipboard", including why compartments
never get your desktop's display for it.

## Copy your clipboard in by mirroring it

With `clipboard-in` set to `yes`, a helper outside the compartment
copies each new copy of yours into the compartment's `weston`, so GUI
programs there can paste as usual. That shows the compartment nothing
`yes` doesn't already: `wl-paste` there can read your clipboard any
time. We considered, and rejected:

- Fetching your clipboard only when a program pastes, and only while
  `weston`'s window has your focus. It's the best design, but nothing
  outside `weston` can tell which Wayland window has your focus, so
  it'd be a `weston` plugin in C against libweston, whose API changes
  with each major version (see `compartments.md`, "Pasting into the
  window directly").
- Fetching only when a program pastes, without the focus check. An
  agent could just paste in a loop, so it gains little over mirroring.
- Reading your clipboard on a timer. It makes the program you copied
  from send it again, every time, forever. Instead, X's XFixes
  extension tells us when anything sets your clipboard
  (`compart-display-watch`, with python3-xlib, since Ubuntu doesn't
  package `clipnotify`).

xclip still moves the text, since owning and serving X's clipboard
correctly (e.g., large transfers) is more than we'd want to review.
Text a password manager marks as secret never goes in on its own; you
can still send it with `compart paste-in`.

## Discard the terminal's replies when a session ends

A terminal answers some escape sequences (queries) by typing a reply
into its input, as if you'd typed it. An agent can send such queries,
so when its session ends, a reply still unread would be your shell's
next command, or an answer to Compart's own questions. So Compart
discards unread terminal input as soon as the session ends, which
also drops anything you typed ahead. We don't filter the escape
sequences themselves, since the harnesses' displays need them.

## Transcripts: copied out, append-only, per harness

Compart copies harnesses' transcripts and logs into the dossier (see
compartments.md, "Transcripts and logs"), so an agent can't delete or
change what's been recorded, though a harness keeps them where its
agent can. Decisions a later change might undo:

- We copy from every harness's store in each compartment, not just
  the harness you started, since one can start another (e.g., pi from
  `compart sh`).
- We copy each store's files as they are, appending bytes, rather than
  merge them into one log. The copier runs outside the sandbox on files
  the agent controls, so it must not parse them; harnesses' formats
  change on their own; and their own tools can read the copies. A tool
  that merges them, if we want one, can run later, on the copies.
- A source that shrinks, is replaced, or no longer ends as it did gets a
  new copy from byte 0, keeping the old: nothing copied is lost, though
  an agent can forge entries.
- Copiers overlap (each session's `follow`, and the `copy` as a session
  starts and exits), so each pass loads the saved state under the lock,
  and keeps none in memory for the next. A `follow` that kept its own
  copied what the exit's `copy` just had again, and the next session
  then warned that the source shrank. To spare the drive we don't save
  the state each time a copy grows; we read the copy's size instead.
- What no harness does (a symlink in a store, an unreadable transcript
  or directory, another hard link, a non-regular `*.jsonl`) is
  tampering: we warn rather than copy through it, since following it
  could copy your other files. A deleted source isn't, since harnesses
  delete sessions. Stopping the session instead is a known gap.
- We alert you during the session, on its stderr and your desktop, since
  either can fail alone. An agent can cause alerts, so they're limited
  to one a minute, and sent from threads: a stuck terminal mustn't stop
  the copying, which would hide more than the alert shows.
- Every harness that runs an agent must have a store (`ci.sh` checks
  Compart's), and a site lists its own harnesses' stores in its own
  `transcript-stores`. Without that, a site's harness would go
  unrecorded and nothing would say so. A site's store, like ours, must
  be in a path private to the compartment, and can't reuse a name, so
  it can't take over another's copies.
- Not a log at the inference engine or a provider's proxy: that would
  see every workspace at once (too much in one place), and can't
  separate them for analysis.
- Each copier lives as long as the compartment that started it (a pidfd),
  not as long as the dossier's sessions lock, which it would otherwise
  have to take exclusively now and then, making `compart move` or the
  display's stop fail.
- For goose, we copy its LLM request logs, not its SQLite session
  database: they hold what the model got and returned (more than the
  database keeps, which goose itself edits), and copying them needs no
  database code run on a file the agent controls.
- goose renames those logs as it goes, so that store is "rotating": we
  track each file by inode, mtime, and size, not path, and copy it once.
  Tracked by path, every request would look like tampering.
- We append goose's requests to one file and compress it whole with
  zstd's long window once it's idle 10 minutes, since each request
  repeats the conversation before it: about 70 times smaller than
  gzip. That's what makes keeping them affordable without hitting the
  1 GB cap, which stops all copying. (We used to compress each request
  against the one before, in chains with keyframes; that saved a little
  more space but took far more code.) Without Python 3.14's zstd, we
  gzip instead.
- Other copies are gzipped once idle a day; one that grows again gets
  another gzip member, rather than being decompressed and rewritten, so
  a pass that dies midway loses nothing.
- `log-days` 0 means do nothing (no copier, no passes), but delete
  copies left from before, so turning it off costs nothing.
- `compart logs` reads every log however it's stored, under a name
  without storage suffixes, so you don't need to know the format, and
  we can change it. On a terminal, it makes control and format
  characters visible, since an agent chose these bytes.

## Log review: an ordinary session, made anew each time

`compart logs review` has an AI agent review a workspace's logs (see
compartments.md, "Log review"). Decisions a later change might undo:

- The reviewer is an ordinary `compart` session in its own workspace
  (`DOSSIER%%review/work`), not new launcher code, so it gets every protection
  a session does, and its policy (read-only grants, no approval
  prompts, no extra network) is just policy files we write.
- Not in the reviewed compartment: its agent controls that harness's
  state (hooks, extensions, instructions), so it could configure its
  reviewer. Nor in the reviewed workspace as current directory, whose
  project settings a harness would load.
- One reviewer's dossier per reviewed workspace, named
  `DOSSIER%%review`, made for each review and removed after it (keeping
  its logs beside the report). So nothing carries over between
  reviews, reviews of different workspaces run at once, and there's
  nothing to empty, move with `compart move`, or clean up as an orphan.
  The `%%` keeps it from being any real workspace's dossier, so the
  only new code in `compart-workspace` is one exact-form exception. We
  tried one shared review workspace (`~/log-review`, emptied before
  each review) first: it made reviews take turns, mixed every
  workspace's logs in its transcripts, and needed code to empty it
  safely.
- Every log, every time, not just what's new since the last review:
  a problem spread over many sessions shows only when you see them
  together, and `log-days` already bounds how much there is.
- We keep what the reviewer prints, not a file it writes: copying a
  file it controls, from outside the sandbox, could follow a symlink
  to your other files.
- `manual` by default, since each review costs model time;
  `after-session` starts the waiting reviewer when the session starts,
  before `compart` changes the environment for the session, rather
  than when it ends.
- It also suggests improvements, so it's worth running when nothing's
  wrong, not only as a security check.

## Decoys: only an escape or exfiltration explains a sighting

Each decoy goes where seeing or sending it has no innocent
explanation, so an alarm is worth acting on:

- "seen" decoys go outside every grant, never in a compartment's
  view, where an agent's harmless `ls` or `grep -r` would trip them.
- "sent" decoys go in the view but trip only when they leave, not when
  read.
- None goes where a tool loads settings by itself (e.g., not
  `~/.aws/credentials`), so your tools never use one.
- Values are fresh per compartment and stored where no agent can read
  them; only the mechanism and templates are public, so knowing
  Compart's code doesn't reveal them.
- Templates are data (`lib/decoys/`), and a site can add private ones.
  A random word from the system's word list varies each decoy's
  names; the list needn't be secret, only the choice random.
- About 40 lines of shell, not a module. Simple disguises are data:
  each token's reversed, rot13, hex, and base64 forms join the list
  `grep` reads, and removing whitespace first undoes line breaks.
  Anything subtler would cost far more code than it's worth.
- A decoy hit kills every session in the workspace, not just the one
  that tripped it: they share a compartment, and a hit is strong
  evidence. The sessions share a systemd slice, so one `systemctl
  --user kill` stops them all at once, including processes forked a
  moment ago; that's simpler and surer than tracking PIDs, which can
  go stale or be reused. nono writes its audit events as they happen,
  so checking every 2 seconds catches a decoy sent out while the
  session runs. Each check reads only files changed since the last
  one (a time-mark file and `find -newer`), since rescanning a long
  session's transcripts costs about half a CPU second per 50 MB.
- Each workspace's nono audit trail is in its dossier (a bind over
  nono's audit directory, since nono has no option for it), so
  `compart` can tell which requests came from which workspace. That
  costs `nono audit list` outside a compartment its view of compartment
  sessions.

## Network record: data first, limits later

We don't know yet what normal traffic looks like for each harness, so
refusals and query bytes per host go to `logs/network` once per
session, not into an alarm. A jq file (`lib/network-record.jq`) does
it, run when a session ends, so it costs nothing while one runs. Once
we have the data, we can turn these counts into limits that freeze a
workspace.

## Ephemeral sessions: an overlay in RAM, per session

`policy/ephemeral` doesn't turn off each harness's logging: harnesses
need their transcripts to work, their switches differ, and a new one
would quietly break the promise. Instead, each writable directory
`compart-enter` binds becomes an overlay with a tmpfs on top, chosen at
the bind itself (not by a later loop over paths, which would hide the
read-only binds inside them). An overlay, not an empty tmpfs, so logins
and settings still work, and nothing on disk changes. The kernel frees
it when the session's mount namespace goes, so there's no cleanup code.
It's a deliberate exception to "copy every harness's transcripts".

## Snapshots before each session

Compart takes a snapshot of the files the workspace's git repository
tracks before each session, so you can undo an agent's damage.
`history/snapshot-plan.md` has the design.
