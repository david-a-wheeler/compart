# Compart's assurance case

This argues why Compart meets its security requirements: what it
promises (section 1), against whom (section 2, the threat model), the
components it's built from (3), where its trust boundaries are (4), how
each requirement is met and how we know (5), how its design follows
secure design principles (6), how it counters common implementation
weaknesses (7), how it's verified (8), and what risks remain (9). It
describes Compart as it is now. It links to the details rather than
repeating them: `compartments.md` says how each mechanism works,
`design.md` why each decision was made, and `profiles/README.md` what
the profiles grant and the exposures we can't avoid.

The top claim: **an AI agent that Compart runs can affect only its own
workspace, what that workspace's policy lets it reach, and what you
choose to do with its output; it can't read or change another
workspace, take the credentials Compart keeps from it, or quietly plant
something that runs outside its sandbox**, as long as the assumptions
in section 2.4 hold, and apart from the residual risks in section 9.

## 1. Security requirements

What Compart promises, for each agent it runs (an agent is the
harness, e.g., Claude Code, and everything it runs):

- **R1. Separation between workspaces.** An agent can't read or
  change another workspace, another compartment's private state
  (e.g., its `/tmp` or `~/.claude`), or another workspace's dossier.
- **R2. Integrity outside its compartment.** An agent can't change
  your shared setup (e.g., `~/.agents` or `~/.claude/settings.json`),
  Compart itself, its own dossier's policy, logs, or approvals, or
  anything else outside its workspace, private state, and outbox,
  except what `lib/compartment-paths` shares on purpose (only Claude's
  login, which holds only nono's phantom tokens).
- **R3. No credentials.** An agent can't read the credentials Compart
  knows of: those it removes from the environment, and credential
  files, none of which the profiles grant (but the exposures
  `profiles/README.md` lists). It can't use your SSH or GPG agent, and
  can use your Claude login only through nono's proxy while it runs.
- **R4. Network containment.** An agent can't reach the machine's local
  services, except the ports you or its harness forward to it, and
  reaches other machines only through nono's proxy, as the network
  policy allows: with `compart-read-most-sites` in the workspace's
  `extends` policy, GET and HEAD to nearly any site; without it, a narrow
  allowlist; plus whatever other profiles `extends` lists; and either
  way, its model provider and the few writes the policy names
  (`profiles/README.md`).
- **R5. Separation from your session.** An agent can't reach your
  desktop (other windows, input, or what's on your clipboard), your
  other terminals, the machine's other processes, or kernel keys
  another compartment holds. As the workspace's policy allows, it can
  replace your clipboard's text (`clipboard-out`, on by default) and
  read it (`clipboard-in`, off by default, and then never a password
  manager's secret), only as text. It also gets the text you choose to
  paste in (`compart paste-in`).
- **R6. No quiet escape through git.** An agent can't make git run a
  command, or send your push somewhere new, the next time you run git
  in its workspace, without your approving it first.
- **R7. Recovery and accountability.** You can undo an agent's damage
  to the files git tracks in the workspace (if its top is a git
  repository), and its sandbox's log is out of its reach.

What Compart deliberately doesn't promise (see section 9 for why):

- Keeping an agent from damaging its own workspace (beyond R7's
  snapshots), or from misusing what its policy grants.
- Keeping data the agent can read from leaving, when its workspace's
  network is broad (`compart-read-most-sites`).
- Availability: CPU, memory, disk, or model quotas.

## 2. Threat model

### 2.1 Assets

Roughly in order of how bad their loss would be:

1. Your credentials: tokens, keys, passwords, and logins.
2. Your other workspaces, and their dossiers.
3. Code you run outside any sandbox later: git's settings and hooks,
   your shared harness setup, and Compart itself.
4. The machine's local services (e.g., a database, sshd, Docker's
   socket, the session bus) and other machines on its network.
5. Your desktop session and terminals.
6. The workspace itself, and the record of what happened there.

### 2.2 Adversaries

- **A1. A rogue agent.** The main one: an agent running arbitrary code,
  as you, inside its compartment, whether from its own mistakes, a
  compromised model or harness, or instructions it read (prompt
  injection from a web page, an issue, a dependency, or a file). We
  assume it's as capable as a skilled attacker with a shell in the
  compartment, and that it can act across sessions (e.g., plant
  something in one, and wait for the next, or for you).
- **A2. Malicious workspace contents.** Files that arrive with the
  workspace before any session (e.g., a cloned repository, its `.git`,
  or its dependencies), aimed at the agent or at you.
- **A3. Another session in the same workspace**, running at the same
  time, controlled by A1; e.g., racing Compart as it starts a new one.

Not adversaries here: you, anyone who already has a shell as you
outside every sandbox, and root.

### 2.3 What the adversary controls

Everything an agent can write, which Compart and you must treat as
hostile: the workspace's files (including every `.git` in it, and the
names of its files), its private state (e.g., its `~/.claude` and
`/tmp`), its outbox, the Claude credentials file (which holds only
phantom tokens), its network requests, its exit status, what it
writes to your terminal, and text it copies out of its display.

### 2.4 Assumptions

- **A single-user machine, ideally a VM.** Everything runs as you, on
  one kernel; the VM (or the machine's other users' absence) is the
  next boundary.
- **The kernel and Compart's components (section 3) work as
  documented**, where Compart's tests don't check them directly.
- **No long-lived secrets in the environment** beyond those Compart and
  your site's `env.sh` remove, and none in files the profiles grant
  (see `profiles/README.md` for the known ones, e.g., `~/.gitconfig`).
- **Compart is installed as `install.sh` installs it**: its code owned
  by root, your site's files writable only by root, and git's safety
  settings in your login environment.
- **You run a workspace's code only in its compartment** (e.g.,
  `compart sh make test`), and check before you run git there after a
  session you didn't watch (`compart check`, which Compart also runs).
- **You read what an agent gives you** (its outbox, and its commits)
  before you trust it.

### 2.5 Out of scope

- Kernel exploits (the VM is the boundary for those). A bug in one of
  Compart's components (section 3) is in scope, in that Compart's
  design should limit what it can do, but its fix belongs upstream.
- An agent misusing what it's legitimately granted: its workspace, its
  model provider, GET requests to the web when its network is broad,
  and
  ports you forward to it.
- Denial of service against the machine.
- Your approving a risky change, or a hook, without reading it.

## 3. Components

Compart relies on three external components to do the actual
confining. Compart itself decides what goes where (the policy), sets
them up for each session, and checks around each session. We use them
because each does its job better than code we'd write: each is
maintained by people who know that job, is widely used, and would be
far more code for you to review if we wrote it ourselves (`design.md`,
"Combine existing tools; don't write a sandbox"). Each subsection says
what the component does for Compart, and then how Compart limits the
damage a bug in it could do.

### nono: the sandbox

What it does for Compart:

- **Limits the agent's files** to what the profile grants, with
  Land&#108;ock, checked by the kernel on every access by path. This is
  the core of R1 (other workspaces), R2 (your setup and the dossier),
  and R3 (credential files).
- **Limits the agent's network** (R4). Land&#108;ock allows TCP
  connections only to nono's proxy and the ports Compart opens, and
  seccomp refuses UDP sockets, so the agent can't do its own DNS or go
  around the proxy. The proxy looks up a name only after the policy
  allows it, so a refused name never reaches DNS.
- **Enforces the network policy** with its proxy, which allows only
  listed hosts and, per host, listed methods and paths, and refuses
  known exfiltration sinks. It terminates TLS with a per-session
  certificate authority, so it can see paths and methods inside HTTPS
  (R4; and, by allowing only git's fetch, part of R6).
- **Mediates Unix sockets by path** (R3, R4, R5), so the agent can't
  reach your SSH or GPG agent, Docker, or the session bus, and
  **scopes abstract sockets** to the sandbox.
- **Keeps Claude's real login** (R3): it captures the real tokens and
  gives Claude phantoms that work only through its proxy.
- **Supplies each harness's needs** as maintained profiles (packs,
  e.g., `nolabs-ai/claude`), which Compart's profiles combine with the
  shared policy through `extends`; and explains denials (`nono why`).
- **Writes the session's log** (R7), which Compart puts in the dossier.

How Compart limits the damage a bug in nono could do: bwrap's view and
pasta's namespace cover the same files and network; Compart turns on
nono's Unix-socket mediation, which is off by default; it checks every
pack's grants after each session (`compart-grant-check`); and
`compartment-test.sh` tests what nono actually enforces, which is how
we found that its sockets were unmediated by default.

### bubblewrap (bwrap): the compartment's view

What it does for Compart:

- **Gives each compartment its own copy of what it may write** (R1).
  nono grants real paths, so on its own, every agent granted
  `~/.claude` (say) would share one; bwrap binds each compartment's
  own copy (from its dossier) there instead. Starting from an empty
  root, it binds in only what nono grants, so another workspace or
  dossier isn't there at all.
- **Makes shared setup read-only** (R2) even where a pack grants it
  read-write, which nono can't take back once a pack grants it.
- **Gives each compartment its own `/dev`** (only its own ptys), `/run`
  (no service sockets), `/tmp`, `/dev/shm`, and PID namespace (R1, R5).
- **Maps you back to your own uid**, and gives the compartment a
  hostname that names it.

Why bubblewrap: it runs unprivileged, it's small and widely used (e.g.,
by Flatpak), and Ubuntu's AppArmor rules allow it, while nono can't
make these namespaces itself here (`compartments.md`, "Why nono
doesn't make the namespace").

How Compart limits the damage a bug in it (or in what Compart asks of
it) could do: Land&#108;ock still checks every access by path, so a
mount that shows too much still doesn't expose your files.

### pasta (from passt): the network namespace

What it does for Compart:

- **Gives each run its own network namespace** (R4, R1), with its own
  loopback, so the machine's local services and other compartments'
  servers aren't reachable at all, and `/proc/self/net` lists only the
  compartment's own sockets.
- **Gives the namespace a route out**, for nono's proxy, and DNS
  through the machine's resolver.
- **Forwards exactly the ports listed** (R4): a machine service into
  the compartment (`forward-ports`, and a harness's own), and an
  agent's server out to the machine's loopback only (`expose-ports`).
  It forwards nothing else, in either direction, and maps nothing to
  the machine's loopback.

Why pasta: it gives an unprivileged process its own network namespace
with working connections out, it's maintained and widely used (e.g.,
by Podman), and Ubuntu's AppArmor rules allow it.

How Compart limits the damage a bug in it could do: Land&#108;ock and
nono's proxy still limit where the agent can connect, so a forwarding
mistake doesn't by itself open the machine's services.

### The kernel

All three rely on the Linux kernel's namespaces, Land&#108;ock, and
seccomp. That makes the kernel Compart's single point of failure, and
the VM the next boundary.

### Supporting components

With smaller roles: git, which Compart uses outside the sandbox (under
your pinned settings) to read a workspace's repositories and take
snapshots; Python, for snapshots and each compartment's session
keyring; `jq`, to read nono's profiles; and, for GUI programs, weston
(each compartment's own display), Xwayland and xclip (copying text out
to your desktop), and systemd-socket-activate (starting a display only
when a program first connects), each display in its own bwrap sandbox.

## 4. Trust boundaries

From most trusted to least:

```
you, in a shell outside every sandbox
  Compart (root-owned code, run as you, outside every sandbox)
    pasta: the compartment's own network namespace
      bwrap: its own mounts, PIDs, uid mapping, hostname, /dev, /run, /tmp
        new-session-keyring: its own session keyring
          nono: Land&#108;ock, seccomp, Unix-socket mediation, and its proxy
            the harness and everything it runs (untrusted)
```

nono runs inside bwrap, and grants the agent none of what nono itself
uses (its config and state, and the dossier's `logs/`).

The trusted computing base: the kernel; Compart's components
(section 3); Compart's `bin/`, `lib/`, and profiles; the harness files
(yours and Compart's), which run outside the sandbox to set up a
session; and git's safety settings.

What crosses a boundary inward, from the untrusted side to trusted
code, and how it's handled:

- **Workspace files read outside the sandbox.** Only
  `compart-git-check` and `compart-snapshot` read them, and both read
  without running anything from the repository (section 7). Nothing
  outside the sandbox is kept in the workspace, or mounted from it but
  the workspace itself (`design.md`, "Nothing bwrap mounts comes from
  inside the workspace").
- **Private state.** `compart-enter` tidies stale mount points in a
  compartment's private copies before it mounts (section 7), and the
  claude harness reads the shared credentials file with `jq` to refuse
  a real login.
- **Names.** `compart-git-check` and `compart-snapshot` replace or
  escape control characters in the paths and config values they show
  you, so nothing can fake a line of their output or hide text.
- **The outbox and commits** reach you as data, which you read.
- **Terminal output** reaches your terminal as is, and the terminal's
  replies to it are discarded when the session ends (section 9).

## 5. How each requirement is met

Each requirement is met by at least two independent mechanisms, where
we could find two, so one mistake doesn't break it.

**R1, R2 (separation and integrity).**
- nono grants only the workspace, what the harness's profile needs, the
  inbox (read-only) and outbox; Land&#108;ock denies the rest of your home.
- bwrap's view starts empty and binds in only what nono grants, so
  another workspace or dossier isn't there at all; each writable
  directory a profile grants becomes the compartment's own copy unless
  `lib/compartment-paths` says otherwise; and `/tmp`, `/dev`, and `/run`
  are always its own (`design.md`, "Start each compartment's view
  empty" and "Private by default").
- Shared setup is mounted read-only, even where a pack grants it
  read-write.
- `compart-workspace` refuses to start where an agent would be granted
  other workspaces or dossiers (`~`, `~/projects`, `~/.*` where the
  dossiers are, `/tmp`, and others in `lib/workspace-forbidden`), and
  refuses a dossier that's a symlink or isn't yours. Dossiers are all
  in one directory outside every workspace, so no workspace holds
  another's dossier.
- Compart is root-owned, and the dossier's logs and git approvals
  aren't granted to the agent; its policy is granted read-only (so the
  agent can see what it may do), from a read-only bind.
- `compart-grant-check` warns, at every check and session's end, about
  any file a profile lets agents write that every compartment would
  share (e.g., after a pack update).
- Evidence: `tests/compartment-test.sh` checks each of these in real
  compartments, and its sweep plants a marker in every directory nono
  lets each harness write and confirms none shows outside its
  compartment but in its outbox (section 8).

**R3 (no credentials).**
- Compart removes the credentials it knows of from the environment
  (e.g., `SSH_AUTH_SOCK` and `GH_TOKEN`), then runs your site's
  `env.sh`, which can remove more.
- The agent's `/run` is empty but for listed sockets, and nono's socket
  mediation denies any other Unix socket by path, so it can't reach
  your SSH or GPG agent even if it finds the socket.
- The profiles grant no path likely to hold credentials
  (`profiles/README.md` lists the rules, and each exposure we can't
  avoid); `ci.sh` checks that none grants nono's token store or apt's
  credentials.
- Claude sees only phantom tokens, which work only through nono's
  proxy; `compart claude` refuses to start if the shared credentials
  file, or the compartment's own, holds a real login.

**R4 (network).**
- pasta gives each run its own network namespace, forwarding no ports
  but those you or the harness list, so the machine's loopback services
  aren't reachable at all.
- Land&#108;ock lets the agent connect only to nono's proxy and opened
  ports; seccomp refuses UDP sockets, so it can't do its own DNS; the
  proxy allows only the hosts, methods, and paths the policy lists,
  and refuses known exfiltration sinks.
- A port forwarded from the machine can't be in the range every
  compartment may use on its own loopback (`compart` checks).
- Evidence: `compartment-test.sh` (loopback services, forwarding, and
  a host service you name), and `tests/agent-network-test.sh` (the
  policy itself).

**R5 (your session).**
- Its own `/dev` (with only its own ptys), PID namespace, empty `/run`,
  session keyring, and an empty `/proc/keys`.
- GUI programs see only the compartment's own nested weston, in its own
  sandbox.
- The clipboard goes only through handlers outside the compartment
  that check its policy, never your desktop's display, except for
  `compart paste-in`, which only you can run, outside every compartment
  (`compartments.md`, "The clipboard").

**R6 (git).**
- git's safety settings, in every login, pin the keys that run commands
  (e.g., `core.fsmonitor`, the pager, credential helpers), which a
  repository's own config can't override.
- Your global `core.hooksPath` runs a repository's hook only if you've
  approved its hash.
- `compart-git-check` records every repository's settings, hooks, and
  push destinations before and after each session, and shows you any
  risky change (`git-check-rationale.md` says which), refusing to start
  until you approve it. A new push destination counts as risky in a
  repository that's had one before; a new clone's, and a removed one,
  are shown without asking.
- The agent can't push: the network policy allows only git's fetch.

**R7 (recovery and accountability).**
- `compart-snapshot` saves the workspace's tracked files into the
  dossier before each session, reading them without following symlinks.
- nono's log goes to the dossier, where the agent can't change it.
- `compart-transcripts` copies harnesses' transcripts (what agents did,
  said, and thought) to the dossier as they grow, where the agent can't
  change or remove them; a source it shrinks or rewrites is copied
  anew, keeping the old copy, and changes that would hide later
  entries (e.g., `chmod 000`) get an alert at once, and a warning when
  the session ends (see compartments.md,
  "Transcripts and logs").
- `compart logs review` (on demand, or after each session if you set it)
  has an AI agent review all of a workspace's logs against its
  snapshots, in a fresh compartment that can only read them. That's
  detection that an injected log can fool, so it adds to the checks
  above rather than replacing any (see compartments.md, "Log review").

## 6. Secure design principles

From Saltzer and Schroeder, and others widely used since:

- **Least privilege.** Each compartment starts empty, gets only what
  its harness's profile grants, mostly read-only, and reaches only
  listed ports. A workspace's policy can narrow its network to an
  allowlist, and a new one under `~/sensitive` starts that way.
- **Fail-safe defaults.** Anything a profile lets agents write is
  private unless declared otherwise; Compart refuses to start rather
  than run without a compartment (missing files, a profile nono can't
  resolve, a grant holding the workspace or dossier); policy files
  reject any line they don't understand; a risky git change blocks the
  launch until you approve it.
- **Complete mediation.** Every file access, connection, and request
  goes through the kernel's checks and nono's proxy, not through
  Compart; Compart only sets them up.
- **Economy of mechanism.** Compart is about 2,000 lines of POSIX
  shell, with small awk and Python helpers, that combines maintained
  components (section 3) rather than reimplementing them, with policy
  as data (nono's profiles, `compartment-paths`, `workspace-forbidden`,
  and the policy files).
- **Open design.** Everything is public, and no protection depends on
  secrecy.
- **Separation of privilege.** Each requirement rests on two layers
  where we could find two (section 5); e.g., nono's Land&#108;ock rules and
  bwrap's view must both fail for another workspace to be readable.
- **Least common mechanism.** Each compartment gets its own state,
  `/tmp`, network namespace, PID namespace, keyring, and display;
  little is shared, and what is shared is listed in
  `compartment-paths`.
- **Psychological acceptability.** Broad GET access by default, so you
  aren't pushed to turn the sandbox off; questions only for risky
  changes, so you read the ones you get; `compart policy` to change a
  workspace's policy without editing files.
- **Input validation.** Every policy file, port, harness name, and
  variable name is checked before use, by allowlist; a workspace's
  `nono-profile.json` must be one nono accepts.

## 7. Countering common implementation weaknesses

Compart's riskiest code is the shell that runs outside the sandbox, so
these are the weaknesses that matter most for it (CWE numbers in
parentheses):

- **Symlink following and races** (CWE-59, CWE-367). Nothing bwrap
  mounts comes from inside the workspace but the workspace itself,
  since an agent can swap a path between check and use; each
  compartment's `/tmp` is in its dossier for that reason. A dossier
  that's a symlink, or isn't yours, is refused. `snapshot-feed.py` opens
  every path through directory descriptors with `O_NOFOLLOW`, and
  so does `transcript-copy.py` (in the compartment's own state, which
  the agent controls), which also copies only regular files with one
  link; restore refuses to write below a directory that's become a symlink.
  goose's first-run config is written with the shell's noclobber, so it
  won't follow or replace a planted file. `compart-enter`'s tidy step
  removes only symlinks, and empty placeholders, at read-only mount
  points directly inside a private copy; that's safe because every such
  point is a direct child of a private directory, which only Compart
  creates. Keep it that way: a deeper one would let an agent steer that
  removal through a symlinked directory. Nothing checks this yet.
- **Command and argument injection** (CWE-78, CWE-88). Variables are
  quoted throughout; values that are split on purpose (port lists,
  profile names) are checked first to hold only safe characters.
  Policy lines are checked by allowlist (ports are digits; variable
  names are letters, digits, and `_`, never `NONO_*` or `COMPART_*`);
  harness names are lowercase letters, digits, and `-`, so they can't
  name a file elsewhere. The display's window title is reduced to plain
  characters before it goes into weston's configuration.
- **Running code from the workspace** (CWE-427, and git's own
  documented risk). Compart never runs a program from the workspace.
  When it runs git there, it's with your pinned settings, and
  `compart-snapshot` also turns off the few settings that run a program
  on what it reads; its store ignores your global config. The git check
  reads config, hooks' hashes, and push destinations only.
- **Insecure temporary files** (CWE-377). Compart's own temporary
  files go in the dossier (via `mktemp`), never in the shared `/tmp` or
  the workspace.
- **Output that misleads you** (CWE-150). Where Compart shows you a
  name or value the agent chose (in `compart-git-check` and
  `compart-snapshot`), it replaces or escapes control characters.
- **Unchecked errors** (CWE-252). Every script uses `set -eu` (but
  `compart-display-copy`, a loop that must keep going), and a failure
  to build the compartment stops the launch; only the explicit
  `COMPART_DISABLE=1` runs without one, with a warning.
- **Wrong permissions** (CWE-732). Compart's code is root-owned and
  not writable by others; dossiers are mode 700.
- **Exposing data through grants** (CWE-200). The read-grant rule in
  `profiles/README.md` (public data only, the narrowest directory,
  never a path likely to hold credentials), checked by `ci.sh` for the
  most sensitive paths.

## 8. Verification

- **`./ci.sh`**, run after every change: shellcheck and `dash -n` on
  every script, lint for the awk programs, and tests of the workspace
  rules, the arguments `compart-enter` builds (including that nothing
  from the workspace is mounted at `/tmp`), the command line Compart
  builds for each harness, the policy commands, the credential
  removal, the git check, the hook passthrough, git's safety settings,
  snapshots, and the display's launcher. It also checks that Compart
  mentions no one site's setup.
- **`tests/compartment-test.sh`**, run by hand outside any sandbox:
  real compartments, checking the separations in section 5, then a
  sweep, under each harness's profile, that tries every Unix socket on
  the machine, plants a marker in every directory nono lets the agent
  write, and holds a kernel key, checking that none of it reaches
  outside the compartment or into another. Each sweep has a positive
  control, so one that found nothing can't pass. It tests outcomes, not
  mechanisms, so it still means something if a mechanism changes. It
  has found real holes: nono's unmediated Unix sockets, and an outbox
  grant that granted all of `~/projects` because nono split a path at a
  comma (`compartments.md`, "nono: what the agent may touch").
- **`tests/agent-network-test.sh`**, run by hand: the network policy,
  from inside a harness's sandbox.
- **Review.** Compart's security code is kept small so a person can
  review all of it; `design.md` records each decision a later change
  might undo by mistake.

## 9. Residual risks and known limits

- **Exfiltration with a broad network.** An agent that reads its
  workspace and the web, and can send a GET, can be tricked into
  sending what it reads in a URL (the "lethal trifecta"); the model's
  own API carries its context by design. Filters don't stop an agent
  that chooses what to send. It can also send data in a host name
  (e.g., `SECRET.attacker.example`): the proxy looks up any allowed
  name, so the domain's name servers see it even if the request fails.
  So with a broad network, the limit is what's in the workspace; make
  the network narrow for a workspace whose data mustn't leave
  (`compart policy remove extends compart-read-most-sites`).
- **Credentials Compart doesn't know.** It removes known variables,
  not all but known-safe ones, so another secret in your environment
  reaches the agent unless your site's `env.sh` removes it; and a file
  a profile grants may hold one (`profiles/README.md`).
- **Your terminal.** The agent writes to your real terminal, so it can
  send escape sequences to it. Those act only on that terminal: on what
  it shows you (e.g., its title, or hidden text), on your clipboard if
  the terminal lets a program set it (OSC 52), and on any reply the
  terminal types back into its input (its answer to a query). During
  the session, a reply goes to the agent's own program, still
  sandboxed. When the session ends, Compart discards any reply still
  unread, so it can't become your shell's next command or answer
  Compart's own questions; only one the terminal sends in the
  moment after that could get through. Filtering every escape sequence
  would break the harnesses' displays, so Compart doesn't; use a
  current terminal (which doesn't answer the dangerous queries), and
  don't let it set the clipboard.
- **Your clipboard.** With `clipboard-out` (the default), a program in
  the compartment can replace your clipboard's text (R5), e.g., with a
  command you'd then paste (`design.md`, "Copy text out of a
  compartment by default"). Turn it off with `compart policy set
  clipboard-out no`.
- **The git check's first run.** The first check of a workspace records
  its repositories' settings without asking. `git clone` brings no
  config or hooks, but a repository copied from elsewhere (e.g., from an
  archive) can, so check one before its first session.
- **Exposed ports.** An agent's server on a port in `expose-ports` is
  reachable by every process on the machine outside a compartment, not
  only you.
- **The escape hatch.** `COMPART_DISABLE=1` runs a harness under nono
  without a compartment, if one won't start; then R1's separation of
  private state, R4's network namespace, and R5's separate `/dev`,
  `/run`, and processes are gone. Compart warns when it does this.
- **Sessions in one workspace share it.** Two sessions in the same
  compartment share its files (but not its network).
- **Things beside git.** Files other tools read from the workspace
  (e.g., git-lfs's `.lfsconfig`, a `Makefile`, or `.envrc`) are yours
  to check before you run those tools outside a compartment;
  `compart sh` runs them inside one.
- **Approvals.** The git check and hook approval only show you a
  change; approving one without reading it defeats them.
- **The shared Claude login.** An agent can use it, through nono's
  proxy, while it runs.
- **One kernel.** A kernel bug in namespaces, Land&#108;ock, or seccomp
  breaks out of every compartment.
- **Tested setup.** Tested only on Ubuntu 26.04 (arm64) in a VM, with
  nono 0.83.

To report a way around any of this, see `SECURITY.md`.
