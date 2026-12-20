# Compart's nono profiles

`install.sh` installs each in `~/.config/nono/profiles`, leaving one
you've changed since (it's newer, and differs) alone, with a warning.

Grant reads of public programs and data, but never a path with a
significant chance of holding credentials (keys, tokens, passwords),
even if most of it is public: grant the narrowest directory that holds
only public content. On Linux, nono can't deny a file inside a granted
directory, so a too-broad grant can't be patched later with a deny
rule. Record here any known exposure we can't avoid.

- `compart.json`: what every Compart launch should have beyond what
  the harness's own profile grants. Compart adds it to every launch
  (`--extends compart`), so this one file covers every harness, and
  your own nono `default` profile (if you have one) is yours alone.
  Its files: `~/.rbenv`, `~/.gitconfig`,
  `~/.agents` (e.g., skills), program and header directories nono lacks
  (e.g., `/usr/libexec` and `/usr/include`, so gcc works), the dpkg
  database, small read-only `/etc` files that programs read at startup,
  the generated spelling dictionaries (so aspell works) and Ghostscript
  font maps and CMaps under `/var/lib`, the XML and SGML catalogs, and
  local documentation: the man-page configuration and index cache (so
  `man`, `apropos`, and `whatis` work in the sandbox) plus
  `/usr/local/share` and the man, info, and doc directories under
  `/usr/local`, `/opt`, and `~/.local/share` for software installed
  outside the system package manager. It also grants programs and
  libraries that public package managers installed, so you can run them
  in the sandbox: pipx's virtual environments (`~/.local/share/pipx`,
  or `~/.local/pipx` in older pipx; the programs are linked from
  `~/.local/bin`), gems from `gem install --user-install`
  (`~/.local/share/gem/ruby` and the older `~/.gem/ruby`) and from
  `sudo gem install` for the system Ruby (`/var/lib/gems`), and nono's
  own `go_runtime` group (`~/go` and `/usr/local/go`). We grant only
  the gem directories, not their parents, because RubyGems keeps your
  API key beside them (e.g., `~/.local/share/gem/credentials`). For the
  same reason we don't grant `~/.bundle` or `~/.gemrc`, which can hold
  private gem servers' credentials. Some entries are absent on Ubuntu
  (e.g., `/etc/man_db.conf`, `/usr/man`, `/opt/man`) but cover other
  distributions, since nono silently skips nonexistent paths. The
  catch: a grant applies only if the path exists when the sandbox
  starts, so a directory you create afterward stays denied until you
  restart the sandbox. All of it is read-only, plus a connect-only
  grant for speech-dispatcher's socket, so agents can use `spd-say`
  (but not `spd-say -w`, which needs `/dev/shm`).

  It also holds the network policy every harness shares: nono's own
  `developer` network profile, plus our additions (one line per host).
  That turns on nono's proxy: the agent can reach only allowed hosts,
  can't make DNS queries itself (the proxy looks up a name only after
  the policy allows it), and on hosts that accept writes (including
  model providers, Hugging Face, and Wikipedia) can make only GETs,
  HEADs, and a few read-only POSTs (e.g., git fetch and GitHub GraphQL).
  It also refuses known exfiltration sinks (request catchers, tunnels,
  and paste sites). `tests/agent-network-test.sh` (run by hand) checks
  it. This narrow list is all that applies when a workspace's policy
  (`extends`) doesn't list `compart-read-most-sites`; when it does,
  `compart` adds it (below). For one more host for one run in a narrow
  workspace, set `NONO_ALLOW_DOMAIN` (one host), e.g.,
  `NONO_ALLOW_DOMAIN=docs.example.org compart claude`.
  Don't add a wildcard (`*.example.org`) for a domain whose subdomains
  outsiders can register or delegate (e.g., a dynamic DNS service): they
  could read what the agent sends in the subdomain's name, even in a
  lookup alone.

  Known exposure: the packs' runtime groups grant all of `~/.cargo`,
  where `cargo login` stores your crates.io token
  (`~/.cargo/credentials.toml`). So don't run `cargo login` where
  agents run; publish from somewhere else, or pass the token for one
  command in `CARGO_REGISTRY_TOKEN`.

  Known exposure: every profile reads `~/.gitconfig`, so git works as
  you've set it up. Some people keep tokens there (e.g., in
  `http.extraheader`, or a URL with a password in `url.*.insteadOf`).
  Keep them in a credential helper's store instead, which no profile
  grants.
- `compart-read-most-sites.json`: GET and HEAD to every host under every
  TLD (one `*.<tld>` entry each), which `compart` adds to every launch
  whose workspace's `extends` policy lists it (a new workspace's does,
  except under `~/sensitive`). `../update-read-most-sites-profile.sh`
  regenerates it from IANA's TLD list; run it now and then. With it,
  the proxy looks up any name the agent asks for, so an agent can leak
  data in a name to whoever runs that domain's name servers, as it can
  in a GET's URL (see `../ASSURANCE_CASE.md`, "Residual risks").
- `compart-loopback.json`: listening on port 0 and every port in Linux's
  ephemeral range (32768 to 60999), which `compart` adds to every
  launch, so programs that let the kernel pick a port work in a
  compartment, whose loopback is its own. `compart` refuses to start if
  a port it forwards from the VM is in that range. See
  `compartments.md`, "Ports".
- `compart-sh.json`: what `compart sh` uses: nono's own
  `linux-host-compat`, plus the groups the harness packs add for the
  tools agents run (language runtimes, git's config), with a writable
  workspace, and bash's startup files (e.g., `~/.bashrc`) readable but
  not writable. So never put secrets in them.
- `compart-claude.json`: what `compart claude` uses: `nolabs-ai/claude`
  plus only Claude Code's own hosts (its API and login), since other
  harnesses don't need them. It also undoes the pack's shared `TMPDIR`
  (`~/.claude/tmp/claude-$UID`), so Claude's temp files go in the
  compartment's own `/tmp` (which also keeps `nono why --self`
  working). It sets `DISABLE_TELEMETRY` and
  `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC`, since the network policy
  refuses that traffic anyway and each refusal fills nono's log. Its
  `oauth_capture` keeps your real Claude tokens in nono's own state and
  gives Claude only phantoms (see `compartments.md`, "Claude's login").
- `compart-gemini.json`: what `compart gemini` uses. nono has no pack
  for Gemini CLI, so it extends nono's `default`, as the packs do, with
  the same groups and `~/.gemini`. Its `oauth_capture` keeps your real
  Google tokens in nono's own state and gives Gemini only phantoms, and
  limits where the real ones work (see `compartments.md`, "Gemini's
  login").
- `compart-agy.json`: what `compart agy` uses: the same as
  `compart-gemini.json`, but for Antigravity's hosts (see
  `compartments.md`, "Antigravity's login"). nono's
  `nolabs-ai/antigravity` pack adds little but reading all of
  `~/.gemini`, so we don't use it.
- `compart-agy-gui.json` and `compart-agy-ide.json`: what `compart
  agy-gui` (the Antigravity App) and `compart agy-ide` (the Antigravity
  IDE) use: `compart-agy`, plus each one's own state (and the IDE's
  extensions), which are each compartment's own.
