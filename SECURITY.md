# Security policy

## Reporting a vulnerability

Please report a vulnerability privately, through GitHub: on
<https://github.com/david-a-wheeler/compart/security>, choose "Report a
vulnerability". Don't open a public issue for it, and please give me a
chance to fix it before you disclose it; I'll tell you when it's fixed.

Tell me what an agent in a compartment can do that it shouldn't (e.g.,
read another workspace, change its own dossier, or reach a local
service), or what a workspace's contents can make `compart` or git do,
and how. A command or script that shows it helps most.

Compart is maintained by one person, so I can't promise a response
time, but I'll take any credible report seriously, and I'll credit you
when I fix it unless you'd rather I didn't.

## What counts

The latest commit on `main` is the only supported version.

A vulnerability is a way around one of Compart's security requirements
(`ASSURANCE_CASE.md`, section 1), by an adversary its threat model
covers (section 2). The residual risks that `ASSURANCE_CASE.md` lists
(section 9), and the known exposures in `profiles/README.md`, are
documented limits, not vulnerabilities, though I'd welcome ideas for
removing them.

A bug in one of Compart's components (nono, bubblewrap, or pasta) or
the kernel belongs with that project. Report it here too if Compart
makes it worse, or could guard against it.
