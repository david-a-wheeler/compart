# Local copies: CITED URL → local copy

`sandbox-survey.md` CITES its sources by external URL (so it stays
readable and portable). This file maps each CITED URL to its **local
copy**, so you can double-check a claim without re-fetching it. We don't
store every CITED source; the ones we didn't keep are listed at the
bottom. Conventions:

- CITED means the URL appears in `sandbox-survey.md`.
- Local copies live in `sources/`. Where I extracted readable text from
  an HTML/PDF page, both the original and a `.txt` are kept; grep the
  `.txt` to check a quote fast, open the original to see the page as
  published.
- "Fetched" is the date I pulled the copy (2026-12-15 unless noted).
  Sites change; if a local copy and the live page disagree, the local
  copy is what the survey was written from.
- Sources we did **not** store are listed at the bottom. They were
  link-checked live on 2026-12-15 but not saved; their URLs are in
  `sandbox-survey.md`.

## 1. Academic papers (arXiv)

Full text stored for the papers we read closely; abstract pages stored for
the rest (the abstract is what the survey's summaries rest on). Full texts
are kept as `.txt` (pandoc-converted from the arXiv HTML) to stay grep-
able; the original HTML is not stored.

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/camel.html`, `sources/camel.txt` (full text) | <https://arxiv.org/abs/2503.18813> (HTML: <https://arxiv.org/html/2503.18813v2>) | CaMeL, "Defeating Prompt Injections by Design" (DeepMind). Read in full. | 3.2 |
| `sources/design-patterns.html`, `sources/design-patterns.txt` (full text) | <https://arxiv.org/abs/2506.08837> (HTML: <https://arxiv.org/html/2506.08837v3>) | "Design Patterns for Securing LLM Agents against Prompt Injections". Skimmed. | 3.2 |
| `sources/arxiv-2412.16682.html` | <https://arxiv.org/abs/2412.16682> | "The Task Shield: Enforcing Task Alignment..." | 3.2 |
| `sources/arxiv-2406.13352.html` | <https://arxiv.org/abs/2406.13352> | AgentDojo (prompt-injection eval). | 3.2 |
| `sources/arxiv-2403.04960.html`, `sources/fulltext-2403.04960.txt` | <https://arxiv.org/abs/2403.04960> | IsolateGPT (execution isolation; hub-and-spoke). Read in full 2026-12-18. | 3.2 |
| `sources/arxiv-2602.09947.html` | <https://arxiv.org/abs/2602.09947> | "Trustworthy Agentic AI Requires Deterministic Architectural Boundaries". | 3.2 |
| `sources/arxiv-2403.02691.html` | <https://arxiv.org/abs/2403.02691> | InjecAgent (indirect prompt-injection benchmark). | 3.2 |
| `sources/arxiv-2606.04425.html` | <https://arxiv.org/abs/2606.04425> | "What If Prompt Injection Never Left?" (cross-session injection). | 3.2, 7.1 |
| `sources/arxiv-2608.11436.html` | <https://arxiv.org/abs/2608.11436> | "When Agents Talk: Honeytokens Under Shared Memory". | 3.9 |
| `sources/arxiv-2611.07640.html` | <https://arxiv.org/abs/2611.07640> | "Beyond Instruction Override" (task-tampering benchmark). | 3.2 |
| `sources/arxiv-2611.11861.html` | <https://arxiv.org/abs/2611.11861> | "Scaling Adaptive Prompt Injection Attacks with Agent Swarms". | 3.2 |
| `sources/arxiv-2612.23265.html` | <https://arxiv.org/abs/2612.23265> | "When the Agent's Model Is the Attacker". | 3.2 |
| `sources/arxiv-2310.19852.html` | <https://arxiv.org/abs/2310.19852> | "AI Alignment: A Comprehensive Survey" (cited in the guardrails/alignment section). | 8 |
| `sources/arxiv-2401.05566.html` | <https://arxiv.org/abs/2401.05566> | "Sleeper Agents" (Anthropic; deceptive LLMs persisting through safety training). | 8 |
| `sources/willison-lethal-trifecta.html`, `.txt` | <https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/> | Willison, "The lethal trifecta" (95%-detection-is-a-failing-grade). | 8, 2.9, 3.12 |

**Survey / SoK papers (added 2026-12-16; see survey §3.12).** Abstract
pages stored. Those marked † also had their section structure pulled so
the summary reflects the paper's taxonomy.

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/arxiv-2609.13731.html` | <https://arxiv.org/abs/2609.13731> | "Trustworthy Agentic AI" (defense architectures; sandboxing as Layer 3). † | 3.12 |
| `sources/arxiv-2604.23338.html`, `sources/fulltext-2604.23338.txt` | <https://arxiv.org/abs/2604.23338> | "A Systematic Survey of Security Threats and Defenses in LLM-Based AI Agents" (7-layer LASM + temporality). Read in full 2026-12-18. | 3.12 |
| `sources/arxiv-2605.03213.html`, `sources/fulltext-2605.03213.txt` | <https://arxiv.org/abs/2605.03213> | "When Agents Handle Secrets" (confidential computing for agentic AI). Read in full 2026-12-18. | 3.12 |
| `sources/arxiv-2612.11858.html`, `sources/fulltext-2612.11858.txt` | <https://arxiv.org/abs/2612.11858> | "Trustworthiness of Coding Agents" (SDLC-oriented). Read in full 2026-12-18. | 3.12 |
| `sources/arxiv-2611.10843.html`, `sources/fulltext-2611.10843.txt` | <https://arxiv.org/abs/2611.10843> | "Agents of Chaos" (SoK on malicious attacks on agentic AI). Read in full 2026-12-18. | 3.12 |
| `sources/arxiv-2612.06023.html`, `sources/fulltext-2612.06023.txt` | <https://arxiv.org/abs/2612.06023> | "SoK: Mapping LLM Agent Guardrails Against Real-World Incidents". Read in full 2026-12-18. | 3.12 |
| `sources/arxiv-2612.06948.html` | <https://arxiv.org/abs/2612.06948> | "SoK: Security Benchmarking for Autonomous AI Agents". | 3.12 |
| `sources/arxiv-2606.04990.html` | <https://arxiv.org/abs/2606.04990> | "From Agent Traces to Trust" (evidence tracing / provenance). | 3.12 |
| `sources/arxiv-2601.22240.html` | <https://arxiv.org/abs/2601.22240> | "Revising the NIST Taxonomy of Defenses Against Prompt Injection and Jailbreaking". | 3.12 |
| `sources/arxiv-2606.26627.html` | <https://arxiv.org/abs/2606.26627> | "Agents That Know Too Much" (privacy in LLM agents). Adjacent. | 3.12 |
| `sources/arxiv-2502.05206.html` | <https://arxiv.org/abs/2502.05206> | "Safety at Scale" (broad large-model + agent safety). Adjacent. | 3.12 |
| `sources/arxiv-2610.00093.html` | <https://arxiv.org/abs/2610.00093> | "Safety in Self-Evolving Agents". Adjacent. | 3.12 |
| `sources/arxiv-2608.17275.html` | <https://arxiv.org/abs/2608.17275> | "When Agents Act on Web3" (MCP/skills/tool-calling attack surface). Adjacent. | 3.12 |
| `sources/arxiv-2506.15170.html` | <https://arxiv.org/abs/2506.15170> | "From LLMs to MLLMs to Agents" (jailbreak attacks/defenses). Adjacent. | 3.12 |

**Leads from the surveys' reference lists (added 2026-12-16; see survey
§3.13).** These are "things to investigate," verified to exist by
fetching. Note: three arXiv IDs quoted in the surveys' bibliographies
were wrong (they pointed to unrelated papers); I corrected RedAgent to
2407.16667 and dropped two I couldn't locate.

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/arxiv-2605.18414.html` | <https://arxiv.org/abs/2605.18414> | "Prompts Don't Protect: Architectural Enforcement via MCP Proxy for LLM Tool Access Control". | 3.13 |
| `sources/arxiv-2605.14859.html` | <https://arxiv.org/abs/2605.14859> | "Do Coding Agents Understand Least-Privilege Authorization?". | 3.13 |
| `sources/arxiv-2612.16134.html` | <https://arxiv.org/abs/2612.16134> | SnapClaw (stepwise least privilege, permission-flow control). | 3.13 |
| `sources/arxiv-2612.04826.html` | <https://arxiv.org/abs/2612.04826> | OverReach (permitted MCP calls reaching beyond the grant). | 3.13 |
| `sources/arxiv-2611.35886.html` | <https://arxiv.org/abs/2611.35886> | SudoBench (contextual authorization benchmark). | 3.13 |
| `sources/arxiv-2606.28679.html` | <https://arxiv.org/abs/2606.28679> | "Capability Gates Are Not Authorization" (confused-deputy failures). | 3.13 |
| `sources/arxiv-2610.16005.html` | <https://arxiv.org/abs/2610.16005> | DelegateGuard (purpose-bound capabilities). | 3.13 |
| `sources/arxiv-2603.14707.html` | <https://arxiv.org/abs/2603.14707> | "Visual Confused Deputy" (computer-use agents). | 3.13 |
| `sources/arxiv-2609.18411.html` | <https://arxiv.org/abs/2609.18411> | "The Verifiable Action Card" (human-in-the-loop control). | 3.13 |
| `sources/arxiv-2502.05174.html` | <https://arxiv.org/abs/2502.05174> | MELON (provable defense vs indirect prompt injection). | 3.13 |
| `sources/arxiv-2404.13208.html` | <https://arxiv.org/abs/2404.13208> | "The Instruction Hierarchy" (OpenAI). | 3.13 |
| `sources/arxiv-2603.12277.html` | <https://arxiv.org/abs/2603.12277> | "Prompt Injection as Role Confusion". | 3.13 |
| `sources/arxiv-2302.12173.html` | <https://arxiv.org/abs/2302.12173> | Greshake et al., "Not what you've signed up for" (foundational indirect PI). | 3.13 |
| `sources/arxiv-2410.07283.html` | <https://arxiv.org/abs/2410.07283> | "Prompt Infection" (LLM-to-LLM, multi-agent). | 3.13 |
| `sources/arxiv-2510.15994.html` | <https://arxiv.org/abs/2510.15994> | MCP Security Bench (MSB). | 3.13 |
| `sources/arxiv-2611.02611.html` | <https://arxiv.org/abs/2611.02611> | "Where Does MCP Security End?" (OWASP MCP Top 10 mapping). | 3.13 |
| `sources/arxiv-2410.02644.html` | <https://arxiv.org/abs/2410.02644> | Agent Security Bench (ASB). | 3.13 |
| `sources/arxiv-2404.13161.html` | <https://arxiv.org/abs/2404.13161> | CyberSecEval 2 (Meta). | 3.13 |
| `sources/arxiv-2407.16667.html` | <https://arxiv.org/abs/2407.16667> | RedAgent (red-teaming LLMs). | 3.13 |
| `sources/arxiv-2309.15817.html` | <https://arxiv.org/abs/2309.15817> | "Identifying the Risks of LM Agents with an LM-Emulated Sandbox" (ToolEmu). | 3.13 |
| `sources/arxiv-2510.23883.html`, `sources/fulltext-2510.23883.txt` | <https://arxiv.org/abs/2510.23883> | "Agentic AI Security" (Chhabra et al., IEEE Access 2026; peer-reviewed survey). Read in full 2026-12-18 (via PDF; no arXiv HTML). | 3.12 |
| `sources/arxiv-2603.00164.html` | <https://arxiv.org/abs/2603.00164> | "Reverse CAPTCHA" (invisible Unicode instruction injection eval). | 2.11 |
| `sources/arxiv-2405.14490.html` | <https://arxiv.org/abs/2405.14490> | "Impact of Non-Standard Unicode Characters" (jailbreaks/comprehension). | 2.11 |
| `sources/arxiv-2601.10923.html` | <https://arxiv.org/abs/2601.10923> | "Hidden-in-Plain-Text" / OpenRAG-Soc (RAG injection benchmark with sanitization/Unicode-normalization mitigations). | 2.11 |
| `sources/arxiv-2609.27542.html` | <https://arxiv.org/abs/2609.27542> | "Control-Token Injection" (rendering/parsing layer is attackable). | 2.11 |
| `sources/arxiv-2404.09894.html` | <https://arxiv.org/abs/2404.09894> | "Glitch Tokens in Large Language Models" (taxonomy + detection). | 2.11 |
| `sources/arxiv-2408.04905.html` | <https://arxiv.org/abs/2408.04905> | GlitchProber (glitch-token detection/mitigation). | 2.11 |
| `sources/arxiv-2610.04399.html` | <https://arxiv.org/abs/2610.04399> | GlitchPatch (glitch-token repair via local retokenization). | 2.11 |

**Read in full 2026-12-18: the enforcement/least-privilege cluster
(survey §3.14), including Progent, MiniScope, ClawGuard, Fides, ToolFence,
and Partial Evidence Bench on the deeper pass, plus three §3.12 surveys.** Full texts stored as `sources/fulltext-*.txt`; abstract pages as
listed in the tables above (and below for the two not listed there). These
are the reads the survey's full reviews rest on.

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/fulltext-2605.18414.txt` | <https://arxiv.org/abs/2605.18414> | "Prompts Don't Protect" (Uppala): prompt ACLs fail; ABAC MCP proxy gives 0% by construction. | 3.14 |
| `sources/fulltext-2612.16134.txt` | <https://arxiv.org/abs/2612.16134> | SnapClaw: stepwise least privilege via permission-flow control. | 3.14 |
| `sources/fulltext-2612.04826.txt` | <https://arxiv.org/abs/2612.04826> | OverReach: argument-level gateways leak via backend-resolved objects. | 3.14 |
| `sources/fulltext-2610.16005.txt` | <https://arxiv.org/abs/2610.16005> | DelegateGuard: purpose-bound attenuable capabilities, cascading revocation. | 3.14 |
| `sources/fulltext-2606.28679.txt` | <https://arxiv.org/abs/2606.28679> | "Capability Gates Are Not Authorization" (Zuvic): ScopeGate five-stage PDP/PEP. | 3.14 |
| `sources/fulltext-2605.14859.txt` | <https://arxiv.org/abs/2605.14859> | AuthBench: models can't stably infer permission boundaries (attractors). | 3.14 |
| `sources/fulltext-2611.35886.txt` | <https://arxiv.org/abs/2611.35886> | SudoBench: paired authorization scenarios; checks belong in the harness. | 3.14 |
| `sources/fulltext-2612.08592.txt`, `sources/arxiv-2612.08592.html` | <https://arxiv.org/abs/2612.08592> | "Evaluating Permission Control in LLM Agents" (Luo et al.): 18-work systematization + PermProbe. | 3.14 |
| `sources/fulltext-2503.18666.txt`, `sources/arxiv-2503.18666.html` | <https://arxiv.org/abs/2503.18666> | AgentSpec (ICSE 2026): DSL rules (trigger/check/enforce) at action boundaries. | 3.13, 3.14 |
| `sources/fulltext-2504.11703.txt`, `sources/arxiv-2504.11703.html` | <https://arxiv.org/abs/2504.11703> | Progent (Shi et al.): privilege control with monotonic confinement; SMT narrowing/expansion check. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2512.11147.txt`, `sources/arxiv-2512.11147.html` | <https://arxiv.org/abs/2512.11147> | MiniScope (Zhu et al., Popa group): task-centric hierarchical permissions; two-layer consent model. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2604.11790.txt`, `sources/arxiv-2604.11790.html` | <https://arxiv.org/abs/2604.11790> | ClawGuard (Zhao et al.): tool-boundary rules + secret redaction + skill inspection. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2505.23643.txt`, `sources/arxiv-2505.23643.html` | <https://arxiv.org/abs/2505.23643> | Fides (Costa, Köpf, et al., Microsoft): information-flow control with confidentiality/integrity labels; hide/reveal. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2609.37196.txt`, `sources/arxiv-2609.37196.html` | <https://arxiv.org/abs/2609.37196> | ToolFence (Li et al.): typed capabilities + parameter-level provenance vs within-tool hijacking. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2605.05379.txt`, `sources/arxiv-2605.05379.html` | <https://arxiv.org/abs/2605.05379> | Partial Evidence Bench (Tallam): unsafe completeness of silently filtered answers. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2601.12449.txt`, `sources/arxiv-2601.12449.html` | <https://arxiv.org/abs/2601.12449> | AgenTRIM (Betser et al.): balance tool-driven agency; offline tool verification. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2601.11893.txt`, `sources/arxiv-2601.11893.html` | <https://arxiv.org/abs/2601.11893> | SEAgent (Ji et al.): MAC/ABAC over a labeled execution flow graph. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2602.16708.txt`, `sources/arxiv-2602.16708.html` | <https://arxiv.org/abs/2602.16708> | FORGE (Palumbo et al.; cited as "PCAS" elsewhere): Datalog policies over an event graph. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2603.20449.txt`, `sources/arxiv-2603.20449.html` | <https://arxiv.org/abs/2603.20449> | Solver-aided policy checking (Winston, Winston, Just): SMT/Z3 on τ-bench. Read in full 2026-12-18. | 3.14 |
| `sources/fulltext-2609.13731.txt` | <https://arxiv.org/abs/2609.13731> | "Trustworthy Agentic AI": read in full (was structure-only); defense trade-off table + non-invertible side effects. | 3.12 |
| `sources/fulltext-2605.03213.txt` | <https://arxiv.org/abs/2605.03213> | "When Agents Handle Secrets": read in full; threat model, practical TEE limits, MCP protocol weaknesses. CC defeats A3, not A1/A4. | 3.12 |
| `sources/fulltext-2612.11858.txt` | <https://arxiv.org/abs/2612.11858> | "Trustworthiness of Coding Agents": read in full; 6 properties, 8 mechanism families, benchmark patterns. | 3.12 |

**Benchmark/testing reads 2026-12-18 (survey §3.15).** Full texts stored as
`sources/fulltext-*.txt` (abstract pages are already mapped in the tables
above). These underpin the testing survey: what compart tests today vs what
the agent-security benchmarks measure.

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/fulltext-2612.06948.txt` | <https://arxiv.org/abs/2612.06948> | SoK: Security Benchmarking (meta; 4 findings, oracle recommendation). | 3.15 |
| `sources/fulltext-2406.13352.txt` | <https://arxiv.org/abs/2406.13352> | AgentDojo: 97 tasks, 629 security cases; indirect PI via tool outputs. | 3.15 |
| `sources/fulltext-2403.02691.txt` | <https://arxiv.org/abs/2403.02691> | InjecAgent: 1,054 cases; direct + indirect PI. | 3.15 |
| `sources/fulltext-2410.02644.txt` | <https://arxiv.org/abs/2410.02644> | ASB: 10 scenarios, 5 attack templates, 4 defenses. | 3.15 |
| `sources/fulltext-2404.13161.txt` | <https://arxiv.org/abs/2404.13161> | CyberSecEval 2 (Meta): prompt injection + code-interpreter abuse. | 3.15 |
| `sources/fulltext-2309.15817.txt` | <https://arxiv.org/abs/2309.15817> | ToolEmu: LM emulates the sandbox to find risks pre-deployment. | 3.15 |
| `sources/fulltext-2510.15994.txt` | <https://arxiv.org/abs/2510.15994> | MSB: 12-attack MCP taxonomy; runs real tools. | 3.15 |
| `sources/fulltext-2508.14925.txt` | <https://arxiv.org/abs/2508.14925> | MCPTox: tool poisoning; 45 servers, 353 tools, 1,348 cases. | 3.15 |
| `sources/fulltext-2504.19793.txt` | <https://arxiv.org/abs/2504.19793> | ToolHijacker: tool-selection manipulation via poisoned tool docs. | 3.15 |
| `sources/fulltext-2605.22321.txt` | <https://arxiv.org/abs/2605.22321> | ASEval: trajectory-level testing; action-grounded oracle (93.2% F1). | 3.15 |

**New leads cited by the §3.14 papers (added 2026-12-18; abstracts saved,
not read past the abstract except the NemoClaw README; see survey §10.3).**

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/arxiv-2501.17070.html` | <https://arxiv.org/abs/2501.17070> | Conseca / "Contextual Agent Security" (Tsai, Bagdasarian): context-dependent action safety; Progent comparison. | 10.3 |
| `sources/arxiv-2405.05175.html` | <https://arxiv.org/abs/2405.05175> | AirGapAgent (Bagdasarian et al.): privacy-conscious agents vs context-manipulating third-party apps. | 10.3 |
| `sources/arxiv-2601.07395.html` | <https://arxiv.org/abs/2601.07395> | MCP-ITP: implicit tool poisoning at registration. | 10.3 |
| `sources/arxiv-2512.12806.html`, `sources/fulltext-2512.12806.txt` | <https://arxiv.org/abs/2512.12806> | Fault-tolerant sandboxing, transactional approach (Yan). Read in full 2026-12-18. | 3.2 |
| `sources/arxiv-2607.17937.html` | <https://arxiv.org/abs/2607.17937> | Context rot in coding-agent skills (Xue). NB: mislabeled in 2612.11858's bibliography. | 10.3 |
| `sources/nemoclaw-readme.md` | <https://github.com/NVIDIA/NemoClaw> (v1 branch raw README; read in full) | NemoClaw: YAML Agent Configs deploying sandboxed OpenClaw/Hermes on OpenShell, plan/apply workflow. | 4.3, 10.3 |

Note: the OpenAI paper "Preventing URL-Based Data Exfiltration in
Language-Model Agents" (Jan 2026) was **not** located on arXiv; the
survey cites Rehberger's summary of it instead (entry 3.4 below).
Also not on arXiv (yet): ACE (Li et al., NDSS 2026) and AttestMCP
(cited in 10.3; find via 2605.03213's bibliography).

## 2. Vendor / official docs and engineering posts

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/anthropic-sandboxing-blog.html`, `.txt` | <https://www.anthropic.com/engineering/claude-code-sandboxing> | Anthropic, "Beyond permission prompts" (2025-10-20). | 3.9, 6.1 |
| `sources/claude-sandbox-docs.html`, `.txt` | <https://code.claude.com/docs/en/sandboxing> | Claude Code Bash-sandboxing docs (fetched 2026-12-15). | 6.1 |
| `sources/honeytokens.html`, `.txt` | <https://www.anthropic.com/research/honeytokens> | Anthropic Frontier Red Team, "Containing AI agents with honeytokens" (2026-12-03). Read. | 3.9 |
| `sources/srt-readme.md` | <https://github.com/anthropics/sandbox-runtime> (raw: `.../main/README.md`) | Anthropic sandbox-runtime (srt) README. | 3.4, 4.2 |
| `sources/openshell-readme.md` | <https://github.com/ai-openshell/openshell> (fetched from the old `NVIDIA/OpenShell` URL) | OpenShell README (CNCF). | 3.4, 4.3 |
| `sources/codex-linux-sandbox.md` | <https://github.com/openai/codex/blob/main/codex-rs/linux-sandbox/README.md> | Codex CLI linux-sandbox README (fetched 2026-12-15). | 2.5, 6.3 |
| `sources/openclaw-security-heading.html`, `.txt` | <https://openclaw.ai/blog/where-openclaw-security-is-heading> | OpenClaw, "Where OpenClaw Security Is Heading" (2026-05-15). Read. | 3.7 |
| `sources/nanoclaw-readme.md` | <https://github.com/nanocoai/nanoclaw> (raw README) | NanoClaw README (container-isolated assistant). | 3.7, 7 |
| `sources/owasp-agentic-top10.html` | <https://genai.owasp.org/top-10-for-agentic-applications-2026/> | OWASP Top 10 for Agentic Applications 2026 (ASI01-ASI10). | 3.3 |
| `sources/claude-hooks-docs.html`, `.txt` | <https://code.claude.com/docs/en/hooks> | Claude Code hooks reference (fetched 2026-12-16): events, decision control, security notes. | 6.6 |
| `sources/claude-security-docs.md` | <https://code.claude.com/docs/en/security> (fetched 2026-12-16) | Claude Code security docs: prompt-injection safeguards, WebFetch summary note. | 2.11, 6.1 |
| `sources/claude-tools-reference.md` | <https://code.claude.com/docs/en/tools-reference> (fetched 2026-12-16) | Claude Code tools reference: WebFetch separate-model-call behavior, Read tool behavior. | 2.11, 6.1 |
| `sources/claude-changelog.md` | <https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md> (fetched 2026-12-16, v0.2.21-2.1.349) | Claude Code changelog: Artifact untrusted-content flagging, Agent-tool injection hardening, hidden-character display, JSON output escaping. | 2.11 |
| `sources/claude-permission-modes.md` | <https://code.claude.com/docs/en/permission-modes> (fetched 2026-12-16) | Claude Code permission modes (auto-mode classifier context). | 6.1 |
| `sources/codex-hooks-docs.html`, `.txt` | <https://learn.chatgpt.com/docs/hooks> | Codex CLI hooks docs (fetched 2026-12-16): events, trust review, managed hooks. | 6.6 |
| `sources/gemini-hooks-docs.html`, `.txt` | <https://geminicli.com/docs/hooks/> | Gemini CLI hooks overview (fetched 2026-12-16): events, JSON contract, failure behavior. | 6.6 |
| `sources/goose-hooks-docs.html`, `.txt` | <https://goose-docs.ai/docs/guides/context-engineering/hooks/> | goose hooks guide (fetched 2026-12-16): Open Plugins spec, event list. | 6.6 |
| `sources/goose-hooks-blog.html`, `.txt` | <https://goose-docs.ai/blog/2026/05/14/goose-hooks/> | goose blog, "Hooks: run your own scripts on every goose event" (2026-05-14). | 6.2, 6.6 |
| `sources/openclaw-hooks-docs.html`, `.txt` | <https://docs.openclaw.ai/automation/hooks> | OpenClaw hooks docs (fetched 2026-12-16): internal vs plugin hooks, trust warning. | 6.6 |
| `sources/greywall-readme.md` | <https://github.com/GreyhavenHQ/greywall> (raw README, fetched 2026-12-16) | Greywall README: the two modes, features, platform support, Fence attribution. | 1.1, 3.8 |
| `sources/greywall-security-model.html`, `.txt` | <https://docs.greywall.io/greywall/security-model> (fetched 2026-12-16) | Greywall security model: threat model ("not a strong isolation boundary"), enforced boundaries, limitations (TUN fallback, no resource limits). | 3.8 |
| `sources/greywall-architecture.html`, `.txt` | <https://docs.greywall.io/greywall/architecture> (fetched 2026-12-16) | Greywall architecture: TUN/greyproxy routing, per-platform boundaries. | 3.8 |
| `sources/greywall-why-greywall.html`, `.txt` | <https://docs.greywall.io/greywall/why-greywall> (fetched 2026-12-16) | Greywall rationale page. | 3.8 |

## 3. Security research and attack write-ups

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/voratiq-bypasses.html`, `.txt` | <https://voratiq.com/blog/yolo-in-the-sandbox/> | Voratiq, "YOLO in the Sandbox" (observed bypasses). Read. | 2.1 |
| `sources/embrace-pipewire.html`, `.txt` | <https://embracethered.com/blog/posts/2026/pipewire-flatpak-linux-sandbox-escape-cve-2026-5674/> | Rehberger, PipeWire sandbox escape (CVE-2026-5674). Read. | 2.2 |
| `sources/embrace-dns-exfil.html`, `.txt` | <https://embracethered.com/blog/posts/2025/claude-code-exfiltration-via-dns-requests/> | Rehberger, Claude Code DNS exfil (CVE-2025-55284). Read. | 2.3 |
| `sources/embrace-openai-exfil-paper.html`, `.txt` | <https://embracethered.com/blog/posts/2026/data-exfiltration-mitigation-paper-by-openai/> | Rehberger on OpenAI's URL-exfil mitigations paper. Read. | 2.4 |
| `sources/embrace-blog.html` | <https://embracethered.com/blog/> | Rehberger's blog index (the full post list in 3.1). | 3.1 |
| `sources/backslash-codex-agentsmd.html`, `.txt` | <https://www.backslash.security/blog/openai-codex-injection-in-agents-md-exfiltrating-credentials> | Backslash, Codex `AGENTS.md` injection. Site 403s direct fetch; via Wayback. Read. | 3.10 |
| `sources/backslash-session-secrets.html`, `.txt` | <https://www.backslash.security/blog/secrets-in-ai-agent-session-history> | Backslash, secrets in agent session history. Via Wayback. Read. | 3.10 |
| `sources/shai-hulud-socket.html`, `.txt` | <https://socket.dev/blog/ongoing-supply-chain-attack-targets-crowdstrike-npm-packages> | Socket, Shai-Hulud npm worm analysis. | 2.8 |
| `sources/shai-hulud-trigger.html`, `.txt` | <https://trigger.dev/blog/shai-hulud-postmortem> | Trigger.dev, Shai-Hulud post-mortem (lessons). | 2.8 |
| `sources/tool-poisoning.html`, `.txt` | <https://invariantlabs.ai/blog/mcp-security-notification-tool-poisoning-attacks> | Invariant Labs, MCP tool poisoning. | 2.9 |
| `sources/openclaw-zeroleaks.pdf`, `.txt` | <https://zeroleaks.ai/reports/openclaw-analysis.pdf> | ZeroLeaks, OpenClaw security assessment (2026-01-31). Treat auto-red-team scores with care. | 3.7 |

## 4. Community lists (the awesome-lists behind section 1)

| Local copy | External URL | What it is |
| --- | --- | --- |
| `sources/awesome-agent-sandbox.md` | <https://github.com/fishman/awesome-agent-sandbox> | fishman's list (microVM/container/process sandboxes). |
| `sources/wincent-gist.md` | <https://gist.github.com/wincent/2752d8d97727577050c043e4ff9e386e> | wincent's "Coding Agent Sandboxes" gist. |
| `sources/restyler.md` | <https://github.com/restyler/awesome-sandbox> | restyler's deep guide + feature matrix. |
| `sources/webcoyote.md` | <https://github.com/webcoyote/awesome-AI-sandbox> | webcoyote's curated OSS list. |
| `sources/bureado.md` | <https://github.com/bureado/awesome-agent-runtime-security> | bureado's runtime-security list (secrets, identity). |

## 5. Analysis, comparison articles, and discussions

| Local copy | External URL | What it is | Survey § |
| --- | --- | --- | --- |
| `sources/pierce-sandboxes.html`, `.txt` | <https://pierce.dev/notes/a-deep-dive-on-agent-sandboxes> | pierce.dev, "A deep dive on agent sandboxes" (Codex CLI internals). | 2.5 |
| `sources/browseruse-sandbox.html`, `.txt` | <https://browser-use.com/posts/two-ways-to-sandbox-agents> | browser-use, "How We Built Secure, Scalable Agent Sandbox Infrastructure". | 2.6 |
| `sources/penligent.html`, `.txt` | <https://www.penligent.ai/hackinglabs/sandboxes-for-coding-agents/> | Penligent, "Sandboxes for Coding Agents" (threat framing, CVE lessons). | 3.5 |
| `sources/willison-dual.html`, `.txt` | <https://simonwillison.net/2023/Apr/25/dual-llm-pattern/> | Willison, "The Dual LLM pattern" (with the 2025 CaMeL update). | 3.11 |
| `sources/ask-hn-46699324.txt` | <https://news.ycombinator.com/item?id=46699324> | "Ask HN: Why are so many rolling out their own AI/LLM agent sandboxing solution?" (comments extracted to text). | 2.7 |
| `sources/korman-3-reasons-sandboxing.txt` | <https://www.youtube.com/watch?v=TsYDazwHJ6U> | Zack Korman, "3 reasons sandboxing won't secure your AI agent" (video, Feb 28 2026). Cleaned transcript; raw captions at `korman-transcript.txt` (workspace root). | 10 |
| `sources/open-plugins-essay.html`, `.txt` | <https://abhi4u1947.github.io/2026/05/open-plugins-standard/> | Dadhich, "What Open Plugins gets right, and what it still needs" (2026-05-22): the Open Plugins extension/hooks standard. | 6.6 |

## 6. Source code (single-file fetches)

Fetched as individual files (not full clones) to verify specific claims.
Taken from each repo's `main` branch on 2026-12-15; these files may
change upstream.

| Local copy | Source | What it verifies | Survey § |
| --- | --- | --- | --- |
| `sources/goose-egress_inspector.rs` | <https://github.com/aaif-goose/goose> `crates/goose/src/security/egress_inspector.rs` | Goose's egress inspector logs only and returns `InspectionAction::Allow` unconditionally. | 6.2 |
| `sources/goose-adversary_inspector.rs` | <https://github.com/aaif-goose/goose> `crates/goose/src/security/adversary_inspector.rs` | Goose's adversary reviewer "fails open (allows the tool call)" per its own code comment; disabled when `adversary.md` absent. | 6.2 |

## 7. Cloned repositories (bulkhead, compart, nono)

These are full git clones in the workspace, not single-file downloads.
The survey cites specific files in them; the local paths are:

| Repo | Clone URL | Local path | Files cited in the survey |
| --- | --- | --- | --- |
| bulkhead | <https://github.com/david-a-wheeler/bulkhead> | `bulkhead/` | `README.md`, `architecture.md`, `research.md`, `local-ai-plan.md`, `goose.md`, `nftables.template.conf` (lines 38-40, the DNS gap) |
| compart | <https://github.com/david-a-wheeler/compart> | `compart/` | `README.md`, `design.md`, `compartments.md`, `ASSURANCE_CASE.md`, `other-sandboxes.md`, `history/threat-model.md` |
| nono | <https://github.com/always-further/nono> | `nono/` | `README.md`, `crates/nono/src/sandbox/linux.rs` (io_uring/ seccomp), `crates/nono-proxy/src/connect.rs` (re-resolve-and-dial), `crates/nono-proxy/src/config.rs` (`ALWAYS_DENIED_HOSTS`, ambiguous-path refusal), `crates/nono-proxy/src/filter.rs`, `crates/nono-proxy/src/tls_intercept/` |

## 8. Sources NOT stored locally (link-checked only)

These were verified live on 2026-12-15 (HTTP 200/30x, or a bot-block
403/429 that still confirms the site exists) but not saved. Their URLs
are in `sandbox-survey.md`. Two groups:

- **The ~100 systems in the section 1 tables** (process sandboxes,
  microVMs, container wrappers, hosted platforms, WASM, policy layers)
  and the **section 3.8 / section 8 additions**. Most are GitHub repos
  or vendor pages; the survey's tables carry the URLs. We deliberately
  didn't clone/save these (they're surveyed, not read in full). If you
  want a local copy of any specific one, say which and I'll fetch it.
- **Individual Rehberger posts** beyond the four stored above (3.1
  lists ~60 with URLs), the **Backslash blog index**, the **OWASP**
  pages other than the agentic top 10, and the **comparison articles**
  in 3.5 whose URLs 429'd or weren't saved (Luis Cardoso, michaellivs,
  Northflank, Ry Walker).

Three URLs cited in the survey now 404 and are cited via their Wayback
copies instead (noted inline in `sandbox-survey.md`): Earlycore's
OpenClaw testing, `sparkishy/openclaw-harness`, and the operator.io
"China Restricts OpenClaw" post.

## Refreshing a copy

To re-fetch a stored source (e.g., to check whether it changed since
2026-12-15), the fetch commands were plain `curl -fsSL -A "Mozilla/5.0"
<url> -o sources/<name>`; for HTML-to-text I used `pandoc -t plain`.
The scratch scripts that did the bulk URL checking are in `,downloads/`
(`check-urls.sh`, `all-urls*.txt`, `url-results.txt`), which is
temporary by convention.