# Compart

Compart lets you securely run AI agents or other commands on a project
as a *compartment* (set of processes) that is constrained
within its *workspace* (the directory you start it in and its descendents).
Compart is intended for people using agentic AI to write or modify software,
perform a research task, write a document, or something similar.

It supports many AI agents including Claude Code, Gemini CLI,
Antigravity's agy, pi, and goose.

Compartments are generally read-write within their workspace.
By default they can
only *read* shared public data installed on the machine (such as programs),
and *cannot* read or write data to other compartment workspaces.
By default, compartments can GET data from many websites,
but cannot POST/PUT to them.
Copy/paste is controlled; by default, compartments cannot receive pasted
data marked "secret" (e.g., by a password manager).

Compart focuses on preventing unauthorized data reads and writes.
However, it has other security mechanisms too.
It ensures AI agents cannot tamper
with older records, separates logs by compartment,
has a built-in log analysis system, and automatically manages
honeytokens to catch misbehaving AI agents.

We presume you'll have *many* workspaces, one for each task
(e.g., a workspace might have one or two software repositories).
Compart builds on some of the same primitives containers use, but
compartments aren't containers; they *share* the readable public files
such as installed programs, and specially constrain their network access.
This makes compartments less heavyweight than containers; once you install
or update a program in a shared location, all the compartments can use it.
You *can* use Compart to constrain a general AI personal assistant,
but it's not currently focused on that use.

## Examples

For example:

```
cd ~/projects/myproj
compart claude        # Run Claude Code, in myproj's compartment
compart pi            # pi, in myproj's compartment
compart goose         # goose (CLI), in myproj's compartment
compart gemini        # Gemini CLI, in myproj's compartment
compart agy           # Antigravity's CLI, in myproj's compartment
compart agy-gui       # the Antigravity App, in myproj's compartment's window
compart agy-ide       # the Antigravity IDE, likewise
compart sh make test  # Run `make test` (or any code an agent wrote)
compart check         # before you run git after a session you didn't watch
```

It builds on a variety of tools, including `nono`.

## What an agent can and can't do

An agent in a compartment can read and write its workspace, read/run
public programs and public data (e.g., your installed tools and their
documentation), and reach the web as the network policy allows. By
default, the network policy allows GET and HEAD requests to nearly any site
(it refuses a set of known exfiltration sinks), plus access to its
model provider. It *cannot* read or write another compartment's
files or state; this provides isolation between compartments.
A compartment *cannot* reach the machine's local services, see your other
processes or terminals, or get your SSH agent or tokens, unless you
specially allow that. File `compartments.md` says exactly what it can
and can't do. File `ASSURANCE_CASE.md` argues why it holds, against
what threats.

Compart includes mechanisms to try to make programs "just work". For
example, each compartment has its own isolated `/tmp` directory. When GUI
programs are invoked, a special weston window is created that shows
the compartment the GUI programs are constrained in. Clipboard data
may go in or out, depending on that compartment's policy. Data marked "secret"
(such as password manager copies) copied from outside a compartment
into a clipboard is *never* directly shared to the compartment;
a human action is required in that case.

Compart *records* what agents did, securely, so you can find out
what happened, including what prevention missed. Unlike typical agent
setups, Compart copies every harness's transcripts (what the agent
did, said, and, as far as its model provider shares it, thought) out
of the compartment as they grow, where no agent can change them. An
agent can add to them, but can't change or remove what's been copied.
Logs are compressed and kept for a period of time (by default 30
days), per workspace, so you don't mix up different workspaces'
activities. `compart logs` reads them, and `compart logs review` has
an AI agent review them for you, so you needn't read every line to
spot trouble. This means that prevention limits the damage,
while the record lets you detect and understand it.

Finally, Compart implements *honeytokens*, tokens that *look* desirable
but are traps for a misbehaving AI system. An AI agent may read some
malicious instructions that it chooses to obey (the underlying LLM
technology cannot differentiate different input types). Or, an AI model
may have some embedded malicious instructions that are triggered on
certain conditions (possibly through poisoned training data).
If a model tries to exfiltrate secret data out, it's likely to eventually
try to exfiltrate a token.

The expectation is that you'd let the agent do a lot of work within
its workspace to create *proposed* results, and that you'd then gate
the *release* of those results to the world outside the workspace.
Compart backs
this up at the network layer: agents can often read the web (GET and HEAD)
but not publish to it, and git can't push. They can still send data
in a URL's query string, so the gate stays yours. You would then run
commands *outside* the compartment to release materials outside the
workspace (e.g., by running `git push`) when you're ready.
We presume that the workspace is a temporary staging area for work; the
final version would be somewhere else.

We strongly recommend that you run Compart within a virtual machine (VM),
which provides an additional security boundary.

## How it works

Compart combines tools that already do much of this job, rather than
doing them itself:

- [nono](https://github.com/always-further/nono) limits what the agent
  may touch: files (Land&#108;ock), system calls (seccomp), and the
  network (through its filtering proxy). nono's maintained profile for
  each harness (e.g., `nolabs-ai/claude`) says what that harness needs.
- bwrap (bubblewrap) gives each workspace's compartment its own view of
  the filesystem: e.g., its own `/tmp`, `~/.claude`, and caches.
  This isolates different compartments from each other.
- pasta (from passt) gives each run its own network namespace, so an
  agent can't see or reach the machine's local services.
- Each workspace has a *dossier*, outside the workspace, that its agent
  can't change. That includes its policy (e.g., ports it may use),
  logs (including copies of its harnesses' transcripts: what the agent
  did, said, and thought), the harness's private state, snapshots of
  its files, and an inbox and outbox for passing files to and from the
  agent.
- Since an agent can write its workspace's local `.git`, Compart makes
  git ignore the riskiest settings a repository can plant, and asks
  you about any risky change before and after each session.

Compart also keeps a safety copy outside the sandbox: each time you
enter a compartment, it copies the files your repository tracks into
the workspace's dossier. Because that copy is external rather than
nono's rollback (which the sandbox can write), the agent can't tamper
with it or destroy it; even if it erases the workspace's git data, you
can restore those files.

## Limits

- We've tested it only on Ubuntu 26.04 (arm64), in a VM. Other
  distributions may need changes (e.g., `profiles/compart.json` grants
  Debian's package database, and other systems' AppArmor or SELinux
  rules may stop bwrap or pasta).
- It assumes the machine holds no long-lived secrets an agent could
  use. Compart removes the environment variables known to hold
  credentials (e.g., `SSH_AUTH_SOCK` and `GH_TOKEN`), not every
  variable but known-safe ones, so any other secret in your environment
  reaches the agent unless your site's `env.sh` removes it. An agent
  reads only the files its profile grants, but some of those may hold
  secrets (e.g., `~/.gitconfig`); `profiles/README.md` lists them.
- The VM is the next boundary: a kernel bug in namespaces or
  Land&#108;ock could let an agent out of its compartment.

## Requirements

Linux with nono (0.83 or later), bwrap, pasta, jq, git, python3, and
flock; a word list in `/usr/share/dict/words`, for decoys' names
(Debian and Ubuntu's `wamerican`; Fedora, Arch, and openSUSE's
`words`); and weston, xclip, Xwayland, and python3-xlib for GUI
programs (each compartment gets its own window). On Debian or Ubuntu:
`apt install bubblewrap passt jq git python3 util-linux wamerican weston
xwayland xclip python3-xlib`, and nono from its releases. Ubuntu's AppArmor rules for
bwrap and pasta need nothing changed.

Compart relies on details of nono that may change between versions
(e.g., the output of `nono profile show --format manifest`, and how its
proxy picks a credential route), so a newer nono may break something;
run `tests/compartment-test.sh` after you update nono. `install.sh`
warns if your nono is older than 0.83, the oldest we've tested.

## Install

Run `./install.sh` as yourself, outside any sandbox; it uses sudo for
the system part, and is safe to re-run (e.g., to update). Then install
each harness's nono pack (e.g., `nono pull nolabs-ai/claude`), and log
in again, so git's safety settings are in your environment. For logins
that don't read `~/.config/environment.d` (e.g., ssh), have
`~/.profile` read it:

```
f=~/.config/environment.d/50-compart-git-safety.conf
[ ! -r "$f" ] || { set -a; . "$f"; set +a; }
```

Install changes more than Compart's own files, because Compart protects
you only if some settings apply everywhere, not just in compartments.
Read `compartments.md`, "What install changes", before you install.

`./uninstall.sh` undoes what install did, but leaves your data (e.g.,
dossiers) and says where it is.

## Your own additions

Put your site's own files in `/usr/local/etc/compart`
(`COMPART_SITE_DIR`, owned by root), and none of Compart's code
changes:

- `harnesses/NAME`: a harness of your own, or one that replaces
  Compart's (e.g., pi against your own model server). See
  `harnesses/README.md`.
- `env.sh`: run before every session, to set or remove environment
  variables (e.g., remove your own secrets' variables).
- `git-hooks/NAME`: a git hook that runs for every repository (e.g., a
  commit message check).
- `transcript-stores`: where your own harnesses keep their transcripts,
  in the format of `lib/transcript-stores`, so Compart copies those
  too. Each store must be inside a path that's private to the
  compartment, and have a name Compart doesn't use.

## Learn more

- [compartments.md](compartments.md) (long): what a compartment does, how to use it,
  how it's built, what's in the repository, and what install changes.
- [design.md](design.md): the design decisions, and why (read it before you
  change one).
- [ASSURANCE_CASE.md](ASSURANCE_CASE.md): why Compart meets its security requirements,
  including its threat model and trust boundaries.
- [git-check-rationale.md](git-check-rationale.md): why the git check asks about some changes
  and not others.
- [research/sandbox-survey.md](research/sandbox-survey.md): a survey of other AI agent
  sandboxes and related research, with sources.
- [history/](history/): the design notes these came from, as written.
- [SECURITY.md](SECURITY.md): how to report a vulnerability, privately.
- [AGENTS.md](AGENTS.md): notes for AI coding agents working on Compart.
- [ci.sh](ci.sh) and [tests/](tests/): the checks to run after every change. GitHub's
  CI runs `ci.sh` too ([.github/workflows/ci.yml](.github/workflows/ci.yml)), but its runners
  lack nono, so there it skips the checks of your installed profiles.
  It never builds a real compartment (it checks what `compart-enter`
  would run), so [tests/compartment-test.sh](tests/compartment-test.sh) is the only test of that;
  [tests/agent-network-test.sh](tests/agent-network-test.sh) checks the network policy.

## Naming conventions

We write the project's name Compart (capitalized in prose) and the
command `compart` (in code font), as with Docker the product and
`docker` the command. Names you *type* keep their lowercase
code font: compound commands like `compart-enter` and
`compart-workspace`, and nono profiles like `compart` and
`compart-sh`. The sandbox each agent runs in is a *compartment*,
a common noun, always lowercase.
