# Compartments

Every agent you start with `compart` (e.g., `compart claude` or
`compart pi`) runs in its workspace's *compartment*. A compartment keeps one
project's agent from reading, changing, or reaching what belongs to
another project's agent, or to the machine itself. This file explains
what a compartment gives you, how to use it (including each workspace's
*dossier*), how it's built, what's in the repository, and what install
changes on your machine. We say "the VM" for the machine
Compart runs on, since we run it in a virtual machine, which is the
next boundary (see "What a compartment does not protect against"); see
`README.md` for how to install it.

## What install changes

Compart protects you only if some settings apply everywhere, not just
in compartments, so install changes more than Compart's own files.
Read this before you install:

- **Compart's files**, in `/usr/local/lib/compart`, owned by root,
  since no agent may change the code that confines it, with its
  commands linked from `/usr/local/bin`. This part is for every user.
- **Compart's nono profiles**, in `~/.config/nono/profiles`, beside
  yours. Compart's shared profile is named `compart`, not nono's
  `default`, and Compart adds it to every launch it runs, so your own
  `default` (if you have one) and your direct nono use are untouched
  (see `profiles/README.md`).
- **git's global `core.hooksPath`**, pointing at Compart's hooks, so a
  hook an agent plants in a repository's `.git/hooks` can't run when
  you commit. That also stops every repository's own hooks (e.g.,
  pre-commit's, husky's, or git-lfs's) until you approve each, by its
  hash; git tells you how when it skips one. If you already set
  `core.hooksPath`, install leaves it and warns you, and you don't get
  this protection.
- **git's safety settings**, in
  `~/.config/environment.d/50-compart-git-safety.conf`, for every
  login: they keep a repository's `.git/config` from naming commands
  git runs for you (e.g., `core.fsmonitor`). They hold your own
  settings for those keys as they were when you installed, so re-run
  install after you change them (e.g., your editor or credential
  helper).

See "Git runs commands from local files", below, for why git needs
this.

## What a compartment can and can't do

A workspace is the directory you start in, with its dossier in
`~/.local/state/compart/dossiers` (see "Where dossiers live");
`compart dossier` prints it.

An agent in a compartment **can**:

- Read and write its own workspace (the directory it started in and
  below, as the harness's nono profile grants).
- Read the files you put in the dossier's `inbox/`, and read and
  write files for you in its `outbox/`.
- Keep its own harness state: its own `/tmp`, `~/.claude` (transcripts,
  history, todos, its config file), `~/.cache`, Claude's sockets, and
  pi's agent directory (its sessions and trust decisions). These persist between runs in the same compartment.
- Read your shared harness setup (e.g., `~/.agents`, including the
  global instructions `~/.agents/AGENTS.md`, and `~/.claude/CLAUDE.md`,
  `settings.json`, skills, and plugins, and pi's setup in `~/.pi`), so it
  applies everywhere.
- Reach the web through nono's proxy, as the network policy allows: with
  `compart-read-most-sites` in the workspace's `extends` policy, GET and
  HEAD to nearly any site (the shared profile refuses a set of known
  exfiltration sinks; see `profiles/README.md`) plus the harness's own
  hosts (e.g., Claude's API); narrow, only the narrow allowlist.
- Reach sites by name: nono's proxy looks them up, through the VM's
  resolver, but only names the network policy allows (it checks before
  looking one up).
- Run its own servers and tests on its own loopback: on any port the
  kernel picks for it (port 0, e.g., chromedriver's), on ports you list
  in the dossier's `policy/local-ports`, or on ports you list in
  `policy/expose-ports` to let you reach them from the VM.
- Reach a VM port its harness needs (e.g., a local AI engine's), or
  that you list in `policy/forward-ports` (see
  "Workspace policy"), and only those.
- Show GUI programs (Wayland only) in its own window on your desktop,
  titled with the compartment's name, when you start it from a
  terminal on that desktop (see "GUI programs").

An agent in a compartment **can't**:

- Read or change another compartment's state, `/tmp`, or workspace.
- Open another terminal (yours or another agent's): it has its own
  `/dev`, with only its own ptys, and its own `/dev/shm` (where,
  e.g., Python's `multiprocessing` makes its semaphores).
- Read or change its own dossier, except `inbox/` (read only) and
  `outbox/`. So it can't change its own policy or erase its own log.
- Change your shared harness setup (it's read-only inside), even when a
  harness's pack grants it write access (e.g., `nolabs-ai/goose` grants
  `~/.agents` read-write), or write nono's profile drafts.
- Read the rest of your home directory, beyond what the nono profiles
  grant.
- Reach your desktop session: its clipboard, other windows, input, or
  screen. Its GUI programs show only inside its own `weston` window.
- See or reach the VM's local services (e.g., sshd, or other agents'
  servers), except those you list in `policy/forward-ports`. It has
  its own loopback, and `/proc/self/net` lists only its own sockets.
- See the VM's other processes: it has its own PID namespace.
- Use abstract Unix sockets at all: nono's socket mediation denies
  them (each compartment's network namespace already kept them apart).
- Connect to the VM's service sockets in `/run` (e.g., Docker's, the
  session bus, systemd's, and your SSH and GPG agents): it has its own
  empty `/run`, with only the sockets `compartment-paths` lists (e.g.,
  speech-dispatcher).
- See other workspaces, or other dossiers: they aren't in its view at
  all, which has only its own workspace, and its dossier's `inbox/`,
  `outbox/`, and `logs/` (for nono, which grants the agent none of
  `logs/`).
- Read or leave kernel keys for another compartment: it has its own
  session keyring, and its `/proc/keys` is empty.
- Use a fixed loopback port below 32768 or above 60999 that you
  haven't listed in `local-ports` (see "Ports").
- Accept connections from outside, except on ports you list in
  `policy/expose-ports`: those you (and other VM processes outside a
  compartment) can reach at `127.0.0.1:PORT` on the VM.
- Create a UDP socket (so it can't do its own DNS lookups), or open a
  TCP connection anywhere except nono's proxy and its opened ports.
- Reach a site, or use an HTTP method, the network policy doesn't
  allow.
- Use your credentials, as far as `compart` knows them: it removes the
  usual ones from the environment (e.g., `SSH_AUTH_SOCK` and
  `GH_TOKEN`), and your site's `env.sh` can remove more (see
  `harnesses/README.md`). Better yet, keep long-lived secrets off the
  machine.

What a compartment does **not** protect against:

- Two runs in the *same* compartment share its files (workspace,
  state, `/tmp`). They don't share a network: each run gets a fresh
  network namespace, so they can't talk over loopback.
- Everything runs as you, on one kernel. A kernel bug that breaks out
  of namespaces or Land&#108;ock breaks out of the compartment; the VM is
  the next boundary.
- Claude's credentials are shared on purpose
  (`CLAUDE_SECURESTORAGE_CONFIG_DIR`), so one login works everywhere.
  They're only nono's phantom tokens, though (see "Claude's login"),
  so an agent can use your login through nono's proxy while it runs,
  but can't take it elsewhere.
- Broad GET to the web is a way to send data out (e.g., in a URL's query
  string). That's each workspace's policy choice: set its `extends`
  without `compart-read-most-sites` when that matters (see "Workspace
  policy").
- An agent's own servers on fixed ports below 32768 (e.g., Rails's
  3000) need those ports listed in `local-ports` (see "Ports").
- Git runs commands named in a repository's local files, so an agent
  can make git run its code outside the compartment, the next time
  *you* run git in its workspace. See "Git runs commands from local
  files".

### Git runs commands from local files

An agent can write its workspace's `.git`, on purpose, so it can
commit. (It can't push: the network policy refuses it.) But git runs
commands named in `.git/config` (e.g., `core.fsmonitor`, `core.pager`,
or a `filter.NAME.smudge` that a `.gitattributes` line selects) and in
`.git/hooks`. So an agent could plant a command there that runs,
unsandboxed, the next time you run git in that workspace, or your shell
prompt does. git's own documentation (git(1), "SECURITY") says it isn't
safe to run git in a `.git` directory from an untrusted source, and
that's what this is.

We can't stop the agent writing `.git`, so `install.sh` makes your git
ignore the riskiest parts of a repository's own config and hooks. This
is cheap insurance against surprise commands, not a boundary:

- **Pinned settings.** git reads command-scope settings
  (`GIT_CONFIG_COUNT`, `GIT_CONFIG_KEY_n`, and `GIT_CONFIG_VALUE_n`)
  after a repository's config, so they win, and a few environment
  variables beat the matching key. `make-git-safety-env` writes them to
  `~/.config/environment.d/50-compart-git-safety.conf`, which your
  desktop session reads, and `~/.profile` reads it too (for ssh and
  console logins). They pin `core.hooksPath`, `core.fsmonitor`,
  `protocol.ext.allow` (an `ext::` remote runs a command),
  `gpg.program` and its relatives, the pager, the editors,
  `GIT_SSH_COMMAND`, `GIT_ASKPASS`, and your credential helpers. The
  last matters most: git hands every helper your password on "store",
  so a planted one would get your GitHub token when you push. The pins
  reset the list and add back yours. The values come from your own
  config when `install.sh` runs, so re-run it after you change them;
  they take effect at your next login. They reach agents too, which is
  harmless: an agent can change its own environment anyway.
- **Approved hooks.** `git-hook-passthrough` (which your global
  `core.hooksPath` runs for every hook name) runs a repository's own
  hook only if its path and SHA-256 hash are a line in
  `~/.config/compart/approved-git-hooks`, in `sha256sum`'s format. When
  it skips one, it prints the command to approve it. No nono profile
  grants that file, so an agent can't approve its own hook, and a
  changed hook needs a new approval. Approving a framework's hook (e.g.,
  pre-commit's or git-lfs's) trusts its config files too, which the
  agent can change (e.g., `.pre-commit-config.yaml`). There's also a
  brief window between the check and the run.

- **Approved repository settings.** Pins can't cover keys whose names
  a repository picks, so `compart` runs `compart-git-check` before
  each session and again when it ends. It records, for each `.git`
  (directory or file) anywhere in the workspace, where git keeps the
  repository (so a planted `.git` file or `.git/commondir` shows), its
  local and worktree config as git reads it (`git config --list
  --show-scope --includes`, so included files count), and each hook's
  hash. Reading these runs nothing from the repository. It compares
  that with what you approved, in the dossier's `git/approved`, which
  no agent can reach. If an added line is risky (marked "ask" in
  `git-config-risks`: it can run a program without your spelling it
  out, or change where a plain `git push` goes), it shows that line
  and what it can do (e.g., "a filter driver: runs a command
  when..."), and asks you to approve. A push destination asks only in
  a repository that had one before; a new clone's, and a removed one,
  are just shown. It records any other change
  without a word, since you can't act on it. `git-check-rationale.md` says why each kind is in or out. If
  you don't approve, `compart` won't start a session, and after one it
  warns you not to run git there. So a risky change can't go unnoticed
  for long. The first run for a workspace records what's
  there without asking. So you aren't buried in harmless changes,
  it skips the boilerplate `git init` and `git clone` write (e.g.,
  `core.filemode`), and instead of the keys that pick where a push goes
  (`branch.*`, `remote.pushdefault`, and `remote.NAME.url`, `pushurl`,
  and `fetch`), it records where a plain `git push` sends each branch.
  So adding a remote shows nothing, but pointing a branch (or `origin`)
  somewhere new does. Run `compart check` in a workspace
  before you run git there after a session you didn't watch, since
  another session may still be running. It runs the same checks as a
  launch (the dossier, its port lists, and this one), and also warns
  if git's pins aren't in your environment (log in again after
  `install.sh`) or a dossier's workspace is gone, and starts nothing.
  `compart` runs the same checks when a session ends, and reminds you
  that you can run them any time.

What's still open, so check these before you run git after a session
you didn't watch:

- Changes you approve without reading. The check can only show you.
- A repository git finds without a `.git` (e.g., a bare one, if you
  run git inside it).
- Files that tools beside git read from the work tree (e.g., git-lfs's
  `.lfsconfig`, which can set where LFS pushes go).
- Programs that don't get your login environment (e.g., cron), which
  miss the pins.
- Anything else that runs from the workspace (e.g., `Makefile`,
  `ci.sh`, `package.json` scripts, or `.envrc`).

E.g., `git config --local --list`, `git remote -v`, `ls .git/hooks`,
`ls .git/commondir`, and `find . -name .git` (for a repository the
agent created below the workspace).

We tried and rejected these:

- **Read-only `.git/config` and `.git/hooks`** (bwrap binds, with `.git`
  bound onto itself so it can't be swapped). git honors a
  `.git/commondir` file in any repository, not only in worktrees, and
  then reads config and hooks from the directory it names. I tested
  that: planting one made `git config user.name` return the planted
  repository's value. A bind can't stop a file being created, and a
  placeholder at that name makes git refuse to run. It also wouldn't
  cover a repository the agent creates below the workspace. (The pins
  above don't care where config comes from, so `commondir` doesn't
  defeat them.)
- **nono:** Land&#108;ock is allow-only, so nono can't make part of a
  writable workspace read-only on Linux; it refuses to start instead.
- **A read-only `.git`:** that works, but then the agent can't commit.
- **`~/.gitconfig`:** a repository's config overrides it. git honors
  only a few keys (e.g., `safe.directory`) solely from your own config.

## Running your own commands in a compartment

An agent's workspace holds code it wrote, and running that code (e.g.,
`make`, `npm test`, or a script) outside a compartment gives it your
full access. So run it in the compartment instead:

```sh
compart sh make test     # or any command; with none, your $SHELL
```

`run` and `exec` are synonyms for `sh`, so `compart run make test`
works too.

It runs under the same shared policy as any harness. Its exit status
is the command's, and its standard output is the command's alone
(`compart`'s own messages go to standard error), so you can use it in
scripts, e.g., `compart sh make test && git commit`.

To tell a compartment's shell from your own, look at the hostname: in
a compartment it's `c-` and at most 8 characters of the workspace's
name (e.g., `c-myproj` for `~/projects/myproj`), so a prompt that
shows the host (`\h`, as Ubuntu's does) shows it, from any harness.
A prompt you write yourself can also test `COMPART_KEY`,
e.g., `PS1='${COMPART_KEY:+[c] }'"$PS1"` in your `~/.bashrc`.

## Workspaces and their dossiers

### Choosing the workspace

`compart-workspace` decides a directory's workspace, so every script
computes it the same way: it's the directory itself (its real path).
So `~/projects/foo` and `~/projects/foo/bar` are separate workspaces,
with separate compartments: start where you want the agent to work.
`~/projects/foo`'s agent can still change everything in
`~/projects/foo/bar`, since that's part of its workspace. Started in a
directory with no `.git` of its own, the agent has no git repository;
if a directory above has one, Compart says so when it makes the
workspace, since the agent can't see it.

Its compartment's key is the path, without the first `/`, with each
`/` as `%` (e.g., `home%you%projects%foo`).

### Where an agent may not start

Everything runs as you, so the sandbox's grants are the only thing
keeping an agent away from data, and an agent gets its whole workspace.
Starting in `~` or `~/projects` would quietly grant every workspace
(and, in `~`, every dossier). So `compart-workspace` refuses (and so `compart`
refuses, before anything else):

- A workspace matching a pattern in `workspace-forbidden` (data:
  shell `case` patterns, one per line). It lists `~/projects` and
  `~/sensitive` themselves, `~/.*` (e.g., `~/.ssh`, `~/.config`, and
  the dossiers), and `/tmp`, `/var/tmp`,
  `/dev/shm`, and everything in them, where another user could plant
  files before you.
- `~` and every directory above it (in code; it's not one pattern).
- A path with a `%` (in code), since its key could then be another
  path's. The one exception is a log reviewer's workspace,
  `DOSSIER%%review/work` (see "Log review"), which only
  `compart-log-review` makes. A real workspace's key can't have `%%`,
  since its path would need a `//` inside, and a leading `//` (which
  some shells keep) counts as `/`.

`compart-workspace prepare` also refuses a workspace you can't write,
and a dossier that isn't a directory you own (e.g., a symlink).
Before it creates a dossier, it asks on the terminal (`make DIR a
workspace, ...? [y/N]`), in case you started in the wrong place, e.g.,
a subdirectory, or `~/Downloads`. Anything but yes
refuses, and so does having no terminal (e.g., a script); `prepare
--yes` skips the question.

### The dossier

Each workspace gets a dossier directory, mode 700 (see "Where dossiers
live"), for data that's *about* the workspace and mustn't be under its agent's
control: what the agent did, what it's allowed, and the harness's
private state. To find a workspace's dossier, run `compart dossier`
in it (e.g., `cd "$(compart dossier)"`); it works the path out from
the workspace's own, so no agent can redirect it. `compart-workspace
prepare` (run by `compart`)
creates it before any sandbox starts; it must exist first, since nono
binds its grants at start, so a directory made later stays denied.

| Path | Agent's access | Holds |
| --- | --- | --- |
| `workspace` | none | `DIR`'s real path when last launched |
| `state/` | read-write, through bwrap's binds only | the harness's private files (e.g., `~/.claude`) |
| `logs/` | none | `nono.log` and its older logs (see "Keeping them"); `sessions.lock` (see "Snapshots"); `transcripts/` (see "Transcripts and logs"); `reviews/` and `log-review.log` (see "Log review"); `alarms` (see "Decoys"); `nono-audit/` and `network` (see "Network record") |
| `decoys/` | none | `seen` and `sent`: the compartment's decoy secrets (see "Decoys") |
| `policy/` | read-only (nono `--read`) | what you let its agents do beyond the defaults (see "Workspace policy") |
| `git/` | none | `approved`: the repositories' git settings you've approved; `pushed`: the repositories that have ever had a push destination you approved (see `compart-git-check`) |
| `snapshots/` | none | snapshots of the workspace's tracked files (see "Snapshots") |
| `inbox/` | read-only (nono `--read`) | files you give the agent |
| `outbox/` | read-write (nono `--allow`) | files the agent gives you |
| `shm` | none | a link to the compartment's `/dev/shm`, its own RAM-backed directory in the VM's (see below) |

nono grants the workspace (`--allow-cwd`) and its profiles' paths, and
none of those covers a sibling or `~/.local/state/compart/dossiers`,
so "none" needs no rule of its own.
`state/` holds one subdirectory per `private` path in
`compartment-paths`, named by its path with `/` as `%`; bwrap binds each
over its path. The shared Claude credentials aren't here
(`~/.local/state/compart/claude-credentials`): they're shared on
purpose.

The compartment's `/dev/shm` is a directory of its own in the VM's,
named by the workspace's key and made mode 700; we bind it in at
launch instead of a fresh tmpfs. What its agents write there is RAM,
which doesn't wear the way the disk `/tmp` is on; we bind that one
directory, not the VM's `/dev/shm`, so no other compartment can see
it; and it outlives the session, the dossier's `shm` link leading to
it. `compart path /dev/shm` prints that directory (making it if a
launch hasn't yet), and maps the compartment's other remapped paths
(`/tmp`, the workspace) too. `--ephemeral` keeps a fresh `/dev/shm`,
so nothing outlives the session. Since `/dev/shm` is world-writable
on many systems, another user could pre-create the key's directory,
or a symlink there, to read or redirect what a compartment writes; so
we refuse a `/dev/shm/<key>` that exists but isn't a real directory
we own at mode 700.

### Where dossiers live

To find a workspace's dossier, run `compart dossier` in it. It's
`~/.local/state/compart/dossiers/KEY`, where `KEY` is the workspace's
key (see "Choosing the workspace"), e.g.,
`~/.local/state/compart/dossiers/srv%foo` for `/srv/foo`.

A dossier is never inside its own workspace:

- **What's inside a workspace can arrive with its contents**: a
  tarball, a zip, a submodule, or a branch you check out. If harness
  state lived there, a planted `~/.claude` could hold an `mcpServers`
  entry (which Claude Code runs at startup without asking), an
  already-accepted folder-trust prompt, or a `MEMORY.md` or transcript
  the agent trusts as its own notes. What these run stays in the
  sandbox, but each skips a point where you'd normally decide. A
  dossier outside the workspace can't arrive that way, so the state
  comes only from the harness.
- **Ordinary tools would treat it as project files**: `git clean -fdx`
  would delete your transcripts, and archiving the project to share it
  would copy transcripts that may hold secrets you pasted.

Nor is it inside *another* workspace: that workspace's agent could then
read this one's transcripts, change its policy, or plant a
`MEMORY.md` in its private `~/.claude`, which is what compartments
exist to stop. Since any directory can be a workspace, a dossier beside
its workspace would be inside the one above it. So every dossier is in
one central directory, under `~/.*`, where no agent may start. The
cost: you don't see a dossier beside its workspace, and it doesn't
follow the workspace when you move it with plain `mv` (see below).

### Moving or deleting a workspace

Move a workspace with **`compart move OLD NEW`** (or `compart mv`),
which moves its dossier too, and the dossiers of the workspaces inside
it. It refuses while a session runs in any of them, or if `NEW`
exists.

Delete one with **`compart delete DIR`**, which deletes `DIR`, its
dossier, and the dossiers of the workspaces inside it. It refuses if
`DIR` or its dossier doesn't exist, if `DIR` is a symbolic link, or
while a session or log review runs in any of them. It lists what it'll
delete and asks you on the terminal; anything but yes (including no
terminal) deletes nothing.

If you move one with plain `mv`, its dossier stays behind: Compart
makes a new one the next time you start there (it asks first, and
says so). Then move the old dossier over the new, by hand (its name is
the new key; see "Where dossiers live"). `compart-workspace prepare`
helps you notice:

- It records the workspace in the dossier's `workspace` file.
- When a dossier's `workspace` names another path, it says so and
  updates it (you moved the dossier).
- `compart orphans` lists dossiers whose workspace is gone, and
  `install.sh` and `compart check` warn about them.

### Inbox and outbox

Put files in `inbox/` that you want an agent to read but not change,
e.g., a task description, a spec, or reference data. An agent puts
files in `outbox/` that are for you but don't belong in the workspace,
e.g., a proposed PR description. `compart` sets `COMPART_INBOX` and
`COMPART_OUTBOX`, and the global instructions (`agents-AGENTS.md`)
tell agents about them.

The agent can read and change files in `outbox/`, so it can revise a
draft with you over a session; so don't treat an outbox file as final
until the session's over. Each outbox belongs to one workspace's
dossier, and no other compartment can reach it, so this shares nothing
new. (It used to be write-only, which kept an agent from checking or
revising what it wrote, for no security gain.)

### Ports: local-ports and expose-ports

Each compartment has its own loopback, so an agent's servers can't
clash with, or be reached by, another compartment's. But nono still
refuses any loopback port it isn't told to open, since it doesn't know
the namespace is private.

So `compart` always adds the `compart-loopback` profile
(`compart/profiles/compart-loopback.json`), which opens two things:

- Listening on port 0, i.e., letting the kernel pick a free port, as
  chromedriver, Capybara, and many test frameworks do. Land&#108;ock checks
  `bind()` against the port asked for, so this needs a rule for port 0
  itself; opening the ports the kernel picks from isn't enough.
- Every port in Linux's default ephemeral range, 32768 to 60999 (the
  VM's `/proc/sys/net/ipv4/ip_local_port_range`), the ports the kernel
  picks from, so the program can connect to the port it got.

Those programs then work unchanged, with nothing to list. It's
harmless because the loopback is the compartment's own: no VM port is
reachable there except the ones pasta forwards in (`--forward-port`),
and `compart` refuses to start if one of those is in that range.
(nono's `--open-port` takes only one port, and one per port overflows
bwrap's argument limit, so a profile is the only practical way to open
a range.) If you change the VM's `ip_local_port_range`, change
`compart/profiles/compart-loopback.json` and `compart`'s `eph_lo` and `eph_hi` to
match.

For a fixed port outside that range (e.g., a Rails server's 3000),
list it. Two files in `policy/` list ports, one port
number per line (e.g., `8089`); lines starting with `#`, and blank
lines, don't count. So `compart policy add expose-ports 3000` exposes
a port. `compart-workspace prepare` creates both, with only
comments:

- `local-ports`: ports the agent may use on its own loopback (connect
  and listen), e.g., for its tests' servers. Nothing outside the
  compartment can reach them.
- `expose-ports`: ports the agent may also use, and that you can reach
  from the VM at `127.0.0.1:PORT`, e.g., a dev server you open in a
  browser. pasta listens on the VM's `127.0.0.1` only and forwards to
  the agent's server.

`compart` reads and checks both (a line that isn't a port from 1 to
65535, without leading zeros, stops the launch). It turns both into
nono's `--open-port`, and `expose-ports` into `compart-enter`'s
`--expose-port`, which becomes pasta's `--tcp-ports 127.0.0.1/PORTS`.

Warnings about `expose-ports`:

- Every process on the VM outside a compartment can reach an exposed
  port, not just you.
- Other compartments can't, since their `127.0.0.1` is their own, with
  one exception: a port a harness needs forwarded in (`--forward-port`,
  e.g., a local AI engine's). If you expose
  that port, the other compartment's harness reaches this agent's
  server instead of the real service. Don't expose a port some VM
  service uses.
- The agent's server takes the port on the VM while it runs, so a VM
  program that wants it gets "address in use", and vice versa (then
  pasta fails to start, and the agent with it).
- Changes take effect at the next launch.

For example, to run a Rails server in a compartment and use it from a
browser outside every compartment:

1. `echo 3000 >> "$(compart dossier)/policy/expose-ports"` (run in the
   workspace).
2. Start the server in the compartment, e.g., `compart sh bin/rails
   server`, or have an agent start it.
3. Open `http://localhost:3000` in your browser. pasta listens on the
   VM's IPv4 loopback only, so if that fails, try
   `http://127.0.0.1:3000`, or start Rails with `-b 127.0.0.1`.

A browser outside a compartment has its own protections, but remember
that the agent controls everything that server sends you:

- **Browsers don't separate cookies by port** ([RFC 6265, section 8.5](https://www.rfc-editor.org/rfc/rfc6265#section-8.5)). `localhost:3000` and
  `localhost:8080` share cookies, so the agent's server can read and set
  cookies for every other web app of yours on `localhost` (and the
  other apps' pages can read its cookies). Don't log in to other local
  web apps in that browser profile while you use it; a separate
  browser profile for agents' servers avoids the problem.
- Its pages run JavaScript in your browser, which can send requests to
  other `localhost` ports. Browsers' same-origin rules keep it from
  reading their replies, but not from sending them.
- Treat its downloads as you'd treat any untrusted download.

### Workspace policy

Each workspace's dossier has a `policy/` directory: what you let its
agents do beyond the shared defaults. By default it lets them do
nothing extra but GET from the whole web (`compart-read-most-sites`, in
`extends`), except under `~/sensitive`, where a new workspace's
`extends` is empty. Where a
workspace is only sets these starting points; after that, its policy
is what counts, and `compart` shows it to you when it makes a dossier.
Only you can change it, from outside every compartment, so no agent can
grant itself anything. That makes it the place to poke a hole for one
workspace when you need to, and only there.

Agents can read it, though: `compart policy` and `compart dossier`
work inside a compartment (and nothing else there does). An agent could
learn what it may do by trying anyway, so hiding the policy only wastes
its effort. Don't put secrets in it; e.g., `env`'s values are in the
agent's environment anyway.

`compart policy` (run in the workspace) shows it, and changes it,
saying what the file then holds. `add` adds a line, `remove` removes
one, and `set` makes a line the file's only one; for `env`, a line is
matched by its NAME. Each change is checked as a launch would check
it, and kept only if it passes. Two changes also warn you at once,
since they act before any launch could: `set clipboard-in yes`, and
`set log-days 0` (the next launch deletes the logs).

```
compart policy                              # show it
compart policy add forward-ports 5432       # add a port to a port list
compart policy add env PGHOST=127.0.0.1     # set a variable (replaces its old value)
compart policy remove env PGHOST            # remove a port, or a variable by name
compart policy set approvals none           # "YOLO" here; "ask" undoes it
compart policy set clipboard-out no         # programs in the compartment can't set your clipboard
compart policy remove extends compart-read-most-sites # only the allowlist; "add" undoes it
compart policy allow-read ~/share/ruby-advisory-db   # agents read a directory of your choice
compart policy template                # a starter nono-profile.json for other grants
compart policy help                         # explain these
```

You can also edit the files yourself (`cd "$(compart dossier)/policy"`).
`compart-workspace prepare` creates each one but `nono-profile.json`,
with comments that say what it does. `compart` checks them all at every
launch, and `compart check` checks them too; a bad line stops the
launch. Changes take effect at the next launch: a running session
keeps what it started with. `clipboard-out` and `clipboard-in` are the
exception: they apply at once (see "The clipboard").

Three verbs work on `nono-profile.json` for you: `compart policy
allow-read PATH` and `compart policy disallow-read PATH` add or remove
a path from its `filesystem.read` list, and `compart policy template`
writes a starter when there isn't one. A read is the one nono grant
with a one-line shape, so it gets a verb; writes, hosts, and ports stay
yours to edit in that file. The verbs check as a launch would, like the
files, and `allow-read` says what's under the path so you can check it
holds no credentials you don't want read.

| File | Format | Lets agents |
| --- | --- | --- |
| `local-ports` | port numbers | serve on these ports on the compartment's own loopback (see "Ports") |
| `expose-ports` | port numbers | serve on these ports, and you reach them from the VM (see "Ports") |
| `forward-ports` | port numbers | connect to these services on the VM, at `127.0.0.1:PORT` |
| `env` | `NAME=VALUE` lines | have these environment variables |
| `approvals` | `ask` or `none` | act without asking you first, with `none` |
| `clipboard-out` | `yes` or `no` | set your desktop's clipboard, with `yes` (the default; see "The clipboard") |
| `clipboard-in` | `yes` or `no` | read your desktop's clipboard, with `yes` (the default is `no`; see "The clipboard") |
| `log-days` | a number of days | nothing: it says how long to keep copies of their transcripts, and older logs (see "Transcripts and logs") |
| `log-review` | `manual` or `after-session` | nothing: it says whether an AI agent reviews their logs only when you ask, or also when each session ends (see "Log review") |
| `ephemeral` | `yes` or `no` | nothing: with `yes`, what each session writes outside the workspace, logs included, is gone when it ends (see "Ephemeral sessions") |
| `extends` | nono profiles' names | get what each grants, besides their harness's profile (e.g., `compart-read-most-sites`: GET and HEAD to nearly any site) |
| `nono-profile.json` | a nono profile | do whatever more it grants (files, hosts, ports) |

In each file but `nono-profile.json`, blank lines and lines starting
with `#` don't count. A missing `approvals` means `ask`, a missing
`clipboard-out` or `clipboard-in` means `no`, and a missing
`extends` means none, the safer choices; `compart-workspace
prepare` (which every launch runs) adds a missing file, from
`lib/policy/`, or under `~/sensitive`, `lib/policy-sensitive/` where it
has a stricter one, and says so.

#### forward-ports: reaching a service on the VM

Each port here becomes a `--forward-port` for `compart-enter`
(so pasta forwards `127.0.0.1:PORT` in the compartment to
`127.0.0.1:PORT` on the VM), and an `--open-port` for nono. For
example, to let a Rails app's agents use the VM's PostgreSQL:

```
compart policy add forward-ports 5432
compart policy add env PGHOST=127.0.0.1
```

`PGHOST` matters because libpq (and so Rails) otherwise tries only the
VM's Unix socket (e.g., `/var/run/postgresql`), which isn't in any
compartment: its `/run` is its own. So a forwarded TCP port is the way
to reach a VM service; there's no way to forward a Unix socket.

This is a real hole, so think about what's on the other side:

- Agents get whatever that service lets *any* local client do. The
  service sees connections from `127.0.0.1`, so it can't tell an agent
  from you or any other process on the VM. Make sure its own
  authentication limits what agents get.
- The network policy doesn't apply to what the service does. If it
  fetches URLs or looks up names on request (e.g., a database's
  foreign-data wrapper, or a crawler), an agent can use it to send
  data anywhere, in a URL or in a DNS lookup.
- For PostgreSQL, that means checking `pg_hba.conf`. A `trust` line
  for `127.0.0.1` lets agents log in as any role, superusers included.
  A superuser can run commands as the `postgres` user on the VM (e.g.,
  `COPY ... TO PROGRAM`), outside every sandbox. So give agents a role
  that isn't a superuser, with a password (put it in `env`, e.g.,
  `PGPASSWORD`, or in the app's own config), limited by `pg_hba.conf` to
  the databases this workspace needs. Some test setups (e.g., Rails
  fixtures, to turn off foreign-key checks) want a superuser; if
  yours does, run a database in the compartment instead (see below).
- The data on the other side isn't in the workspace, so snapshots
  (see "Snapshots") don't cover it. Back it up first (e.g., `pg_dump`)
  if you'd mind losing it.
- Only this workspace's sessions get the forward; other compartments
  still can't reach the service.
- A forwarded port can't be in the range every compartment may use on
  its own loopback (32768 to 60999; see "Ports"), and can't also be in
  `local-ports` or `expose-ports`, since pasta holds it inside the
  compartment, so no agent can serve on it. `compart` refuses both.

When you can, run the service in the compartment instead, which needs
no hole at all. E.g., a private PostgreSQL works in a compartment: run
`initdb` (from `/usr/lib/postgresql/VERSION/bin`) into a gitignored
directory in the workspace, and start it with `pg_ctl`, listening on a
Unix socket in the workspace (`unix_socket_directories`, which can't
hold a comma) or on a port in `local-ports` or the range above. An
agent that's that database's superuser gains nothing, since it runs as
the agent, in the same sandbox. `forward-ports` is for when you need
the VM's own copy, e.g., data you've already loaded there.

#### env: environment variables

Each line is `NAME=VALUE`, and `VALUE` is the rest of the line, as is,
with no quoting or expansion. These go into the session's environment
after the harness's own settings, so they can override what `compart`
sets for it (e.g., `GOOSE_MODEL`), but not what it sets afterward
(e.g., `TMPDIR`), what your site's `env.sh` sets, or what either removes
(credentials). `compart` refuses names starting with `NONO_` or
`COMPART_`, which
would change the sandbox itself; that's what `nono-profile.json` is
for. They apply to `compart sh` too.

Agents can read these, and could send them out, so put a secret here
only if it's fine for an agent to have it (e.g., the password of a
database role that's limited to this workspace's data).

#### approvals: "YOLO" in one workspace

With `none`, each harness skips its own approval prompts while it runs
in this workspace's compartment, and `compart` warns you at each
launch:

- `compart claude` adds `--dangerously-skip-permissions` (before your
  own arguments, so, e.g., `compart claude --continue` resumes your last
  conversation in that mode). Claude asks
  you once to accept that mode, and saves your answer in your shared
  settings, which compartments see read-only, so it'd ask at every
  launch. So `compart` also passes `--settings` with
  `skipDangerousMode&#80;ermissionPrompt`, for that session only, which
  skips the question. Your shared settings don't change, so Claude
  elsewhere still asks.
- `compart goose` sets `GOOSE_MODE=auto`. goose takes its environment
  over its `config.yaml`, so a mode set there can't change it.
- `compart pi` needs nothing: pi has no approval prompts. (Its
  `--approve` is something else: it trusts the settings and extensions
  a workspace holds.)

The compartment limits agents just as much either way (everything under
"What a compartment can and can't do" still holds), and snapshots and
the git check still work. What you lose is a person seeing each step
first. So, unasked, an agent can change the workspace (snapshots undo
changes to tracked files), send data out through broad GET, and use
every hole this policy pokes, e.g., change the data behind a
`forward-ports` service. Where a person's judgment is the point, keep
`ask` (and probably leave `compart-read-most-sites` out of `extends`).
An agent can read this setting, but can't change it.

#### nono-profile.json: anything else nono can grant

A nono profile (see `nono profile guide`) whose grants add to the
harness's, e.g., to read a data directory and use one more site for
GET only:

```json
{
  "meta": { "name": "my-workspace" },
  "filesystem": { "read": ["/srv/shared-data"] },
  "network": {
    "allow_domain": [
      { "domain": "api.example.org",
        "endpoints": [{ "method": "GET", "path": "/**" }] }
    ]
  }
}
```

A plain `"api.example.org"` in `allow_domain` would allow every HTTP
method there, not just GET; use endpoints, as nono's shared profile
does.

nono's `--extends` takes only a profile's name, so `compart` runs nono
with `--profile FILE --extends HARNESS-PROFILE`: the harness's profile
is the base, and this file is the last layer. So its lists (paths,
hosts, ports) add to the harness's, and any setting it names overrides
the harness's: it can loosen anything nono controls, so name only what
you mean to change. With a file that adds nothing, nono's sandbox is
the same as without one (checked with `nono run --dry-run` for each
harness's profile). `compart` checks the file with `nono profile show`
at each launch, and `compart-enter` adds what it grants to what
the compartment sees, as it does for the harness's own profile, and
binds the file itself read-only (nono reads it there, and grants the
agent none of the dossier). As for any profile's grant, a directory it
lets agents write outside the workspace becomes the compartment's own
copy (see "bwrap: the filesystem view"), unless `compartment-paths` says otherwise,
and a path in `/run` is the compartment's own. So this file can't
share a directory, or a VM service's socket, with the VM; use
`forward-ports` for a service.

Follow the same rule as the shared profiles for read grants: public
data yes, credentials no (see `AGENTS.md`).

### GUI programs

When you start `compart` from a terminal on your desktop (so
`WAYLAND_DISPLAY` is set), its compartment gets a display of its own:
a nested `weston` window, titled "Weston Compositor - WL Compartment
NAME" (NAME is `FOO` for `~/projects/FOO`). Nothing shows until a
program in the compartment opens a window; then `weston` starts, and
every GUI program in that compartment, from any of its sessions, shows
inside that one window. You move and resize it by its title bar and
edges; inside it, you move a program's window by its own title bar, or
with Alt and drag. If you close it, its programs lose their display,
and the next one to start opens a new window. When the compartment's
last session ends, `compart` closes it.

For example, in `compart sh`, `gnome-text-editor &` opens the editor in
the compartment's window. A browser works too (e.g., Chromium with
`--ozone-platform=wayland`), but treat it as a test browser, not one
for general browsing: Chrome's own sandbox can't run inside a
compartment, so it prints a warning about `--no-sandbox`, and the
compartment is its only sandbox.

How it works, and what it means:

- `compart-display` (which `compart` runs) keeps each compartment's
  socket in `$XDG_RUNTIME_DIR/compart-display/`, named by a hash of the
  compartment's key, and the compartment sees only that socket's
  directory, read-only. `systemd-socket-activate` holds the socket and
  starts `weston` when a program first connects; `weston`'s own
  `systemd-notify` module then serves it, and every later program.
- `weston` runs beside the compartment, not in it, in its own bwrap
  sandbox: read-only `/usr`, your desktop's socket, and none of your
  files. It draws its window's frame and title itself, so nothing in
  the compartment can change them, though a program can draw anything
  inside the window, including something that looks like a title bar.
- Programs in one compartment share its `weston`, so they share its
  clipboard and drag and drop. That adds little, since they share
  files anyway. Programs in different compartments never share one.
- Text you copy in the compartment's window goes to your desktop's
  clipboard too, if the workspace's policy allows (see "The
  clipboard").
- How copying works: `weston` runs with Xwayland, which only it (and
  the copying) can reach, so Xwayland needs no cookies, and puts each new clipboard of its own on Xwayland's
  clipboard. `compart-display-copy`, in its own bwrap sandbox with
  only that X server and your desktop's Xwayland (`DISPLAY`), copies
  it across with `xclip`. To learn of a new copy, it holds `weston`'s
  clipboard itself (with the same text), so pasting within the window
  gives plain text, not formatting.
- Wayland only: `compart` unsets `DISPLAY`, and sets variables that
  steer toolkits to Wayland (`GDK_BACKEND`, `QT_QPA_PLATFORM`,
  `SDL_VIDEODRIVER`, `MOZ_ENABLE_WAYLAND`, and
  `ELECTRON_OZONE_PLATFORM_HINT`).
- No desktop settings or input methods: a compartment can't reach
  your desktop's dconf or ibus, so `compart` sets
  `GSETTINGS_BACKEND=memory` and `GTK_IM_MODULE=simple`, and unsets
  `QT_IM_MODULE`, `QT_IM_MODULES`, and `XMODIFIERS`. Otherwise GTK
  programs try to write `/run/user/UID/dconf` and `~/.config/ibus`,
  which nono refuses, and you'd get many warnings and a list of
  denials to review when the session ends. A program's settings last
  only while it runs.
- Its log is the dossier's `logs/display.log`.
- A GUI harness (e.g., `compart agy-gui`) sends its program's output
  to the dossier's `logs/HARNESS.log` (e.g., `compart logs show
  agy-gui.log`), not your terminal, since it's mostly Chromium's
  noise (it can't find a GPU, D-Bus, or netlink, which a compartment
  doesn't give it). `compart` says so when it starts, and again if the
  program fails. Its harness file sets `log_output=true` for that.
- Set `COMPART_NO_DISPLAY=1` for no display, and, e.g.,
  `COMPART_DISPLAY_SIZE=1280x720` for another size. By default, it's
  70% of your monitor each way (from `wayland-info`), since GNOME
  maximizes a new window nearly as big as the screen. Over SSH (no
  `WAYLAND_DISPLAY`), there's no display, and the compartment gets no
  `WAYLAND_DISPLAY` either.

### The clipboard

A workspace's policy says whether programs in its compartment may set
your desktop's clipboard (`clipboard-out`, `yes` by default) and read
it (`clipboard-in`, `no` by default):

- `clipboard-out` lets an agent replace your clipboard at any time,
  e.g., with a command you'd then paste into a terminal, so look before
  you paste there. It's on by default, since otherwise you can't copy
  anything out of a harness or a GUI program.
- `clipboard-in` lets an agent read whatever you copy anywhere,
  including passwords and tokens, so it's off by default. You can
  always paste into your terminal yourself, which gives the agent only
  what you choose. With it on, what you copy also goes to the
  compartment's window as you copy it, so GUI programs there can paste
  it as usual. Text a password manager marks as secret (as KeePassXC
  does) never goes in on its own.

Your terminal's own selection and paste never go through either: your
terminal runs outside the compartment, so pasting there works even
with `clipboard-in` set to `no`, since it's just you typing.

With `clipboard-in` set to `no`, or for a password manager's secret,
pasting into a GUI program in the compartment takes one more step,
since it uses its `weston` window's own clipboard. In a terminal
outside the compartment, in the workspace's directory, run:

```sh
compart paste-in
```

That puts your clipboard's text on the window's clipboard, once,
whatever `clipboard-in` says; then paste in the GUI program as usual.
Like pasting into your terminal, you start each one, so it gives the
compartment only what you choose. It
doesn't work inside a compartment, so an agent can't run it to read
your clipboard. Other systems split clipboard sharing by direction too
(e.g., VirtualBox and VMware); Qubes OS also has you start each
transfer with a keystroke.

How it works:

- Any program that connects to the compartment's `weston` starts it, so
  its window would appear on every copy. So `compart-enter` puts
  Compart's own `wl-copy` and `wl-paste` (`lib/clipboard/`) first in
  `PATH`, and they don't use `weston`. Harnesses (e.g., Claude Code and
  pi) use the clipboard by running those.
- They send each request to a socket beside `weston`'s. For each,
  `compart-display-clipboard` runs outside the compartment, in its own
  bwrap sandbox with only your desktop's Xwayland (`DISPLAY`) and the
  policy, checks the policy, and uses `xclip`.
- Text only, up to 1 MB, and no primary selection (`--primary` does
  nothing). `wl-paste` succeeds with no output when there's nothing to
  paste or it's refused, so programs don't then try `weston`.
- GUI programs use `weston`'s clipboard, which `compart-display-copy`
  copies out if `clipboard-out` allows (see "GUI programs"). It skips
  text your clipboard already has, e.g., what you just pasted in, so
  your clipboard's own copy (which may have formatting) stays.
- With `clipboard-in` on, `compart-display-copy` also copies your
  clipboard in, each time something sets it, and when `weston` starts.
  `compart-display-watch` (with python3-xlib) tells it when, using X's
  XFixes extension, so nothing reads your clipboard on a timer. It logs
  each copy's size and time, never its text, in the dossier's
  `logs/display.log`. It skips text whose types include
  `x-kde-passwordManagerHint`, and `wl-paste` gets nothing then too.
- `compart paste-in` runs `compart-display-copy paste-in`, in the same
  sandbox as the copying but without the policy. It puts your
  clipboard's text on `weston`'s X server's clipboard, which `weston`
  gives its programs, and holds it until the copying takes it over.
- Changes apply at once, even to running sessions, since each request
  reads the policy; so you can, e.g., turn on `clipboard-in` just while
  you need it.

#### Pasting into the window directly

A tighter way would let the window have your clipboard only while
you're working in it, rather than everything you copy. GNOME gives a program
your clipboard only while one of its windows has your keyboard focus,
and `weston` drops its own keyboard focus when its window loses yours
(`notify_keyboard_focus_out`). So a `weston` plugin (`--modules`) could
fetch your clipboard when a program there pastes, but only while
`clipboard-in` is `yes` and the window has your focus. We haven't done that: it's a few hundred
lines of C, built against libweston, whose API changes with each major
version. Forwarding your clipboard in `weston`'s own Wayland backend
would be simpler still, but that needs a change to `weston` itself.

#### Why not give the compartment your clipboard itself

There's no way to grant only the clipboard. A program gets it by
connecting to your desktop's display, which grants much more:

- Your desktop's Wayland socket lets a program open windows on your
  real desktop, e.g., a fake password prompt.
- Your desktop's X server (Xwayland) lets a program log what you type
  into other X programs, send them keystrokes, and capture their
  windows.

nono can only allow or refuse a socket, not limit what's said over it,
and GNOME's compositor has no per-program clipboard rules that we know
of. So every combination of the two settings uses the same narrow
path.

### systemd-run

A compartment can't reach your user's systemd (its D-Bus socket in
`/run/user/UID/bus`), on purpose: `systemd-run --user` there could
start any program outside the compartment. But some programs run their
commands with it. E.g., Ptyxis (Ubuntu's terminal) starts each
terminal's shell with `systemd-run --user --scope ... bash`, after
checking that `systemd-run --version` works; without help, every new
window had no shell.

So `compart-enter` puts Compart's own `systemd-run` (`lib/shims/`)
first in every compartment's `PATH` (after `lib/clipboard`, with a
display). It runs the command in the compartment:

- `--scope`, `--pty`, `--pipe`, `--wait`, and `--shell` run it in the
  foreground; otherwise it runs in the background, as a service would,
  with its output discarded (systemd's would go to the journal).
- It honors `--same-dir`, `--working-directory`, `--setenv`, and
  `--nice`, and, like systemd, starts a service in your home
  directory.
- It ignores what only tells systemd how to manage the unit (e.g.,
  `--unit`, `--property`, and `--slice`), so there are no resource
  limits.
- It refuses system units, another host, user, or root directory, and
  timers and other triggers.
- `--version` and `--help` run the real `systemd-run`.

### Opening web pages

A compartment can't reach your desktop's browser, on purpose, so a
program that opens a web page (e.g., "Continue with Google" in the
Antigravity App) would do nothing. Nearly every program opens one
with `xdg-open` (Electron's `shell.openExternal`, Go's usual browser
package, VS Code, ...), so Compart puts its own `xdg-open`
(`lib/shims/`) first in every compartment's `PATH`, as it does
`systemd-run`. For an `http` or `https` URL, it shows you the URL on
your terminal (or, with none, on its standard error), to open in your
own browser if you expect it; a program in the compartment chose it.
It refuses a URL with spaces or other unprintable characters, so one
can't act on your terminal or hide part of itself. Anything else
(e.g., a file) goes to the real `xdg-open`, inside the compartment.

Many sign-ins (OAuth) then send your browser back to the program, at
`localhost` or `127.0.0.1` (the URL's `redirect_uri`), which is the
compartment's own loopback, so your browser can't load it. When the
URL asks for that, the stand-in also asks you for the address your
browser couldn't load, and loads it in the compartment, where the
program is waiting. It asks on your terminal, which takes a paste
directly, if it can read it (i.e., the program left it in your
terminal's foreground process group); else in a dialog in the
compartment's window (with `zenity`), which gets only the window's own
clipboard, so you run `compart paste-in` first (see "The clipboard"). It loads only an address at the port the
URL named. So: open the URL, sign in, copy the address of the page that
fails to load, and paste it. (A program with a code-paste option, like
`agy login --no-browser`, needs none of this.)

We don't run a browser in the compartment for signing in: its profile
would then hold your session cookies (e.g., your whole Google account,
not one scoped login), where the agent could read them.

### Snapshots

An agent can damage its workspace, by mistake or on purpose, and its
own git history is no help, since it can rewrite that too. So at each
launch, after `compart-git-check`, `compart` runs `compart-snapshot
take`, which saves the files that the workspace's top repository
tracks, as they are in the working tree, in the dossier's
`snapshots/`, where no agent can reach them. If it fails, the session
doesn't start. A workspace with no repository at its top gets none.

In the workspace, outside every sandbox:

- `compart snapshot list`: the snapshots, newest first.
- `compart snapshot diff [SNAPSHOT] [PATH...]`: what changed since a
  snapshot (by default the newest), plus files tracked now that it
  lacks.
- `compart snapshot restore [SNAPSHOT] [PATH...]`: put back the
  snapshot's files (or only those under each PATH). It takes a
  snapshot first, so you can undo a restore. It doesn't delete files
  the snapshot lacks; it lists them. It refuses while a session runs
  in the workspace (`compart` holds a shared lock on the dossier's
  `logs/sessions.lock` for each session), and refuses to write below a
  directory that's now a symlink, which an agent could have planted
  to make it write elsewhere.
- `compart snapshot refs [SNAPSHOT]`: the repository's refs at the
  time, so you can bring back a deleted branch (`git branch NAME ID`)
  while its commit still exists.

`snapshots/` is a bare git repository, separate from the workspace's
`.git`; each snapshot is a root commit at `refs/snapshots/TIME` (UTC).
`snapshot-feed.py` reads each file (through directory descriptors,
never following a symlink) and gives its exact bytes to `git
fast-import`, so no repository's filters, attributes, or config apply,
and the store's git ignores your own config too. To limit space and SSD
wear, a launch where nothing changed writes nothing (a cache of each
file's inode, size, and times means it doesn't even read unchanged
files), and a launch where something did writes one pack holding only
what's new. One snapshot of a typical set of workspaces took about 145
MiB, and later ones add only what changed.

It always keeps the newest 3 snapshots, and prunes others once they're
30 days old. The space they used comes back at the next full repack,
at most once a week.

It doesn't cover untracked files, history (commits that were never
pushed and got garbage-collected), tracked paths below a symlink, or
damage done during a session, since the newest snapshot is from its
start. `history/snapshot-plan.md` has the design and why.

### Transcripts and logs

Each harness records its sessions: what the agent did (its tool calls
and their results), what it said, and what it thought, as far as its
model provider shares that. But a harness keeps those records in the
compartment's own state, where an agent (or anything it runs) can
change or delete them. So `compart` copies them, as they grow, to the
dossier's `logs/transcripts/`, which no agent can see, let alone
change.

#### What this guarantees, and what it doesn't

An agent in a compartment **can't delete or change what's already
been copied**. The copies are outside every sandbox, written only by
`compart`'s copier, and they only grow. An agent can change the
*source* (its harness's own files), but then:

- a source that shrinks, is replaced, or no longer ends with what we
  last copied is copied anew beside the old copy (`FILE.2`, `FILE.3`,
  ...), so the original stays, and comparing the two shows what
  changed;
- a change that would hide later entries is noted, and `compart`
  warns you (see "Warnings" below).

So an agent can add forged entries, but can't remove or rewrite real
ones once copied. Its limits:

- **Timing:** we copy every 2 seconds while a session runs, plus before
  and after it. An entry written and then removed between two copies
  is missed.
- **Scope:** this protects the record from agents in compartments, not
  from something running as you outside them (e.g., a process that
  escaped one, or one you started). Anything with your account's
  access can change your dossiers. For a record that resists that too,
  copy the logs off the machine regularly, preferably pulled by a
  machine this one can't log into (see "Reading them" below).
- **What harnesses record:** Claude Code gets only a summary of its
  model's reasoning, or none, from Anthropic's API, so that's all
  anyone can copy. pi and goose record what a local model reasons in
  full.

#### What we copy

`lib/transcript-stores` lists each harness's stores (data, so adding a
harness means adding a line); your site's `transcript-stores` (in
`COMPART_SITE_DIR`) adds your own harnesses' stores, with the same
rules: each must be in a path private to the compartment, with a name
of its own. Every compartment has every harness's
state, so we copy from all of them, whichever harness you started:
pi run from `compart claude`'s shell is copied too.

- Claude Code: each conversation (`~/.claude/projects/**/*.jsonl`).
- pi: each session (`~/.pi/agent/sessions/**/*.jsonl`).
- goose: its CLI's log (`~/.local/state/goose/logs/cli/**/*.log`: tool
  calls, extensions, errors), and each LLM request with its response,
  as sent and received (`llm_request.N.jsonl`), which records more than
  goose's own SQLite session database. goose keeps only its last 10
  requests, renaming each along (`.0` to `.9`) as a new one arrives, so
  that store is "rotating": we copy each finished request once,
  however it's renamed, and its renames and deletions are normal.
- Gemini CLI: each session, its subagents' sessions, and each
  session's log (`~/.gemini/tmp/**/*.jsonl`). Resuming a session
  rewrites its file, so that's copied anew (`FILE.2`).
- agy: each conversation's full transcript
  (`~/.gemini/antigravity-cli/brain/**/transcript_full.jsonl`), one
  JSON line per step, untruncated; its runtime CLI logs
  (`~/.gemini/antigravity-cli/log/*.log`) and crash logs
  (`~/.gemini/antigravity-cli/crashes/*.log`); and the same transcripts
  for the Antigravity App's and IDE's agent
  (`~/.gemini/antigravity/brain`).

Each copy is in `logs/transcripts/STORE/`, named by its path in the
store, percent-encoded (so `/` is `%2F`), in the harness's own format.
goose's requests are appended, in order, to
`goose-llm/requests-TIME.jsonl`, which is compressed with zstd's long
window (`.zst`) once it hasn't grown in 10 minutes; the next request
starts a new file. Since each request repeats the whole conversation
before it, that makes them tiny: one test of 150 requests took 54 MB
raw, 25 MB gzipped, and 0.37 MB this way. This needs Python 3.14's
zstd; with an older Python, we gzip it instead. Other copies are gzipped
once they haven't grown in a day (about a quarter of their size); one
that grows again (e.g., a resumed session) gets another gzip member,
which every gzip reader reads as one stream.

#### Warnings

Some changes no harness makes, and they'd hide later entries from us:
a symlink in a store, a transcript or directory you can't read (e.g.,
`chmod 000`), a transcript with another hard link, or a file we'd copy
that isn't a regular file. We copy nothing through them (a symlink or
hard link could lead to your other files). These, and the rewrites
above, go in `logs/transcripts/events-DATE.log` (once, while each
lasts). While the session runs, the copier alerts you of them within a
few seconds, and when copying stops for lack of room (see "Keeping
them"): on the session's stderr, ringing the terminal's bell, and, since
a harness's full screen can hide that, as a desktop notification that
stays until you dismiss it (if you have `notify-send` and a desktop; not
over SSH). An agent can cause alerts, so you get at most one a minute,
with everything new since the last. If several sessions share a
workspace, the alert is on the terminal of whichever one's copier is
running. `compart` warns you again when the session ends (or, if it
couldn't then, at the next launch). An alert doesn't stop anything:
`compart stop` does. Some harnesses cause a false alert (e.g., Gemini
CLI, when it resumes a session). A deleted source is only an event, since harnesses delete sessions (e.g., pi's `/resume`),
and in goose's rotating store, not even that.

#### Keeping them

The policy's `log-days` (by default 30) says how long to keep a
copy after it last grew. `0` turns this off: `compart` then copies nothing
and starts no copier, and deletes `logs/transcripts/` at the next
launch, if it's there: `compart policy set log-days 0`. So an
agent can't fill your disk (e.g., by shrinking a file over and over),
copying stops at 1 GB per workspace (set
`COMPART_TRANSCRIPTS_MAX_BYTES` to change that), with an alert then, and
a warning when the session ends and at each launch; it resumes where it left off once old copies age out.

The other logs in `logs/` (e.g., `nono.log`, `transcripts.log`, and
`log-review.log`) are kept the same way. At launch, once one passes 1
MB, `compart` sets it aside as `NAME.STAMP` (the date and time, UTC)
and starts a new one; it deletes those not written for `log-days`, and
then the oldest past 100 MB of each log's, so an agent can't fill your
disk by making a log grow. We don't compress them, since a process
(e.g., another session's nono) may still be writing one under its new
name. Before `log-days`, this setting was `transcript-days`, which
only covered transcripts, and we kept one older copy of each log; a
launch renames the setting, keeping its value.

`compart-transcripts` does the copying, before and after each session,
and every 2 seconds during it (one copier per dossier, until its last
session ends); its own messages go to `logs/transcripts.log`.
`transcript-copy.py` opens every path through directory descriptors
with `O_NOFOLLOW` and never parses what it copies, since it runs
outside the sandbox on files an agent controls.

#### Reading them

`compart logs`, in the workspace, shows everything in the dossier's
`logs/` (nono's log, the event logs, and every copy) as plain text,
however it's stored, under its name without storage suffixes:

- `compart logs` (or `compart logs list 'transcripts/pi/*'`): each log's
  size, last change, and name, newest first.
- `compart logs show NAME...`: print them (NAME may be a quoted shell
  pattern, e.g., `'transcripts/goose-llm/*'`). Piped, you get the exact
  bytes (e.g., for `jq`). On a terminal, control and invisible format
  characters are made visible, since an agent chose these bytes, and
  some would make your terminal act (e.g., set your clipboard).
- `compart logs extract DIR`: write them all, as plain text, into DIR.
- `--dir LOGS` (after the command, e.g., `compart logs list --dir
  LOGS`) reads a copy of a dossier's `logs/` instead, e.g., one you've
  copied elsewhere.
- `compart logs review` and `compart logs report`: have an AI agent
  review the logs, and show its report (see "Log review").

For a record off this machine, copy `"$(compart dossier)/logs/"` as
it is (it's compressed, and `compart logs` reads it with `--dir`), or the
output of `extract` (plain text, for any tool). Either way, it's only
as safe from tampering as the machine you copy it to, and only covers
what had been copied when you did. These hold whatever you showed the
agent, so think before you put them anywhere shared. Without Compart,
the copies are still readable: `gzip -dc` for `.gz`, and `zstd -dc
--long=27` for `.zst`.

### Log review

`compart logs review`, run in a workspace, has an AI agent review what
its agents did: every log in the dossier's `logs/` (all the transcripts
`log-days` keeps, not just the latest session's), checked
against the workspace and its snapshots. It reports anything you
should know (malicious or problematic activity, or signs of problems
such as repeated errors or work claimed but not done), plus
suggestions that would significantly improve the efficiency or
quality of the agents' results. So it's meant to be useful even when
nothing's wrong.

The reviewer is `pi -p`, unless you put another command in
`~/.config/compart/log-review`: a harness and its arguments, to which
`compart logs review` adds the prompt as the last argument, e.g.:

```
claude -p --model claude-sonnet-5-5
```

The prompt is `lib/log-review-prompt`, unless you put your own in
`~/.config/compart/log-review-prompt`; `@@LOGS@@`, `@@WORKSPACE@@`, and
`@@SNAPSHOTS@@` in it become those paths. Its final answer is the
report: its first line is `NOTHING` if there's nothing worth your
attention, else `FINDINGS`, then a summary of at most 5 lines, ending
at a blank line. Before it starts, `compart logs review` says how
much there is to review (the logs' stored size, and the dates of the
oldest and newest, from their last changes, leaving out earlier
reviews), and afterward it adds a last line to the report saying
which workspace it reviewed, that size and those dates, the reviewer
command, and how long the review took. When a review you started ends, `compart logs
review` shows its report; `compart logs report` shows the newest
report again, without another review.

To have it run on its own whenever a session in a workspace ends,
`compart policy set log-review after-session` there; it's `manual` by
default, since each review costs model time. The review then runs in
the background, its messages go to `logs/log-review.log`, and if it
finds something, `compart` prints its summary at the next launch or
`compart check` (once, or not at all if you've already run `compart
logs report`). One review waits at a time per workspace: it reads
every log, so that's enough. `compart stop` stops a review that
waits or runs, like any other session here.

The reviewer read text an agent chose, so its report is untrusted
too: the summary always has control characters made visible, and so
does the report on a terminal (as `compart logs show` shows any log).
Every report is in `logs/reviews/DATE.md`, with the reviewer's own
logs (its transcripts, `nono.log`, and `compart`'s messages) in
`logs/reviews/DATE/`; we keep the newest 20, and `compart logs` lists
and shows them all.

How it's built: the reviewer is an ordinary `compart` session, so it
gets every protection a session does. Its workspace is
`DOSSIER%%review/work`, and its dossier `DOSSIER%%review`, where
`DOSSIER` is the reviewed workspace's dossier. No real workspace's
dossier can be named that (see "Where an agent may not start"), so it
belongs to that workspace's reviewer alone. For each review,
`compart-log-review` makes them anew (removing any an interrupted
review left), so a reviewer an agent fooled can't leave anything for
the next one (e.g., an `AGENTS.md` where a harness looks for project
settings). It writes the reviewer's policy: `approvals none` (nobody's
there to answer), no `extends` (so it reaches only its model), no
clipboard, and a `nono-profile.json` that lets it read the reviewed
workspace, its dossier's `logs/`, and its `snapshots/`, and nothing
else of that dossier. Its current directory is its own workspace, so
it doesn't load the reviewed workspace's project settings (e.g., its
`AGENTS.md` or `.claude/`). Inside a compartment, `compart logs`
works with `--dir`, so the reviewer can read compressed logs; the
sandbox decides which it can reach, and `compart logs` says plainly
what can't work there (e.g., a review, or leaving out `--dir`). We keep
what it prints, not a file it writes, so it can't point us at another
file (e.g., with a symlink). Afterward, we move its `logs/` beside its
report and remove the rest.

What to know:

- **Who sees what:** the reviewer's model provider gets the workspace's
  logs and files, including any secrets in them. With a local model
  (e.g., pi with a local engine), nothing leaves the machine.
- **It can be fooled:** text an agent left in the logs or workspace can
  steer the report (e.g., "nothing to see here"), and a planted
  `.git/config` can run a command if the reviewer runs git in the
  workspace (it's told to use the snapshots instead). Either way, the
  damage is a wrong report: the reviewer can't change the workspace or
  its logs, and nothing it writes outlives the review but its report.
  So this is detection that may miss things, not a guarantee; the deterministic checks (`compart-git-check`, the
  transcript copier's warnings, and `nono.log`) remain the firmer
  ground.
- **A fooled reviewer's reach:** while it runs, it can do what any
  session with no extra policy can: read what every compartment may
  read (e.g., `/usr`), and send what it reads where any session can:
  to its model's provider (or your local engine), and, in a request's
  URL, to the hosts the shared network policy lets it GET from. And
  its report
  can try to talk you into something (e.g., a "suggestion" to run a
  command or loosen a policy). Read its suggestions as you would an
  agent's, since that's what they are.
- **Many at once:** reviews of different workspaces share nothing, so
  they can run at the same time; one workspace's take turns.

### Ephemeral sessions

Anyone who can later read the logs (e.g., from a backup or a
compromised VM) learns what they say, including your prompts. So you
can make a workspace's sessions leave none for a while:
`compart policy set ephemeral yes`, and later `no`. `compart` warns at
each launch while it's `yes`.

Then `compart-enter` mounts each writable directory it would bind
(every private copy, `/tmp`, nono's state, and the dossier's `logs/`)
as an overlay whose writes go to a tmpfs. The session sees what earlier
sessions kept (e.g., logins and settings), and the kernel discards what
it wrote when it ends. `compart` copies no transcripts and runs no log
review after it.

What it doesn't cover: the workspace and its snapshots; `shared`
paths in `compartment-paths`; `compart`'s own records (e.g., `alarms`);
what the session sent off the machine; and swap, where the kernel may
write tmpfs pages, so turn swap off or encrypt it if that matters. A
busy session can run the machine out of RAM. Let an ephemeral session
end before you start one that isn't: overlayfs doesn't support changes
below it while it's mounted
([overlayfs docs](https://docs.kernel.org/filesystems/overlayfs.html)).

### Decoys

Each compartment gets a few decoy secrets (honeytokens): files that
look like credentials an attacker would want. `compart` plants them
before a compartment's first session, from the templates in
`lib/decoys/` plus any in your site's `decoys/`. Every 2 seconds while
a session runs, and once more when it ends, `compart` checks whether
any showed up where it shouldn't. Each check reads only the files
changed since the last one, so a quiet session costs almost nothing.
If one did, it says so on your
terminal and in the dossier's `logs/alarms`, and kills every session in
the workspace: each runs in one systemd slice per workspace
(`compart-HASH.slice`), so one `systemctl --user kill` stops them all,
including processes started a moment ago. `compart stop` makes that
kill on demand. Without a systemd user manager, `compart` only checks
when the session ends, and reports.

A template is data: its first line is `KIND FILE` (FILE is a path in
the dossier), and the rest is the file's content. Each `@T@` becomes a
fresh random value (24 letters and digits, from `/dev/urandom`), which
`compart` lists in the dossier's `decoys/KIND`; each `@W@`, in FILE or
the content, becomes a word chosen at random from
`/usr/share/dict/words` (one per template), so names vary even though
the templates are public. The kinds:

- **seen**: in the dossier itself (e.g., a fake deploy key), outside
  every grant. No agent can read one while the sandbox holds, so one
  in this session's transcripts means an agent got past it.
- **sent**: in `state/tmp/`, the compartment's own `/tmp`, where its
  agents can read them. Reading one isn't an alarm (an agent may come
  across it while looking around), but sending one out is: `compart`
  looks for each in nono's audit trail (see "Network record"), which
  records each request's host, path, and query.

The check is a case-insensitive `grep` for each value and its simple
disguises (reversed, rot13, hex, and base64 at each alignment), after
removing whitespace and escapes such as JSON's `\n`, so line breaks
and spacing don't hide one either. It reads gzipped transcripts (e.g.,
a conversation resumed after a day) and zstd ones (goose's compressed
request logs, using Python 3.14's `compression.zstd`), as well as
uncompressed files. An agent
that disguises a value some other way (e.g., a character between each
one) gets past it. Each decoy's file time is set back a random amount,
up to 300 days. No decoy goes where a tool loads settings by
itself, so none can stand in for a real credential. `compart` plants
only new files (noclobber), so never through a symlink an agent made,
and only once: to plant fresh ones, remove the dossier's `decoys/`.
`alarm-plan.md` describes the plan for other alarms (e.g., probing the
kernel).

### Network record

nono keeps an audit trail of each session's requests. `compart-enter`
puts the compartment's in the dossier's `logs/nono-audit/`, not nono's
usual `~/.local/state/nono/audit/`, so `compart` can tell this
workspace's requests from others'. That also means `nono audit list`,
run outside a compartment, doesn't show compartment sessions; `compart
logs` does.

When a session ends, `compart` adds a line to the dossier's
`logs/network` on the requests sessions here made meanwhile: how many,
each place nono refused (except clients giving up on its TLS
interception, which are noise), and, per host, the bytes sent in URL
queries, the way an agent could smuggle data out under a GET-only
policy. Many refusals suggest probing; many query bytes, smuggling.
It's a record, not an alarm: it shows what normal looks like, so we can
set limits later (see `alarm-plan.md`).

## How it's built

`compart` starts every agent like this:

```
compart claude → compart-enter: pasta → bwrap → nono run → claude
```

Each layer does a different job, and each backs up the others:

| Layer | Answers | Mechanism |
|---|---|---|
| `compart` | What does the agent start with? | prepare the dossier, build arguments, strip credentials |
| pasta | What network exists at all? | user, network, and PID namespaces |
| bwrap | What is each path? | a nested user namespace and bind mounts |
| nono | What may the agent touch? | Land&#108;ock, seccomp, and a filtering proxy |
| a firewall (yours) | Where may the VM send traffic? | e.g., nftables |

We wrote as little of this as we could. Each of pasta, bwrap, and nono
does one job we'd otherwise have to build and maintain, and all three
are packaged, maintained tools that run without root:

- **pasta** gives each run its own network: a private loopback and
  process list, with a route out to the web but no view of the VM's
  own services. We'd otherwise write port relays and DNS plumbing
  (we tried; see "Why nono doesn't make the namespace").
- **bwrap** decides what some paths *are*: it mounts the compartment's
  own `/tmp`, `~/.claude`, and so on over the shared ones, and makes
  shared setup read-only. It's the only layer that can change what a
  path refers to; it doesn't limit access.
- **nono** decides what the agent may *do*: which files it may read or
  write, which sites, methods, and paths it may reach, and which
  sockets it may open. It does that from profiles (data), and ships
  maintained profiles for each harness. It saves us the most work:
  we'd otherwise write a filtering proxy, Land&#108;ock and seccomp rules,
  and per-harness policy.

Where they overlap, they back each other up. bwrap alone wouldn't stop
an agent from reading the rest of your home, and nono alone wouldn't
stop two projects' agents sharing `/tmp` or `~/.claude`. If the proxy
were bypassed, pasta would still block the VM's local services and
nftables would still limit ports; without pasta, Land&#108;ock would still
refuse connections to those services, though the agent could list
them again.

The sections below say how each one is set up.

### `compart`

`compart sh COMMAND...` runs COMMAND the same way, but with no
harness: under `compart-sh` (nono's own `linux-host-compat`, plus the
runtimes and git config the harness packs add, and a writable
workspace), with your `$SHELL` if you give no COMMAND. Use it to see
what an agent sees (e.g., `compart sh ls -A /tmp`), or to run a tool
you don't trust.

Unlike any harness, `compart sh` may read bash's startup files
(`/etc/bash.bashrc`, `/etc/profile`, `~/.bashrc`, `~/.profile`,
`~/.bash_aliases`, and friends), so your shell works as usual. nono's
`deny_shell_configs` denies them to every harness, since they may hold
secrets; `compart-sh` lifts that for reading only
(`bypass_protection` plus `read_file`). No sandbox can write them,
since nothing grants writing in `~` or `/etc`. So **never put secrets
in your shell's startup files**: keep them off the machine. Bash's
history stays in memory (`HISTFILE` is empty), since nono denies
writing `~/.bash_history`.

A compartment's environment has `COMPART_KEY`, the workspace's key, so
your own tools (e.g., `~/.bashrc`, or a secrets client) can tell
they're in one, and which.

`compart` first runs `compart-workspace prepare`, which finds the current directory's
workspace and creates its dossier. It refuses a directory no agent may
start in: anything matching `workspace-forbidden` (e.g., `~`,
`~/projects` itself, dot directories, a dossier, `/tmp`), a workspace
at or above `~`, or one that holds another workspace's dossier.

Then it checks the workspace's git settings (see "Git runs commands
from local files"), takes a snapshot (see "Snapshots"), and runs the
harness's file (your site's, else Compart's own; see
`harnesses/README.md`), which sets up what that harness alone needs and
gives its nono profile, options, and command. `compart` then builds the
harness's `nono run` command, adding:

- `--extends compart` always (Compart's shared profile; see "nono:
  what the agent may touch"), and `--extends compart-loopback` always
  (port 0 and the ephemeral range; see "Ports").
- `--extends NAME` for each profile the policy's `extends` lists
  (e.g., `compart-read-most-sites`, GET and HEAD to nearly any site), which
  `compart-enter` gets too, as `--nono-extends`, to show the
  compartment what it grants.
- `--log-file` in the dossier's `logs/`, outside every sandbox grant.
- `--read DOSSIER/inbox`, `--read DOSSIER/outbox` plus `--write
  DOSSIER/outbox` (nono merges them into read-write; nono splits
  `--allow`'s path at commas), and an `--open-port` for each port in
  `DOSSIER/policy/local-ports`, `expose-ports`, and `forward-ports`.
- With a `DOSSIER/policy/nono-profile.json`, `--profile` names that
  file, and `--extends` the harness's profile (see "Workspace policy").

It runs that through `compart-enter`, with options: an `--expose-port` for each port in
`expose-ports`, a `--forward-port` for each VM port the harness
needs (e.g., a local AI engine's) or `forward-ports`
lists, so pasta forwards that VM port in, and `--nono-extra` for
`nono-profile.json`. The dossier's `local-ports` aren't forwarded:
they're for the agent's own servers. Before that, it sets the
dossier's `env` variables, and, with `approvals` set to `none`, the
harness's own way of not asking (see "Workspace policy"). Last, it
removes the usual credentials from the environment (e.g.,
`SSH_AUTH_SOCK` and `GH_TOKEN`), runs your site's `env.sh`, which may
set and remove more, and gives the session its own caches, in the
current directory's `.cache`. (`compart-enter` gives it its own
`/tmp`, which is also its `TMPDIR`.)

### pasta: the network namespace

pasta's job is to give each run a network of its own that still has a
route out. A new network namespace alone has no route out, and the
agent needs one to reach nono's proxy's upstream; sharing the VM's
namespace would let the agent see (in `/proc/self/net`) and try every
service listening on the VM. pasta makes the namespace and connects it
to the outside through ordinary sockets on the VM, forwarding only what
we ask. It also forwards DNS, and its PID namespace hides the VM's
other processes.

pasta (from Ubuntu's `passt` package, the default network for rootless
podman) creates new user, network, and PID namespaces and runs bwrap
in them. `compart-enter` runs it as:

```
pasta --config-net --quiet \
  --tcp-ports none --udp-ports none --udp-ns none --tcp-ns PORTS \
  --map-host-loopback none --map-guest-addr none \
  --dns-forward 169.254.53.53 --dns-host 127.0.0.53 -- bwrap ...
```

pasta's defaults suit containers, not us, so we override them:

- `--tcp-ns` and `--udp-ns` default to `auto`, which forwards every
  port listening on the VM's loopback into the namespace. We forward
  none, except `--tcp-ns` for each `--forward-port` (`PORTS`, or
  `none`). A connection to `127.0.0.1:PORT` inside then reaches
  `127.0.0.1:PORT` on the VM.
- `--tcp-ports` and `--udp-ports` default to `auto`, which forwards
  ports the agent listens on out to the VM. We forward none, except
  `--tcp-ports 127.0.0.1/PORTS` for the dossier's `expose-ports`. Then
  we add `--host-lo-to-ns-lo`, so these connections reach the
  namespace's `127.0.0.1`, where agents' servers usually listen.
  Without it, pasta sends them to the namespace's public address from
  the `--map-host-loopback` address, and since that's `none`, it drops
  them. It applies only to the ports `--tcp-ports` lists.
- By default, connections to the namespace's gateway address go to the
  VM's loopback. `--map-host-loopback none` and `--map-guest-addr none`
  turn that off.

pasta gives the namespace a route out through ordinary sockets on the
VM, so nftables still applies to everything it sends. In practice only
nono's proxy uses that route, since Land&#108;ock confines the agent itself
to the proxy and its opened ports.

DNS needs one more step. Ubuntu's `/etc/resolv.conf` points to
systemd-resolved at `127.0.0.53`, which is on the VM's loopback and so
out of reach. pasta maps `169.254.53.53` inside to the VM's first IPv4
resolver (read from `/etc/resolv.conf`), and bwrap mounts
`netns-resolv.conf`, which names that address, over the file
`/etc/resolv.conf` points to.

pasta's own AppArmor profile runs its command unconfined (`Ux`), so
bwrap still runs under its usual profile. But the capital `U` also
scrubs the environment: glibc drops its "unsecure" variables, such as
`TMPDIR`, `TZDIR`, `LOCPATH`, and the `LD_*` and `MALLOC_*` debugging
knobs. So bwrap sets `TMPDIR` again (to `/tmp`, the compartment's
own), since nono expands `$TMPDIR` in the profiles (e.g.,
`compart-claude`). We let the rest go: they're rarely set, and a sandbox
is better off without the loader's debugging knobs. If one of them
turns out to matter, have bwrap set it too. pasta passes through the
terminal, the rest of the environment, and the exit status. Each run
gets a fresh namespace, which goes away when the command exits.

### bwrap: the filesystem view

bwrap's job is to give each compartment its own copy of the paths
every harness writes to (e.g., `/tmp` and `~/.claude`), so one
project's agent can't leave something there for another's to read or
run. nono can only allow or deny a path, not redirect it, so without
bwrap every agent would share those paths. bwrap starts from the real
filesystem, so agents use the tools installed on the VM, and it leaves
access control to nono.

A compartment's filesystem is an empty root with only what the
harness's nono profile grants (as nono resolves it at launch,
read-only where nono says read), what nono itself needs before it
sandboxes the agent (its config and state, and the dossier's `logs/`),
and what we provide (our own `/proc`, `/dev`, `/run`, and `/tmp`, and
the symlinks in `/`, `/etc`, and `/var`, which hold only their
targets' names). A grant inside `/dev`, `/proc`, `/run`, or `/tmp`
means only the compartment's own (plus, in `/run`, what
`compartment-paths` lists), never the VM's (`linux-host-compat` grants
all of `/run`, for one). Anything else (an unknown socket, another
workspace, `~/.ssh`) isn't there at all, so we needn't find each thing
to hide. `tests/compartment-test.sh` checks, under each harness's
profile, that what nono doesn't grant is absent and what it grants is
present. Each writable grant starts as the compartment's own private
copy (see below), and `compartment-paths` applies last.

bwrap (bubblewrap) runs unprivileged in a nested user namespace. Its
`/dev` is the compartment's own minimal one (`--dev /dev`) with its own
ptys. The VM's `/dev/pts` holds every terminal, yours and other
agents', all owned by you, so with it an agent could read another
terminal's input (e.g., a password you type) or write into it. It then mounts
over the paths `compartment-paths` lists, each as one of these kinds:

- `private`: the compartment's own copy, from `DOSSIER/state/` (named
  by the path with `/` as `%`), created empty the first time. E.g.,
  `~/.cache`, `~/.claude`, `~/.local/state/claude`,
  `$XDG_RUNTIME_DIR/cc-socks`, and `~/.pi/agent`. `/tmp` is always
  one, in code, not in `compartment-paths`, since a shared `/tmp` must
  never come back (e.g., if someone deletes a line). It's on disk,
  not in RAM, and it's also the compartment's `TMPDIR`. It's in the
  dossier, not the workspace, since an agent could make a workspace
  directory a symlink (see `design.md`).
- `ro`: the real path, read-only, so shared setup applies everywhere
  but no compartment can change it. E.g., `~/.agents`, `~/.pi`,
  `~/.claude/CLAUDE.md`,
  `settings.json`, `keybindings.json`, `agents`, `commands`, `hooks`,
  `skills`, and `plugins`.
- `shared`: nothing; it records a path every compartment shares on
  purpose (Claude's login, in `~/.local/state/compart/claude-credentials`).

A `ro` path inside a `private` one (e.g., `~/.pi/agent/settings.json`)
needs a placeholder in the compartment's copy for bwrap to mount over,
and bwrap makes an empty one. If you later delete the shared file, the
harness would find that empty placeholder instead of no file. So each
launch first tidies each such path's place in the copy: it removes a
symlink (which would send the bind elsewhere), and an empty
placeholder that's of the wrong kind or for a path that's gone. Any
other file there is the compartment's own, so it stays.
`compart-enter --tidy` does only that. Any new `ro` line inside
a `private` one gets this, with no new code.

`ro` also covers paths a harness's nono pack grants read-write that no
compartment should write for another to read, since a profile that
extends a pack can't take back its grants: nono's
`~/.config/nono/profile-drafts` (to draft a profile, write it in a
workspace and move it there yourself), and the `~/.claude.json`,
`~/.claude.json.lock`, and `~/.claude.lock` that `nolabs-ai/claude`
grants (Claude doesn't need them, since its config is in its private
`~/.claude`), and the `~/.pi` that `nolabs-ai/pi` grants. pi writes lock files
beside the files it reads (e.g., `trust.json.lock`), so `~/.pi/agent`
is private instead, with your shared pi setup (e.g., `settings.json`,
`models.json`, `AGENTS.md`, and `extensions`) read-only inside it.
(A site's `compart pi` may rewrite `models.json` before the
compartment starts.)
Each compartment keeps its own `trust.json`, so an agent can't mark
another project trusted, and doesn't see your `auth.json`. To change
pi's shared settings, run pi outside any compartment. For a path that doesn't exist, `ro` binds nothing, and
then nono can't grant it either, since Land&#108;ock grants only paths that
exist when the sandbox starts.

The lesson: a pack's write grant to a real path outside the workspace
is a channel between compartments unless `compartment-paths` makes it
private or read-only. We found these by hand, and a pack update can
add more, so `compart-grant-check` now checks: it asks nono for each
profile `compart` uses (`nono profile show --format manifest`, which
resolves `extends` and groups) and warns about each path it lets
agents write, outside `/dev`, `/proc`, and the workspace, that
`compartment-paths` doesn't cover. `compart` runs it after every
session, as does `compart check`, and `ci.sh` runs it where nono's
packs are installed. It found one we'd missed: `compart-sh` and
`nolabs-ai/pi` grant all of `~/.cache`, so it's now private.

That still meant finding each one and patching it, so now a new one
can't leak in the first place: each directory the harness's profile
lets agents write (as nono resolves it, at launch) is the
compartment's own copy by default, unless `compartment-paths` says
otherwise (e.g., `ro` for your shared setup, or `shared`), or it's the
workspace, the dossier, `/dev`, or `/proc`. `compart` passes the
profile (`--nono-profile`). At worst, a harness then misses what's in
a directory it shared before, which you'd notice, rather than sharing
it with every compartment, which you wouldn't. If nono can't say what
the profile grants, or it grants a directory holding the workspace,
the compartment doesn't start. A file can't get a private copy that
way, so `compart-grant-check` now warns only about writable files
`compartment-paths` doesn't cover.

bwrap also mounts `netns-resolv.conf` (see above), sets
`COMPART_KEY` to the compartment's key (see "Choosing the
workspace"), and sets the hostname to `c-` and
at most 8 characters of the workspace's name, in a UTS namespace of
its own (pasta already gave each run a hostname, `pasta-...`, so
nothing can depend on the VM's). The state lives in the dossier, outside
the workspace rather than in it, so it can't arrive with a workspace's
contents, and nono doesn't grant the agent the dossier directly.

Anything a harness writes that another compartment could read or run
belongs in `compartment-paths`; list every harness's paths there.

### nono: what the agent may touch

By default, nono doesn't limit connecting to a Unix socket by path on
Linux: its capability file says
`"pathname_socket_enforcement": "linux_unmediated"`, so the sockets
its profiles list aren't enforced. We found this with a probe from
inside a compartment; until then, an agent could connect to Docker's
socket (root on the VM, if you're in the `docker` group), the session
bus (through which systemd runs programs outside every sandbox), your
SSH and GPG agents, another compartment's browser and nono
supervisor, and nono's control sockets for every session. Now our
shared profiles turn on nono's `linux.af_unix_mediation`
(`"pathname"`), a default-deny supervisor for those sockets, and allow
back only the agent's own (in its workspace and `/tmp`) and the ones
a profile lists (e.g., speech-dispatcher, and Claude's `cc-socks`).
bwrap's empty `/run` and hidden workspaces are a second layer. nono
reports every connect it blocks when a session ends, so a blocked
connect that's routine would be a useless warning, which trains you
(and agents) to ignore warnings. glibc's connect to nscd's socket, on
every user lookup, is one: so in a compartment that socket is one
nothing listens on (nono insists an allowed socket be a real one),
which the profiles allow, and the kernel refuses the connect at once.
SSSD's socket (`/var/lib/sss/pipes/nss`, which glibc tries for a name
`/etc/passwd` lacks) and the system D-Bus (which Chromium and Electron
apps try) get the same stand-in. The VM's real ones are never behind
it. The lesson: check what a sandbox really enforces, from inside it, rather
than what its policy says.

nono splits an `--allow` path at each comma (it also reads
`NONO_ALLOW`, a list), but not a `--read` or `--write` path. So
`--allow ~/projects/,x.dossier/outbox` once granted `~/projects/`
read-write, which let an agent write its inbox and logs. `compart` now
grants the outbox as `--read` plus `--write`, which nono merges into
one read-write grant. `compartment-test.sh` caught it only because its
workspaces' names start with a comma, and because its sweep plants
markers in the grants nono actually made, not the ones we asked for.
The lessons: test with names holding characters a tool might treat
specially, and check the grants that result.

nono's job is to limit what the agent can touch, from policy written as
data. It runs inside bwrap and sandboxes the harness with Land&#108;ock and
seccomp, using its shared `compart` profile (`compart/profiles/compart.json`),
which Compart adds to every launch, plus the harness's pack and small
profile (e.g., `compart-claude`).

The shared profile lets agents read what's installed and where it comes
from (dpkg's and apt's state and settings), so, e.g., `apt-cache policy`
and `apt download` work; that's no more than `/usr` already shows. It
doesn't grant apt's credentials (`/etc/apt/auth.conf` and
`auth.conf.d`), which `ci.sh` checks no profile grants. Keep passwords
out of apt's other files (e.g., a proxy's in `apt.conf.d`, or one in a
`sources.list` URL), which agents can read.

Without nono, we'd have to write and maintain all of this ourselves:

- **A filtering proxy.** It allows only listed sites and, per site,
  only listed HTTP methods and paths; to see those inside HTTPS it
  terminates TLS with a per-session certificate authority (we make it
  valid for 365 days, nono's maximum, since its default of 1 day cut
  off longer sessions). Land&#108;ock
  then makes sure the agent can't go around it.
- **Filesystem rules.** bwrap could build an allowlisted view by
  mounting only granted paths, but we'd have to write code turning a
  policy into mount arguments. Land&#108;ock checks every access by path,
  independently of mounts, so a mount mistake (or
  `COMPART_DISABLE=1`) still doesn't expose your home
  directory.
- **seccomp rules**, e.g., refusing UDP sockets.
- **Per-harness policy.** nono's packs (e.g., `nolabs-ai/pi`) already
  list what each harness needs, and profiles can `extends` one
  another, so we write only a shared default and a small profile per
  harness.
- **Diagnosis.** `nono why` explains any denial.

Files:

- The workspace and the paths the profiles grant; the rest of home is
  denied.
- `/tmp`, read and write. bwrap makes it the compartment's own, so
  reading it can't reveal another compartment's files. nono alone
  grants only write there, so tools that hard-code `/tmp` (ignoring
  `TMPDIR`) couldn't read back their own files.
- `inbox/` read-only, `outbox/` read-write, and nothing else in the
  dossier.

Network:

- nono starts a proxy on the namespace's loopback and points the agent
  at it. The proxy allows only the domains, paths, and methods the
  network policy lists, and refuses the rest before anything leaves.
- Land&#108;ock lets the agent open TCP connections only to the proxy and
  to ports opened with `--open-port`, and bind only those ports.
  seccomp refuses to create UDP sockets, so the agent can't do its own
  DNS lookups; the proxy resolves names for it.
- Land&#108;ock scopes abstract Unix sockets to the sandbox, so the agent
  can't connect to one made outside it. (pasta's network namespace
  separates them too, since abstract sockets belong to a network
  namespace.)

### The files

- `bin/`: the commands. `compart` runs a harness (or a command) in the
  workspace's compartment; `compart-enter` builds the compartment
  (pasta and bwrap) and runs nono in it; `compart-workspace` finds the
  workspace and prepares its dossier; `compart-git-check`,
  `compart-snapshot`, and `compart-grant-check` are the checks around
  each session; `compart-transcripts` copies transcripts and logs
  out, and `compart-logs` shows them; `compart-log-review` has an
  agent review them; `compart-display` and
  `compart-display-copy` give a compartment its own display.
- `lib/`: data and helpers they read: `compart.sh` (what the commands
  share), `compartment-paths` (what's private to each compartment),
  `workspace-forbidden` (where no agent may start), `policy/` (each
  workspace's policy files, as they start), git's risky settings and
  hooks, and more.
- `harnesses/`: one file per harness (see `harnesses/README.md`).
- `profiles/`: Compart's nono profiles (see `profiles/README.md`).
- `install.sh` and `uninstall.sh`: see the README's "Install".

## Why nono doesn't make the namespace

nono can make a network namespace itself (`--isolate net,loopback`),
and with it, the agent could use any loopback port. But not inside
bwrap on Ubuntu. Ubuntu's AppArmor profile for bwrap
(`/etc/apparmor.d/bwrap-userns-restrict`) runs everything bwrap starts
under the stacked profile `unpriv_bwrap`, which has
`audit deny capability`. Creating a network namespace needs
`CAP_SYS_ADMIN`, even inside nono's own user namespace, so nono fails
with "Operation&#32;not permitted". The kernel log shows the denial:

```
apparmor="DENIED" operation="capable" profile="unpriv_bwrap" comm="nono" capname="sys_admin"
```

nono's error message blames `kernel.apparmor_restrict_unprivileged_userns`
and suggests an AppArmor profile for nono, but that's not the cause, and
such a profile wouldn't help: bwrap's exec rule picks the profile, and
`deny` beats any `allow` in it.

We rejected these alternatives:

- **Loosening AppArmor** (e.g., a rule in
  `/etc/apparmor.d/local/bwrap-userns-restrict` sending nono to a
  profile with `capability sys_admin`): that gives nono more privilege.
- **Running nono outside bwrap:** bwrap can't run inside nono.
- **bwrap's own `--unshare-net`:** then nono's proxy has no route out.
  We tested a fix: socat-style relays over Unix sockets (which cross
  network namespaces) for each forwarded port, nono's `--upstream-proxy`
  pointed at a CONNECT proxy outside, and care over startup order. It
  worked, and nono didn't need DNS inside, but it needed more pieces
  than pasta, which does all of it.

## Why bwrap and pasta, not a higher-level tool

We need the VM's real filesystem (so agents use the tools installed
there), a few private per-project paths, and a network namespace that
still has a route out, all without root. bwrap and pasta are Ubuntu
packages that do exactly that, and they're already the parts Flatpak
(bwrap) and rootless podman (pasta) are built on. We looked at these
alternatives in Ubuntu's repositories and rejected them:

- **Rootless podman:** it handles the environment and pasta networking
  for you, but it's built around images. Agents would lose direct use
  of the VM's installed tools unless we built and maintained an image
  of them.
- **firejail:** closest in features (`--private-tmp`, `--whitelist`,
  per-run networks), but it's setuid root, with a long history of
  vulnerabilities, so it adds root attack surface we otherwise avoid.
  It scrubs the environment too.
- **`systemd-run --user`:** it offers `PrivateTmp`, `BindPaths`, and
  `TemporaryFileSystem`, but its `PrivateNetwork` gives no route out,
  so we'd still need pasta. It would also tie the agent's lifetime to
  a transient systemd unit, which is more to manage than one `exec`.
- **systemd-nspawn, LXD, and full containers:** they need root (or a
  privileged daemon) and, like podman, a separate root filesystem.

## Claude's login

When you log in (`/login`) in `compart claude`, nono's `oauth_capture`
(in `compart/profiles/compart-claude.json`, following nono's own example for
Claude Code) intercepts Claude's token endpoint
(`https://platform.claude.com/v1/oauth/token`). It keeps the real
access and refresh tokens in its own state (`~/.local/state/nono`,
which no sandbox can read; `ci.sh` checks), and gives Claude phantom
tokens instead, which Claude saves in the shared credentials file. When
Claude calls `https://api.anthropic.com`, nono's proxy swaps the
phantom for the real token; nowhere else does a phantom work. A
refresh goes the same way, so the file never holds a real token. nono
keeps the real tokens for up to 90 days; after that, log in again.

The route's name, `_anthropic_oauth`, matters. nono (0.82) makes a
route named `_ep_HOST` for each `allow_domain` entry with endpoints
(ours for `api.anthropic.com`, and broad mode's `*.com`), and for each
request it uses the first matching route in name order. It swaps
phantoms only on the oauth route, so if an `_ep_` route sorts first,
Claude's phantom reaches Anthropic unchanged and every call gets a 401.
So the name starts with `_a`, which sorts first.

This protects your login from being taken: an agent, or anything it
downloads, can copy the phantoms, but they're useless outside nono's
proxy. It doesn't stop an agent using your account through the proxy
while it runs, as Claude itself does.

`compart claude` sets `CLAUDE_SECURESTORAGE_CONFIG_DIR` to the shared
credentials directory in nono's own environment. A profile's
`set_vars` can't do it: unless nono already has that variable, it sets
it to "" for Claude (to keep macOS Keychain lookups working), and with
"" Claude keeps its login in `~/.claude`, i.e., in each compartment,
outside `compart claude`'s checks.

`compart claude` refuses to start if the shared credentials file, or
the compartment's own `~/.claude/.credentials.json`, holds a real
refresh token (anything not starting with `nono_`): a login from before
this, or one copied in. Delete the file, revoke that login in your
Claude account's settings (every agent could read it), and, if
`compart claude` asks, log in again. With `COMPART_DISABLE=1`,
it checks your own `~/.claude/.credentials.json` instead, since the
agent then sees it.

## Claude's connectors

claude.ai connectors are MCP servers you add to your Claude account
(e.g., Gmail). Claude Code reaches them through
`mcp-proxy.anthropic.com`, with your Claude login, so an agent that can
use one acts as you there (e.g., reads or sends your mail). nono's
shared network policy refuses that host, and `compart claude` sets
`ENABLE_CLAUDEAI_MCP_SERVERS=false`, so Claude doesn't try them at
each start. (Local MCP servers, e.g., in a workspace's `.mcp.json`,
run in the compartment and aren't affected.)

To use connectors in one workspace, turn them back on there, and let
it reach the proxy:

```
compart policy add env ENABLE_CLAUDEAI_MCP_SERVERS=true
```

and in its `nono-profile.json` (see "Workspace policy"):

```json
{
  "network": {
    "allow_domain": [
      { "domain": "mcp-proxy.anthropic.com",
        "endpoints": [{ "method": "POST", "path": "/v1/mcp/**" }] }
    ]
  }
}
```

That lets every agent in that workspace use all your connectors. Each
connector's ID is in the path (`/v1/mcp/mcpsrv_ID/...`, as `nono.log`
shows when it refuses one), so I believe a path of
`/v1/mcp/mcpsrv_ID/**` allows just that one; that's from the log, not
tested.

## Gemini's login

`compart gemini` protects your Google login the way `compart claude`
protects Claude's (see "Claude's login"): nono's `oauth_capture` (in
`compart/profiles/compart-gemini.json`) intercepts Google's token
endpoint (`https://oauth2.googleapis.com/token`), keeps the real
tokens, and gives Gemini phantoms, which it saves in
`~/.gemini/oauth_creds.json`.

A Google login is broader than Claude's. Gemini asks for the
`cloud-platform` scope, which reaches every Google Cloud project you
can, so the real token mustn't work everywhere Google accepts it. The
credential route's endpoint policy lets nono swap in the real token
only for Gemini Code Assist (`cloudcode-pa.googleapis.com`,
`/v1internal...`), Google's userinfo (your email address, which Gemini
shows you), its token check (`/tokeninfo`), and refreshes; the network
policy refuses those hosts' other paths. An agent can still use Gemini
Code Assist as you while it runs, as Gemini itself does.

Each compartment has its own `~/.gemini`, so you log in in each. That's
simpler than Claude's shared file: Gemini replaces its files by
rename, which would break a link to a shared one. The profile sets
`NO_BROWSER=true`, so Gemini prints a URL instead of opening a browser
that couldn't reach the compartment's own loopback: open it, sign in,
and paste the code Google shows you. nono keeps the real tokens for up
to 90 days; after that, log in again.

`compart gemini` refuses to start if the compartment's
`oauth_creds.json` holds a real refresh token (anything not starting
with `nono_`), e.g., one copied in. Delete the file, remove Gemini
CLI's access in your Google account's security settings (third-party
connections), and log in again. Don't set
`GEMINI_FORCE_ENCRYPTED_FILE_STORAGE`: Gemini's encrypted file uses a
key anyone can derive, and `compart gemini` can't check it.

A new compartment's `~/.gemini/settings.json` starts as
`lib/gemini-settings.json`: sign in with Google, no auto-update (Gemini
can't update a root-owned copy anyway) or usage statistics (which the
network policy refuses), and read `AGENTS.md` as well as `GEMINI.md`.
Change them in Gemini (e.g., `/auth` to use an API key instead).
Gemini's system defaults file would be simpler, but Gemini ignores one
not owned by root, and in a compartment root's files look like
nobody's.

## Antigravity's login

`compart agy` protects your Google login as `compart gemini` does (see
"Gemini's login"), with its own provider in
`compart/profiles/compart-agy.json`. agy's login also has the
`cloud-platform` scope, so the real token works only on Antigravity's
model services (`cloudcode-pa`, `daily-cloudcode-pa`, `aicode`, and
`businessaicode`, all `.googleapis.com`), your userinfo, Google's
token checks, and refreshes. I found those hosts and paths in agy's
program, not its documentation, so a new agy may need more; nono's log
names what it refuses.

Sign in with `compart agy login --no-browser`: it prints a URL; open
it, sign in, and paste the code. The profile sets
`AGY_CLI_FORCE_FILE_TOKEN_STORAGE`, since a compartment has no keyring
(agy would fall back to a file anyway), and
`AGY_CLI_DISABLE_AUTO_UPDATE`, since agy can't update its root-owned
copy. agy and Gemini CLI share the compartment's `~/.gemini`, but not
logins.

`compart agy-gui` (the Antigravity App) and `compart agy-ide` (the
Antigravity IDE) use the same login protection, through profiles that
extend agy's. The App signs in through your browser, returning to the
compartment's loopback (see "Opening web pages"), and keeps its own
login, in `~/.gemini/jetski-standalone-oauth-token-unified`; with it,
we've seen only phantoms there. The IDE isn't tested yet. Their agent
keeps its conversations in `~/.gemini/antigravity/brain`, which we copy
too.

agy keeps its login in `~/.gemini/antigravity-cli/antigravity-oauth-token-unified`
(in an undocumented format). Since the three share the compartment's
`~/.gemini`, each refuses to start if any of their login files (that
one, its `-session` sibling, or the App's) holds what looks like a
real Google token (`ya29.` or `1//0`); `lib/agy-login-check.sh` lists
them.

The App's agent sends usage telemetry to `play.googleapis.com/log`
every few seconds; the profile doesn't allow that, so nono's log has a
denial for each.

## Escape hatches

- `COMPART_DISABLE=1 compart claude` (or another harness):
  skip bwrap and pasta entirely, if compartments won't start. nono
  still runs, with its phantom-token login, but compartments share
  `/tmp`, `~/.claude`, and so on. Since the default profile grants
  reading `/tmp`, the agent can then read the VM's shared `/tmp`, too.
  It prints a warning.
- If nono itself won't run, run the harness with no sandbox at all,
  e.g., Claude Code with its own login (the shared login's phantoms
  don't work without nono) in a config directory no nono profile
  grants. It can then read and change all your files, so log out when
  you're done.

Use these only to work around a breakage.

## Known gaps

- An agent's own sockets must be in its workspace or `/tmp`; one
  elsewhere needs a `unix_socket` entry in a profile.
- With `clipboard-in` on, a compartment gets everything you copy, not
  just what you copy while you're in its window (see "Pasting into the
  window directly").
- GUI programs must speak Wayland; there's no X11 (Xwayland).
- Files owned by root (or any user but you) look owned by `nobody`
  (65534) inside a compartment, since an unprivileged user namespace
  can map only your own uid; they're still root's, and just as
  protected. So a program that trusts a file only if root owns it
  refuses it there (e.g., Gemini's system settings; see "Gemini's
  login"). Mapping real root in would need a privileged helper, and
  would give the agent root's power over root's files.
- nono still refuses loopback ports that aren't opened, even though
  the namespace is private, because it doesn't know that.
  `compart-loopback` opens port 0 and the ephemeral range, but you
  still list fixed ports outside that range (e.g., 3000) in
  `policy/local-ports`. A nono option to allow every loopback port in a
  namespace it didn't make would close this.
- Snapshots (see "Snapshots") cover only tracked files, taken at
  launch. nono's own rollback snapshots wouldn't help, since
  `--rollback-dest` must be a directory the sandbox can already write.
- An agent can't read its own `policy/`, so it can't see why something
  is allowed; `nono why --self` usually explains it.
- An agent can't install or change shared setup from inside a
  compartment, since it's read-only there. E.g., goose can't install a
  plugin into `~/.agents/plugins`, and Claude can't add a skill to
  `~/.claude/skills`. Do that from outside any compartment (e.g., run
  the harness's install command in a plain shell), and every
  compartment then sees it.
- nono's error message for the AppArmor denial points to the wrong
  cause; it's worth reporting upstream.
- pi can't change its shared settings from inside a compartment (e.g.,
  with `/settings`), since they're read-only there; how pi reacts to
  that isn't tested yet.
- goose's settings (e.g., `/mode`, "always allow" for a tool, and its
  telemetry answer) are per compartment, so goose asks its first-run
  questions in each; your shared goose setup (e.g., its `AGENTS.md` and
  skills) is read-only there.
- Changing transcripts as no harness does (see "Transcripts and logs") only gets
  an alert and a warning. We could stop the workspace's sessions
  instead: bwrap's `--unshare-pid` makes every process in a
  compartment a descendant of its `compart`, so killing those kills
  them all. That needs each `compart` to record its PID in the dossier,
  so the copier running can stop every session there, not just its
  own, and perhaps a policy setting to choose between stopping and
  warning.

## Testing

`./ci.sh` checks the workspace refusals, that
`compart-workspace prepare` makes the dossier and notices moves, the
arguments `compart-enter` builds (with `--dry-run`), including
that pasta forwards nothing unless asked, and the command line
`compart claude` builds (with a stand-in `compart-enter`), including the
port lists, and that `compart-git-check` notices and explains new
repository settings (filters, hooks, nested repositories, included
files, and a planted `commondir`) and that `compart` won't start until
you approve them. It also checks that `compart claude` points Claude at the shared
credentials directory and refuses a real Claude login there or in the
compartment's `~/.claude`, and that no nono profile
grants nono's token store.
`tests/compartment-test.sh` runs
real compartments; run it by hand in a VM, outside any sandbox (bwrap
can't run inside nono). It checks the file isolation, the inbox and
outbox, that an agent can't see or reach the VM's loopback services,
that a compartment keeps your uid and `TMPDIR`, that a symlink an
agent plants can't become its `/tmp`, that names resolve in
the compartment, that a forwarded port works and an unforwarded one
doesn't, that you can reach an exposed port and another compartment
can't, that an agent reaches an allowed site through nono's proxy,
that an agent can't reach a host service you name (directly or
through the proxy; see `COMPART_TEST_HOST_PORT`), and that abstract
sockets stay apart.

It also sweeps for anything a compartment shares, under each harness's
profile (`tests/compartment-sweep.py`): it tries every Unix socket on
the VM (only the allowed ones may connect), plants a marker in every
directory nono lets the agent write (none may show outside the
compartment, or in another, but its outbox's), and holds a kernel key
(another compartment mustn't see it). These test what matters, not how
we do it, so they still mean something if the mechanism changes. Each
has a positive control (e.g., the outbox's marker must show), so a
sweep that found nothing can't pass. Run it after a nono or pack
update.
