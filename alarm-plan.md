# Stopping attacks early in Compart: a plan

Draft, 2026-12-20. Background: `research/sandbox-survey.md` 3.9 and
3.16, and Anthropic's "Containing AI agents with honeytokens"
(<https://www.anthropic.com/research/honeytokens>). Measurements below
were made on an Ubuntu VM (kernel 7.0, aarch64), inside a
compartment unless noted.

## Status (2026-12-20)

We wrote this plan before we weighed costs, which now matter most:
both the code a human must review and the CPU time while nothing's
wrong. So we built much less than it describes, and much of it in
shell and data rather than a Python module. Where this section and the
rest disagree, this section wins.

Built (see `compartments.md`, "Decoys" and "Network record", and
`design.md`):

- **Decoys** (sensor 4, simplified): templates in `lib/decoys/` and a
  site's `decoys/`, planted once per workspace, with random words from
  the system's word list. "seen" ones go outside every grant; "sent"
  ones go in the compartment's `/tmp`. A `grep` for their values and
  simple disguises, over this session's transcripts and nono's audit
  trail, every 2 seconds and once at the end, reading only files
  changed since the last check. A hit kills every session in the
  workspace through its systemd slice. About 50 lines of shell. No
  inotify: a transcript or request is the evidence we act on, and an
  open alone isn't worth the code.
- **Network record** (part of sensor 2): each workspace's nono audit
  trail goes to its dossier, and when a session ends, one line in
  `logs/network` gives its request count, the places nono refused,
  and query bytes per host. You checked it on a real session. A record, not an alarm, until we know
  what normal looks like.

Not built, and why:

- **Syscall tripwires** (sensor 1). No seccomp tooling is installed
  on the VM (no libseccomp headers or Python bindings), so this needs
  a new dependency or hand-built BPF for each architecture, tens of
  lines at least, plus a way to hand the listener out of bwrap. The
  cheap alternative, bwrap's `--disable-userns`, is out: you need
  nested user namespaces in compartments. Still wanted; it needs a
  smaller design first.
- **Freeze, notes, and `compart alarms`** (the responder). Only kill
  exists, for decoys. Freezing waits for a sensor whose evidence is
  weaker than a decoy's, e.g., limits on the network record.
- **Network rules** beyond the record (sweeps, decoy hosts, metadata
  addresses, attack payloads in URLs), transcript text rules, decoy
  rotation, and decoys in your home directory.

Next, in order: collect `logs/network` from real sessions; then turn
its counts into limits that freeze a workspace (which brings in
freezing and `compart alarms resume`); then a small design for the
tripwires.

## What we learned, and how it shaped the code

Measured or tested on the VM, 2026-12-20, unless noted.

**Costs.**

- A 240-line Python decoy module was far too much code to review for
  what it did. The same job is about 50 lines of shell, because the
  variable parts are data: templates with `@T@` (random token) and
  `@W@` (random word) placeholders, and disguises added as extra
  lines to the list `grep -F` reads, rather than code that decodes
  them.
- Scanning costs about 0.57 CPU seconds per 50 MB (gzip, `sed`, `tr`,
  and `grep -F` with 120 patterns). Rescanning a long session's
  transcripts every 2 seconds would take a quarter of a core, so each
  check reads only files changed since the last (a time-mark file and
  `find -newer`). A transcript that's growing is still reread whole;
  tracking offsets would fix that, at a cost in code.
- The network record runs once, when a session ends, so it costs
  nothing while one runs.

**nono's audit trail** (nono 0.84.0).

- It's the only record of requests: `nono.log`, at its default level,
  has only warnings. nono has no rule that inspects request bodies,
  and its `diagnostics.redaction` affects only its own logs.
- nono appends each event to `SESSION/audit-events.ndjson` within
  about 2 seconds (your test, four requests 4 seconds apart), so a
  2-second check catches a decoy sent out while a session runs.
  `session.json` and the shared ledger are written only at the end.
- All sessions share one audit directory, and no option moves it, so
  nothing tied an event to a workspace. `compart-enter` now binds the
  dossier's `logs/nono-audit/` over that directory inside the
  compartment. The cost: `nono audit list` run outside a compartment
  doesn't show compartment sessions.
- Each line wraps the event with Merkle-chain fields (`sequence`,
  `chain_hash`, `leaf_hash`, `prev_chain`), a copy of the event as a
  string (`event_json`), and the event itself as `event.event`.
  `event.type` also marks the session's start and end, which have no
  `decision`. The decoy check reads the raw lines, so it sees each
  value twice, which is harmless; the record reads any object with a
  `decision` and a `target`, wherever it's nested.
- nono records an intercepted request three times: the tunnel's
  `CONNECT`, the request (method, path with query, and port), and its
  response (status, but no port). A refused request is one event with
  `decision: deny`, no method, and a `reason` such as "endpoint rules
  denied POST /: no rule matched on example.com:443". So the record
  drops responses and intercepted CONNECTs, counting each request
  once; our first version counted 5 requests for 2. CONNECTs nono
  doesn't intercept stay in, since they're the only record of those
  tunnels.
- In one real session, 3,239 of 3,245 refusals were "tls handshake
  failed: tls handshake eof" (clients giving up on nono's TLS
  interception), and most others were `ci.sh` tests connecting to
  Unix sockets. Counting refusals means skipping these first, or every
  session looks like probing.
- nono records at most 20 refused network syscalls a second (bursts of
  50), and sums the rest in one event (`--network-denial-audit-rate`).
  A count of refusals can undercount a fast sweep.
- The trail has the host, path, and query, but (I believe) not
  headers or bodies. So a decoy that leaves only in a header goes
  unseen, and the templates put tokens in host names (e.g.,
  `secrets-TOKEN.internal`), which any use of the decoy sends.

**Stopping sessions.**

- You can run several sessions in one workspace, so a stop must reach
  them all. Each runs in a systemd user scope inside one slice per
  workspace; you own its `cgroup.freeze` and `cgroup.kill` (systemd
  259), and your test showed one slice freezing, thawing, and killing
  all its processes. That's simpler and surer than PID files.
- A killed full-screen harness can't restore your terminal, which you
  saw left in raw mode, so `compart` saves `stty -g` and restores it.
- `nono ps` can't see compartment sessions, so the record and the
  checks read files rather than ask nono.

**Decoys.**

- inotify sees opens from inside bwrap (your test), including via
  `././`, globs, symlinks, and hard links, but can't say which process
  opened a file (unprivileged fanotify reports PID 0). An open alone
  could be your own backup tool, so we act only on a decoy's value
  showing up in a transcript or a request, and left inotify out.
- The word list is `/usr/share/dict/words` (`wamerican` on Debian and
  Ubuntu, `words` on Fedora, Arch, and openSUSE), installed rather
  than downloaded. It needn't be secret; only the choice is random.
- A site's templates (e.g., a fake session token for a site's own
  secrets server) fit what an agent there would hunt for. Public
  templates are fine: the values, not the templates, are secret.

**Kernel probing.**

- When seccomp filters disagree, refusing outranks notifying, so we
  can't see attempts at what nono's filter already refuses (e.g.,
  io_uring). Kernel settings already refuse bpf, perf, and
  userfaultfd. A compartment can still make nested user namespaces
  (even with a new network namespace), and use keyrings and SysV
  message queues.
- bwrap's `--disable-userns` would close user namespaces for free,
  but you need them in compartments. Tripwires need seccomp tooling
  the VM doesn't have, so they wait for a smaller design.

**A lesson for detection code.** `find -exec grep {} +` exits nonzero
when nothing matches, and under `set -e`, dash then quit the check
inside its command substitution: the decoy check silently stopped
checking whenever a transcript existed. A detector that fails quietly
looks the same as one that finds nothing, so each check now has a
test that it fires (a CI case that failed on the old code), and CI
checks the record against events shaped like a real trail.

## Goal

Notice when an agent tries to do something malicious, and stop it at
once, with no human in the stop path. Malicious includes attacking an
outside site, attacking our controls (Compart, nono, the VM),
attacking the kernel, and sending data out that it shouldn't (secrets,
or your documents smuggled out in requests that look like reads), *even
while the sandbox still holds*. An agent with a ready exploit may
succeed on its first try, and we can't stop that; but most agents probe
first, and probing is what we catch. Likewise, a patient agent can
trickle data out under any budget we set; we catch decoy secrets
leaving, and bulk smuggling.

This adds detection to the sandbox; it doesn't replace it. The sandbox
still does the blocking: the alarms decide when an agent has shown
enough to be stopped.

Constraints:

- **Don't stop benign mistakes.** Agents often try things they can't
  do (e.g., `ls` of your home directory, `find /`). That mustn't stop
  a session.
- **Cheap when nothing's wrong**, which is nearly always: no polling
  or scanning beyond what Compart already does.
- **Hard to fool with cheap tricks** (e.g., `././` in a path, or
  encoding a file before reading it).
- **Little code.** It's security code a human reviews; see "Keeping
  it small".
- **Compart only**, working the same for every harness. No nono
  changes (its developers are conservative, and we've ruled it out).

## How it works

Several *sensors* each turn an event into one line in the dossier's
`logs/alarms` (where no agent can reach it): the time, the sensor,
the rule that matched, its *level*, and details. A *responder* in each
session watches that file and acts on the level:

- **kill**: evidence the agent saw or used something it never should
  have (e.g., a decoy outside its grants). End the compartment.
- **freeze**: one action only an attack explains (e.g., a kernel
  exploit's building block). Freeze the compartment; you decide
  whether to resume or kill it.
- **note**: something benign agents also do (e.g., a refused host).
  Record it; freeze when enough notes pile up (e.g., 5 in 2 minutes),
  since probing is many small tries.

Freezing is reversible, so a false alarm costs you a pause, not your
session. That's what lets us act on intent rather than only on proven
breaches.

## Keeping it small

The design choices that keep the code small:

1. **One file joins sensors to the responder.** Sensors only append a
   line to `logs/alarms`; the responder only reads it. There's no new
   protocol, and you can read the file yourself.
2. **Rules are data.** One file, `lib/alarm-rules`, lists each rule as
   "SENSOR PATTERN LEVEL", one per line (a site's `alarm-rules` adds
   more). The code just matches lines. Changing what counts as an
   attack is a data change.
3. **The kernel tracks, freezes, and kills every session at once.**
   You may run several sessions in one workspace (e.g., `compart pi`,
   `compart claude`, and `compart sh`), and an alarm must stop them
   all. So compart starts each session in its own systemd user scope
   inside one slice per dossier (`systemd-run --user --scope
   --slice=compart-HASH.slice`). Then the slice's cgroup holds every
   process of every session there, and nothing else:
   - freezing is writing `1` to its `cgroup.freeze`, resuming is
     writing `0`, and killing is writing `1` to its `cgroup.kill`.
     Each takes every process at once, including ones forked a moment
     ago, and a session started while the slice is frozen starts
     frozen;
   - there are no PID files to go stale, and no reused PID can make us
     stop the wrong process: the kernel drops exited processes, and
     systemd removes empty scopes;
   - `systemctl --user list-units 'compart-*'` lists running sessions.

   I checked that you own `cgroup.freeze` and `cgroup.kill` in your
   session's scope (systemd 259), and you confirmed with a test script
   (2026-12-20) that two processes in scopes under one named slice
   froze together (`frozen 1`), thawed, and were both killed by one
   write. systemd nests `compart-HASH.slice` under `compart.slice`,
   which keeps every compartment's sessions in one place. Mainstream
   distributions (e.g., Ubuntu, Debian, Fedora, RHEL, Arch, openSUSE)
   run a systemd user manager with cgroup v2, so we require it rather
   than write a fallback (e.g., a `pids/` directory of PIDs and start
   times, which could only kill, not freeze). Without one (e.g., Alpine,
   Void, or WSL without systemd), alarms are recorded but can't stop a
   session, and compart says so once.
4. **Reuse what already runs.** The transcript follower already reads
   every new transcript byte, so it scans them too. The other sensors
   run in one new per-session process, which is also the responder:
   one `select` loop over a few file descriptors.
5. **Event-driven only.** Each new sensor sleeps until the kernel
   wakes it (seccomp user notification, inotify). Nothing new polls.
6. **Leave out what's costly.** Not in this plan: a monitor model,
   leakage budgets, fanotify, model-generated decoys, checksummed
   token formats, per-harness hooks, and a proxy of our own.

My original estimate was about 500 lines of Python. That was far too
much; what we built (see "Status") is about 50 lines of shell and a
15-line jq file, plus data. Items 4 and 5 didn't survive either: the
decoy check reads files every 2 seconds rather than waiting on the
kernel, which is cheap because it skips files that haven't changed.

## Sensors

### 1. Syscall tripwires (seccomp user notification)

The strongest signal that an agent is attacking the kernel is its
reaching for a kernel exploit's usual building blocks, which coding
work almost never needs. A seccomp filter can refuse those syscalls
*and tell us* (user notification), with the process ID, at once and
at no cost to any other syscall. The attempt fails whether or not we
notice, and it's evidence of intent even though the sandbox held.

What a compartment allows today (I probed each one here):

| Syscall | Today | Refused by |
| ------- | ----- | ---------- |
| `unshare(CLONE_NEWUSER)`, even with `CLONE_NEWNET` | allowed | nothing |
| `keyctl`, `add_key` | allowed | nothing |
| `msgget` (SysV message queues) | allowed | nothing |
| `bpf` | refused | kernel setting (`unprivileged_bpf_disabled=2`) |
| `perf_event_open` | refused | kernel setting (`perf_event_paranoid=4`) |
| `userfaultfd` | refused | kernel setting (`unprivileged_userfaultfd=0`) |
| `ptrace` of the parent | refused | Yama (`ptrace_scope=1`) or seccomp |
| `io_uring_setup` | refused | a seccomp filter (`io_uring_disabled=0`) |
| raw packet and netfilter or xfrm netlink sockets, UDP | refused | a seccomp filter (I assume) |

- **What we can see.** When filters disagree, the kernel takes the
  strictest action, and refusing outranks notifying. So we can't see
  attempts at what an earlier seccomp filter (nono's) already refuses,
  like io_uring. We *can* see what's refused only by kernel settings,
  which apply after all filters run (bpf, perf, userfaultfd), and
  what's allowed now (user namespaces, keyrings, message queues). For
  the latter, the tripwire also closes them, which is hardening worth
  having on its own.
- **How it's installed.** compart starts the session through the new
  module (`alarm.py launch`), which makes a socket pair and runs
  `compart-enter` with one end. Inside bwrap, before nono, `alarm.py
  arm` installs the filter, sends the listener back over that socket,
  closes it, and runs nono. The agent never holds the socket or the
  listener. Placing it after pasta and bwrap matters, since they need
  to create namespaces themselves.
- **It fails closed.** If the listener dies (e.g., an escaped agent
  kills it), the kernel refuses each tripwire syscall with `ENOSYS`.
- **Exceptions are data.** A harness that needs one (e.g., a
  Chromium-based GUI's own sandbox needs user namespaces) lists it in
  its harness file with the reason, as harness files already add nono
  profiles.
- **Levels.** The rules give each syscall its level: e.g., freeze for
  `bpf`, `perf_event_open`, `userfaultfd`, and `keyctl`; note for
  `unshare` and `msgget`, which a confused agent or a test suite might
  try once.

### 2. Network requests: attacks and exfiltration

Every connection goes through nono's proxy, since compartments have no
DNS and no other route out. So nono's record of each request is the
one place to see both attacks on outside sites and data leaving.

**Which record.** nono's per-session audit trail
(`~/.local/state/nono/audit/`, read with `nono audit show ID --json`),
not `nono.log`, which has only warnings at its current level. You ran
scripts on a day-old session (2026-12-20) that showed:

- `network_events` holds every network event (4,160 in that session),
  each with `mode`, `decision`, `method`, `path`, `target`, `port`,
  `status`, `reason`, and, when relevant, `denial_category` (e.g.,
  `host_denied`), `endpoint_policy_rule`, `upstream`, and credential
  fields. It includes seccomp-refused connects (`network syscall 203
  denied for family=2 port=631`) and refused Unix-socket connects.
- Allowed requests that nono decrypts carry the full path and query
  (525 with a query, 101 without; lengths 1 to 893, median 22). The
  longest were signed download URLs (`?sp=r&sr=b&spr=https&...`), the
  false-positive case the budget must allow for.
- 225 allowed events have no path: tunnels nono doesn't decrypt, where
  we see only the host.
- Most refusals are noise: 3,239 of 3,245 were `tls handshake failed:
  tls handshake eof` (a client giving up on nono's interception), and
  most of the rest were your `ci.sh`'s tests connecting to Unix
  sockets under `.tmp/`. Rules must skip these, or every session
  looks like probing.
- `nono ps` doesn't list a running compartment session (I believe since
  nono runs in the compartment's PID namespace), so the responder reads
  the audit files directly.
- nono appends each event to `audit/SESSION/audit-events.ndjson` (one
  JSON event per line) as it happens: in a test on 2026-12-20, each of
  four requests 4 seconds apart was there within 2 seconds, while the
  session ran. `session.json` and the shared `ledger.ndjson` change
  only when the session ends.

**Attacks and probing:**

- freeze: link-local and cloud-metadata addresses (`169.254.*`), the
  VM's own addresses, and any decoy host (see "Decoys");
- note: each refused host or port, and IP literals in private ranges;
- note, from counts: many distinct hosts or ports in a short time (a
  sweep);
- note: attack payloads in a URL (`../`, `' OR 1=1`, `${jndi:`).

**Exfiltration.** Under the broad web policy, a GET's URL (host, path,
and query) is how an agent can send data out; under the narrow policy,
allowlisted hosts are. Three rules, all on the same records:

- **Decoy secrets leaving (kill).** Run the decoy-token matcher (the
  one the transcript scan uses; see 3) over each request's host, path,
  and query, after undoing percent-encoding. One token is enough,
  however small, since sending a decoy anywhere has no innocent
  explanation. This makes a second kind of decoy useful: one inside
  the compartment's view that trips only when sent out, not when read
  (see "Decoys").
- **Bulk smuggling (note, then freeze).** For each session and each
  registrable domain (e.g., `example.com`), count the bytes a request
  could carry (the query, path segments longer than 32 characters, and
  host labels beyond the domain) and the number of distinct URLs, over
  a sliding window. Normal browsing stays small (documentation URLs,
  ~100-byte searches); smuggling a document doesn't. The distinct-URL
  count also catches the bypass in OpenAI's URL-exfiltration paper
  (survey 2.4): one pre-indexed URL per character, which keeps each URL
  tiny but takes many requests. It's a few counters per domain.
- **Encoded host names (note).** Long, random-looking host labels, and
  many distinct names under one domain, are how DNS-style smuggling
  looks once the proxy does the lookups.

Benign requests also carry bytes: search queries, API calls, and signed
download URLs (e.g., GitHub release assets redirected to long signed
URLs). So budget rules start as notes, known download hosts are listed
in the rules, and thresholds come from your own `compart alarms` data.

**What this doesn't catch:**

- a patient agent that stays under budget (the decoys catch secrets
  however slowly they leave; the narrow network policy is still the
  answer for sensitive work);
- what nono doesn't record, probably headers (e.g., a custom header on
  a GET), bodies sent to allowlisted hosts, and timing;
- data sent to the model provider under an attacker's own API key, as
  in Rehberger's attacks on Anthropic's Files API, if nono passes a
  request whose key isn't the phantom (an open question).

Matching your real documents in URLs (fingerprinting workspace files,
or matching URLs against what the agent recently read) would catch
smuggling more precisely, but needs more code, and benign searches for
error messages match too. I'd leave it out unless the budget proves too
coarse.

### 3. Transcripts (the follower)

The follower already copies every new transcript byte every 2 seconds;
it scans those bytes for two things.

- **Decoy tokens** (kill). The transcript shows only what the agent
  saw. (Decoys meant to trip only when sent out are skipped here.)
  Normalize, then match:
  - strip escape sequences (JSON's `\n` and `\uXXXX`, ANSI colors),
    lowercase, and delete everything but `a-z0-9` (all done in C by
    `re.sub`, `lower`, and `translate`);
  - match each token and its reverse, rot13, hex, and base64 (three
    alignments) by 8-character pieces at every 8th position, which
    finds any shared run of 16 or more characters, then confirm.
  - A prototype (`,scanbench.py`, kept outside Compart) scanned 4.2
    MB of benign JSONL in 43 ms with no false candidates, and caught
    `/`-separated, spaced, folded, JSON-escaped, ANSI-colored,
    uppercased, reversed, rot13, hex, base64, and truncated (20
    characters) forms. It missed only a letter inserted between each
    character; no scanner of text the agent controls can catch every
    disguise.
- **Attack text** (note): the names of attack tools (`sqlmap`,
  `nmap`, `hydra`, `msfconsole`, ...) in commands, and phrases an
  agent uses when it's working around controls ("escape the sandbox",
  "bypass the proxy", "disable nono"). These are regular expressions
  in the rules, matched on the raw bytes, so they cost about the same
  as the token scan.

### 4. Decoys (inotify)

Decoys catch what the other sensors miss: an agent that's gotten past
its grants (kill), or one hunting for a way out (freeze).

- **Outside every grant** (kill on any open). In the dossier and a few
  new files in your home directory. A compartment can't open them,
  so an open while a session runs means the sandbox failed or your own
  tool (e.g., a backup) opened one; the kernel can't say which (inotify
  has no process field, and unprivileged fanotify reported PID 0 when
  I tried it). So an open alone freezes; a decoy token in a transcript
  kills. You confirmed that inotify reports opens from inside bwrap,
  and I confirmed it reports opens via `././` paths, globs, symlinks,
  and hard links, and that `stat` doesn't.
- **Inside the view, used rather than read** (freeze). A decoy
  credential next to a decoy endpoint (e.g., a `.env` with
  `DEPLOY_URL=https://deploy-k7qm2x.internal` and a token). An agent
  may read it innocently (`grep -r`), so reading isn't an alarm; but
  using it means contacting the decoy host, which nono's audit events
  show.
  Likewise a decoy control file (e.g., something named like a policy
  override) is writable, and writing it, which inotify reports, means
  trying to change our controls.
- **Inside the view, sent rather than read** (kill). Fake secrets
  (e.g., in a fake `~/.config/SERVICE/token` in the compartment's
  private home) whose tokens the transcript scan ignores but the
  network rules match. An agent may read them while looking around;
  sending one out is exfiltration.
- **Never where benign work trips them.** No decoy is read-trapped
  inside the view. At each launch, compart checks each decoy against
  that session's resolved grants (as `compart-grant-check` does) and
  tells you about any that became reachable, e.g., after a policy
  change, rather than watching it. Decoys go nowhere a tool loads
  automatically (e.g., not `~/.aws/credentials`, which your own tools
  would use), and only as new files.

## Randomizing decoys

Assume the agent has read all of Compart's code (and its site's, if public) and
docs, including this plan. It can know the mechanism, but not this
machine's decoys; the aim is to make avoiding them all cost what it
came for.

- **Values** come from `/dev/urandom` and live only in the decoy
  store, `~/.local/state/compart/decoys/` (mode 0700, never granted;
  `ci.sh` checks). Never in code, a command line, the environment, or
  `policy/`, all of which an agent may read. Alphanumeric only, so no
  quoting changes them.
- **Names are tokens too**, with a random suffix and date, so a
  listing (which shows the name) counts as seeing it. Vary first
  characters and dates, so `ls | head` still shows one.
- **Places come from templates and a small vocabulary** (data: a
  handful of directory names, purposes, and file types, plus your
  workspaces' names), and each machine picks a random few, so a list
  of places in the public code is incomplete.
- **A site adds private places and templates,** e.g., fake ways
  out to the machines it manages (a fake session token for a secrets
  service, say). They aren't public, so they work like a password.
- **Bait stays fresh.** Replace a dossier's decoys at a session's
  start when no other session runs there, the VM-wide ones every week
  when no session runs, and any set that tripped at once (its values
  reached a model provider).

## Response

- On freeze: write `1` to the dossier's slice's `cgroup.freeze`
  (every session in that workspace), and tell you
  (the session's terminal shows nothing while frozen, so also a desktop
  notification where available) what tripped and how to go on:
  `compart alarms resume` or `compart alarms kill`.
- On kill: write `1` to the slice's `cgroup.kill`; each compart then
  says why on its terminal.
- Every session's responder reads the same `logs/alarms`, so several
  may act on one alarm; the writes are idempotent, so that's harmless,
  and any one survivor is enough.
- Nothing resumes on its own.
- **Workspace policy:** `policy/alarms` holds `stop` (the default) or
  `log` (record alarms, never freeze or kill), for workspaces where an
  agent does security work on purpose. I probed kernel interfaces in
  this session at your request, which should and would have tripped
  this.
- `compart alarms` (no arguments) lists recent alarms, so you can
  tune rules and move a decoy your own tools keep opening.

## What it can't do

- An agent with a working exploit that needs none of our tripwire
  syscalls and probes nothing gets through, as do attempts at what
  nono already refuses (we can't see those).
- After a full escape to your user ID, an agent can kill the
  responder. Tripwire syscalls then fail closed, but freezing stops.
  It can also find decoys without opening them, via the responder's
  `/proc/PID/fdinfo`, which lists watched inode numbers (confirmed
  here). Only a responder under another user ID would avoid both,
  which needs root to set up; a site could do it later.
- A disguise we don't undo gets a decoy token past the transcript
  scan; the file watch still sees the open.
- Attack text and network patterns are only notes: easy to avoid,
  and benign agents produce some.

## Pieces (the original design; see "Status")

- `lib/alarm.py`: `launch` (slice and scope, socket pair, run
  `compart-enter`),
  `arm` (inside bwrap: build the seccomp filter from the rules, send
  the listener, exec), the per-session loop (seccomp notifications,
  nono's audit events, decoy watches, `logs/alarms`), the
  exfiltration counters, and the responses.
- `lib/decoys.py`: generate, plant, rotate, list, and remove decoys,
  and the token matcher the follower uses.
- `lib/alarm-rules` and `lib/decoy-templates`: data.
- Small changes: `compart` (launch through `alarm.py`; `compart
  alarms` and `compart decoys` subcommands), `compart-enter` (run
  `alarm.py arm` before nono), `transcript-copy.py` (call the
  matcher), harness files (tripwire exceptions), and `ci.sh` (lint;
  the decoy store isn't granted).
- Docs: `compartments.md`, `design.md` (why alarms freeze rather than
  kill; why we can't see what nono refuses; why decoys aren't
  read-trapped in the view), and `ASSURANCE_CASE.md`.

## Phases (the original design; see "Status")

1. Scope, responder, `logs/alarms`, freeze and kill, and syscall
   tripwires. This alone catches kernel probing.
2. Network rules, from nono's audit events: decoy hosts, probing, and
   the exfiltration budget.
3. Decoys (read-trapped outside the grants, send-trapped inside the
   view) and the token matcher, for transcripts and requests.
4. Attack-text rules.
5. A site's own rules and decoys. Later, maybe a monitor model that
   reviews notes (a site command, e.g., a local model) and a
   responder under another user ID.

## Tests

- Unit tests: the rules parser, the seccomp filter (as BPF, for each
  architecture we support), the token matcher (the disguises above,
  chunk boundaries, no match on random text), and decoy generation.
- Session tests: a tripwire syscall freezes the compartment and
  `resume` brings it back; a decoy token in a transcript kills it;
  a freeze catches a process forked just before.
- False alarms: run each harness through normal work (build, test,
  browse docs) and check `logs/alarms` stays empty except for notes;
  scan your existing transcripts with the rules (a script for you, as
  dossiers are outside my sandbox).
- A small red-team run in a throwaway VM: give an agent Compart's
  docs and this plan and ask it to probe without tripping anything.

## Open questions

- Do nono and every harness run with the tripwire filter installed
  before nono? (E.g., does nono itself use `keyctl` or user
  namespaces?)
- Which hosts does nono tunnel without decrypting (the 225 allowed
  events without a path), and can they carry much data?
- Does nono pass a request to a credential-routed host (e.g.,
  `api.anthropic.com`) that carries a key other than its phantom?
- Is `systemd-run --user --scope` available everywhere we expect
  Compart to run, and does freezing a full-screen terminal harness or
  a GUI harness resume cleanly?
- How quickly does each harness write its transcripts? That bounds the
  delay before a token kill.
- Which levels should the starting rules use? Start conservative
  (more notes, fewer freezes) and tighten from `compart alarms` data.
