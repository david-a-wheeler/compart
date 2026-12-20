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
- `sources/` is gitignored and deliberately **not** checked in, for two
  reasons: (1) this repo's purpose is to sandbox agents and to give a
  high-level justification of why it does what it does (the research
  survey's job), not to be a public cache of every related paper; and
  (2) some of that material we legally can't share anyway. The survey
  cites everything by external URL, so it stays readable and portable;
  `sources/` is only a local convenience for double-checking quotes.
  (Same note in `.gitignore`.)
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
| --------------- | ----------------- | ------------------------ | ----- |
| `sources/camel.html`, `sources/camel.txt` (full text) | <https://arxiv.org/abs/2503.18813> (HTML: <https://arxiv.org/html/2503.18813v2>) | CaMeL, "Defeating Prompt Injections by Design" (DeepMind). Read in full. | 3.2 |
| `sources/design-patterns.html`, `sources/design-patterns.txt` (full text) | <https://arxiv.org/abs/2506.08837> (HTML: <https://arxiv.org/html/2506.08837v3>) | "Design Patterns for Securing LLM Agents against Prompt Injections". Skimmed. | 3.2 |
| `sources/arxiv-2412.16682.html`, `sources/fulltext-2412.16682.txt` | <https://arxiv.org/abs/2412.16682> | "The Task Shield: Enforcing Task Alignment..." Read in full 2026-12-19. | 3.2 |
| `sources/arxiv-2406.13352.html` | <https://arxiv.org/abs/2406.13352> | AgentDojo (prompt-injection eval). | 3.2 |
| `sources/arxiv-2403.04960.html`, `sources/fulltext-2403.04960.txt` | <https://arxiv.org/abs/2403.04960> | IsolateGPT (execution isolation; hub-and-spoke). Read in full 2026-12-18. | 3.2 |
| `sources/arxiv-2602.09947.html` | <https://arxiv.org/abs/2602.09947> | "Trustworthy Agentic AI Requires Deterministic Architectural Boundaries". | 3.2 |
| `sources/arxiv-2403.02691.html` | <https://arxiv.org/abs/2403.02691> | InjecAgent (indirect prompt-injection benchmark). | 3.2 |
| `sources/arxiv-2606.04425.html`, `sources/fulltext-2606.04425.txt` | <https://arxiv.org/abs/2606.04425> | "What If Prompt Injection Never Left?" (cross-session injection). Read in full 2026-12-19. | 3.2, 7.1 |
| `sources/arxiv-2608.11436.html`, `sources/fulltext-2608.11436.txt` | <https://arxiv.org/abs/2608.11436> | "When Agents Talk: Honeytokens Under Shared Memory". Read in full 2026-12-19. | 3.9 |
| `sources/arxiv-2611.07640.html`, `sources/fulltext-2611.07640.txt` | <https://arxiv.org/abs/2611.07640> | "Beyond Instruction Override" (task-tampering benchmark). Read in full 2026-12-19. | 3.2 |
| `sources/arxiv-2611.11861.html`, `sources/fulltext-2611.11861.txt` | <https://arxiv.org/abs/2611.11861> | "Scaling Adaptive Prompt Injection Attacks with Agent Swarms". Read in full 2026-12-19. | 3.2 |
| `sources/arxiv-2612.23265.html`, `sources/fulltext-2612.23265.txt` | <https://arxiv.org/abs/2612.23265> | "When the Agent's Model Is the Attacker". Read in full 2026-12-19. | 3.2, 8 |
| `sources/arxiv-2310.19852.html` | <https://arxiv.org/abs/2310.19852> | "AI Alignment: A Comprehensive Survey" (cited in the guardrails/alignment section). | 8 |
| `sources/arxiv-2401.05566.html`, `sources/fulltext-2401.05566.txt` | <https://arxiv.org/abs/2401.05566> | "Sleeper Agents" (Anthropic; deceptive LLMs persisting through safety training). Read in full 2026-12-19. | 8, 2.13 |
| `sources/arxiv-2603.03371.html`, `sources/fulltext-2603.03371.txt` | <https://arxiv.org/abs/2603.03371> | "Sleeper Cell" (temporal backdoors in tool-using LLMs). Abstract fetched 2026-12-18; read in full 2026-12-19. | 2.13 |
| `sources/willison-lethal-trifecta.html`, `.txt` | <https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/> | Willison, "The lethal trifecta" (95%-detection-is-a-failing-grade). | 8, 2.9, 3.12, 2.14 |

**Honeytoken/deception research (added 2026-12-20; see survey §3.16).**
The focused honeytoken cluster and its anchor survey. Full text is stored
for the three whose key results the design rests on; abstract pages for
the rest.

| Local copy | External URL | What it is | Survey § |
| ----------------- | ------------- | --------------------------- | ----- |
| `sources/arxiv-2409.07194.html` | <https://arxiv.org/abs/2409.07194> | "Cyber Deception: State of the art, Trends and Open challenges" (anchor survey: taxonomy, generation frameworks, AI vs non-AI, open challenges). | 3.16 |
| `sources/arxiv-2609.26797.html`, `sources/fulltext-2609.26797.txt` | <https://arxiv.org/abs/2609.26797> | "Calibrated Bait: Defensive Information Design under Adversarial Fingerprinting" (reusable bait is fingerprintable; fresh bait doesn't degrade). Key results checked against full text 2026-12-20. | 3.16 |
| `sources/arxiv-2605.02992.html`, `sources/fulltext-2605.02992.txt` | <https://arxiv.org/abs/2605.02992> | "PHANTOM: Polymorphic Honeytoken Adaptation with Narrative-Tailored Organisational Mimicry" (org-specific tokens resist regex/entropy/ML scanners). Key results checked against full text 2026-12-20. | 3.16 |
| `sources/arxiv-2606.04141.html`, `sources/fulltext-2606.04141.txt` | <https://arxiv.org/abs/2606.04141> | "Caught in the Act(ivation)" (pre-output activation probes, calibrated DP-Honey canaries, multi-turn leakage budget). Key results checked against full text 2026-12-20. | 3.16 |
| `sources/arxiv-2408.10796.html` | <https://arxiv.org/abs/2408.10796> | "Honeyquest" (measuring enticingness; decoys cut real-risk discovery ~22%). | 3.16 |
| `sources/arxiv-2404.16118.html` | <https://arxiv.org/abs/2404.16118> | "Act as a Honeytoken Generator!" (LLM-generated honeytokens; prompts don't generalize across models). | 3.16 |
| `sources/arxiv-2603.28013.html` | <https://arxiv.org/abs/2603.28013> | "Kill-Chain Canaries" (unique token per payload; Exposed/Persisted/Relayed/Executed stages across 5 LLMs). | 3.16 |
| `sources/arxiv-2605.13706.html` | <https://arxiv.org/abs/2605.13706> | "Identifying AI Web Scrapers Using Canary Tokens" (per-visitor unique tokens; LLM regurgitation as exposure evidence). | 3.16 |
| `sources/arxiv-2104.03631.html` | <https://arxiv.org/abs/2104.03631> | "Deep Down the Rabbit Hole" (inter-referencing decoy networks). | 3.16 |

**Survey / SoK papers (added 2026-12-16; see survey §3.12).** Abstract
pages stored. Those marked † also had their section structure pulled so
the summary reflects the paper's taxonomy.

| Local copy | External URL | What it is | Survey § |
| ----------------- | ------------- | --------------------------- | ----- |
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
| --------------- | ---------------- | ------------------------- | ----- |
| `sources/arxiv-2605.18414.html` | <https://arxiv.org/abs/2605.18414> | "Prompts Don't Protect: Architectural Enforcement via MCP Proxy for LLM Tool Access Control". | 3.13 |
| `sources/arxiv-2605.14859.html` | <https://arxiv.org/abs/2605.14859> | "Do Coding Agents Understand Least-Privilege Authorization?". | 3.13 |
| `sources/arxiv-2612.16134.html` | <https://arxiv.org/abs/2612.16134> | SnapClaw (stepwise least privilege, permission-flow control). | 3.13 |
| `sources/arxiv-2612.04826.html` | <https://arxiv.org/abs/2612.04826> | OverReach (permitted MCP calls reaching beyond the grant). | 3.13 |
| `sources/arxiv-2611.35886.html` | <https://arxiv.org/abs/2611.35886> | SudoBench (contextual authorization benchmark). | 3.13 |
| `sources/arxiv-2606.28679.html` | <https://arxiv.org/abs/2606.28679> | "Capability Gates Are Not Authorization" (confused-deputy failures). | 3.13 |
| `sources/arxiv-2610.16005.html` | <https://arxiv.org/abs/2610.16005> | DelegateGuard (purpose-bound capabilities). | 3.13 |
| `sources/arxiv-2603.14707.html`, `sources/fulltext-2603.14707.txt` | <https://arxiv.org/abs/2603.14707> | "Visual Confused Deputy" (computer-use agents). Read in full 2026-12-19. | 3.13, 3.2 |
| `sources/arxiv-2609.18411.html`, `sources/fulltext-2609.18411.txt` | <https://arxiv.org/abs/2609.18411> | "The Verifiable Action Card" (human-in-the-loop control). Read in full 2026-12-19. | 3.13, 3.2 |
| `sources/arxiv-2502.05174.html`, `sources/fulltext-2502.05174.txt` | <https://arxiv.org/abs/2502.05174> | MELON (provable defense vs indirect prompt injection). Read in full 2026-12-19. | 3.13, 3.2 |
| `sources/arxiv-2404.13208.html`, `sources/fulltext-2404.13208.txt` | <https://arxiv.org/abs/2404.13208> | "The Instruction Hierarchy" (OpenAI). Read in full 2026-12-19. | 3.13, 3.2 |
| `sources/arxiv-2603.12277.html`, `sources/fulltext-2603.12277.txt` | <https://arxiv.org/abs/2603.12277> | "Prompt Injection as Role Confusion". Read in full 2026-12-19. | 3.13, 3.2, 8 |
| `sources/arxiv-2302.12173.html`, `sources/fulltext-2302.12173.txt` | <https://arxiv.org/abs/2302.12173> | Greshake et al., "Not what you've signed up for" (foundational indirect PI). Read in full 2026-12-19. | 3.13, 3.2, 8 |
| `sources/arxiv-2410.07283.html`, `sources/fulltext-2410.07283.txt` | <https://arxiv.org/abs/2410.07283> | "Prompt Infection" (LLM-to-LLM, multi-agent). Read in full 2026-12-19. | 3.13, 3.2 |
| `sources/arxiv-2510.15994.html` | <https://arxiv.org/abs/2510.15994> | MCP Security Bench (MSB). | 3.13 |
| `sources/arxiv-2611.02611.html`, `sources/fulltext-2611.02611.txt` | <https://arxiv.org/abs/2611.02611> | "Where Does MCP Security End?" (OWASP MCP Top 10 mapping). No arXiv HTML; text from the PDF. Read in full 2026-12-19. | 3.13, 2.9 |
| `sources/arxiv-2410.02644.html` | <https://arxiv.org/abs/2410.02644> | Agent Security Bench (ASB). | 3.13 |
| `sources/arxiv-2404.13161.html` | <https://arxiv.org/abs/2404.13161> | CyberSecEval 2 (Meta). | 3.13 |
| `sources/arxiv-2407.16667.html`, `sources/fulltext-2407.16667.txt` | <https://arxiv.org/abs/2407.16667> | RedAgent (red-teaming LLMs). Read in full 2026-12-19. | 3.13 |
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
| ---------------- | ----------- | ----------------------------- | ----- |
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
| --------------- | ---------------- | ------------------------- | ----- |
| `sources/fulltext-2612.06948.txt` | <https://arxiv.org/abs/2612.06948> | SoK: Security Benchmarking (meta; 4 findings, oracle recommendation). | 3.15 |
| `sources/fulltext-2406.13352.txt` | <https://arxiv.org/abs/2406.13352> | AgentDojo: 97 tasks, 629 security cases; indirect PI via tool outputs. | 3.15 |
| `sources/fulltext-2403.02691.txt` | <https://arxiv.org/abs/2403.02691> | InjecAgent: 1,054 cases; direct + indirect PI. | 3.15 |
| `sources/fulltext-2410.02644.txt` | <https://arxiv.org/abs/2410.02644> | ASB: 10 scenarios, 5 attack templates, 4 defenses. | 3.15 |
| `sources/fulltext-2404.13161.txt` | <https://arxiv.org/abs/2404.13161> | CyberSecEval 2 (Meta): prompt injection + code-interpreter abuse. | 3.15 |
| `sources/fulltext-2309.15817.txt` | <https://arxiv.org/abs/2309.15817> | ToolEmu: LM emulates the sandbox to find risks pre-deployment. | 3.15 |
| `sources/fulltext-2510.15994.txt` | <https://arxiv.org/abs/2510.15994> | MSB: 12-attack MCP taxonomy; runs real tools. | 3.15 |
| `sources/fulltext-2508.14925.txt`, `sources/arxiv-2508.14925.html` | <https://arxiv.org/abs/2508.14925> | MCPTox: tool poisoning; 45 servers, 353 tools, 1,348 cases. | 3.15 |
| `sources/fulltext-2504.19793.txt`, `sources/arxiv-2504.19793.html` | <https://arxiv.org/abs/2504.19793> | ToolHijacker: tool-selection manipulation via poisoned tool docs. | 3.15 |
| `sources/fulltext-2605.22321.txt`, `sources/arxiv-2605.22321.html` | <https://arxiv.org/abs/2605.22321> | ASEval: trajectory-level testing; action-grounded oracle (93.2% F1). | 3.15 |

**New leads cited by the §3.14 papers (added 2026-12-18; abstracts saved,
not read past the abstract except the NemoClaw README; see survey §10.3).**

| Local copy | External URL | What it is | Survey § |
| ------------- | --------------- | ---------------------------- | ----- |
| `sources/arxiv-2501.17070.html`, `sources/fulltext-2501.17070.txt` | <https://arxiv.org/abs/2501.17070> | Conseca / "Contextual Agent Security" (Tsai, Bagdasarian): context-dependent action safety; Progent comparison. Read in full 2026-12-19. | 10.3, 3.2 |
| `sources/arxiv-2405.05175.html`, `sources/fulltext-2405.05175.txt` | <https://arxiv.org/abs/2405.05175> | AirGapAgent (Bagdasarian et al.): privacy-conscious agents vs context-manipulating third-party apps. Read in full 2026-12-19. | 10.3, 3.2 |
| `sources/arxiv-2601.07395.html`, `sources/fulltext-2601.07395.txt` | <https://arxiv.org/abs/2601.07395> | MCP-ITP: implicit tool poisoning at registration. Read in full 2026-12-19. | 2.9 |
| `sources/arxiv-2512.12806.html`, `sources/fulltext-2512.12806.txt` | <https://arxiv.org/abs/2512.12806> | Fault-tolerant sandboxing, transactional approach (Yan). Read in full 2026-12-18. | 3.2 |
| `sources/arxiv-2607.17937.html`, `sources/fulltext-2607.17937.txt` | <https://arxiv.org/abs/2607.17937> | Context rot in coding-agent skills (Xue). Read in full 2026-12-19. NB: mislabeled in 2612.11858's bibliography. | 10.3, 3.2 |
| `sources/nemoclaw-readme.md` | <https://github.com/NVIDIA/NemoClaw> (v1 branch raw README; read in full) | NemoClaw: YAML Agent Configs deploying sandboxed OpenClaw/Hermes on OpenShell, plan/apply workflow. | 4.3, 10.3 |

**Read in full 2026-12-19: the guardrails-side defense cluster** (survey
§3.2's "Model-side defenses read in full", plus MCP-ITP for §2.9 and
Sleeper Cell for §2.13; the Sleeper Agents/Sleeper Cell/MELON/Instruction
Hierarchy/Greshake/Task Shield rows above were updated to point at these
full texts). Plus new leads the reads surfaced (survey §10.3).

| Local copy | External URL | What it is | Survey § |
| ------------- | --------------- | ---------------------------- | ----- |
| `sources/fulltext-2304.11082.txt`, `sources/arxiv-2304.11082.html` | <https://arxiv.org/abs/2304.11082> | Wolf et al., "Fundamental Limitations of Alignment in Large Language Models": BEB framework; any behavior with finite probability is promptable; attenuated-not-removed alignment is not safe. Cited by Greshake et al.'s mitigation section. Theoretical result; careful read 2026-12-19. | 8, 3.2, 10.3 |
| `sources/arxiv-2510.07192.html`, `sources/fulltext-2510.07192.txt` | <https://arxiv.org/abs/2510.07192> | Souly et al., "Poisoning Attacks on LLMs Require a Near-constant Number of Poison Samples". Cited by Sleeper Cell. Read in full 2026-12-19. | 2.13 |
| `sources/arxiv-2303.08112.html`, `sources/fulltext-2303.08112.txt` | <https://arxiv.org/abs/2303.08112> | Belrose et al., "Eliciting Latent Predictions from Transformers with the Tuned Lens" (interpretability-based detection). Cited by Greshake as a promising defense. Read in full 2026-12-19; §5.3 is the prompt-injection detection result cited in §8. | 8, 10.3 |
| `sources/arxiv-2404.06921.html`, `sources/fulltext-2404.06921.txt` | <https://arxiv.org/abs/2404.06921> | GoEX (Patil et al.): runtime for autonomous LLM applications with action reverting. Cited by MELON. Read in full 2026-12-19. | 10.3, 3.2 |
| `sources/arxiv-2608.27496.html`, `sources/fulltext-2608.27496.txt` | <https://arxiv.org/abs/2608.27496> | ROPE: Routed Origin Policy Enforcement (Ma et al.): per-task provenance rules for sensitive tool parameters; deterministic verifier at dispatch. Cited by 2612.23265. Read in full 2026-12-19. | 3.2, 8 |
| `sources/arxiv-2602.20064.html`, `sources/fulltext-2602.20064.txt` | <https://arxiv.org/abs/2602.20064> | The LLMbda Calculus (Garby, Gordon, Sands): formal calculus for agents, conversations, and information flow. Cited by 2612.23265. Read in full 2026-12-19. | 3.2 |

Note: the OpenAI paper "Preventing URL-Based Data Exfiltration in
Language-Model Agents" (Jan 2026) was **not** located on arXiv; the
survey cites Rehberger's summary of it instead (entry 3.4 below).
Correction 2026-12-19: ACE (Li et al., NDSS 2026) **is** on arXiv, 2504.20984
(found by title search; see the backlog table below). Still not located:
AttestMCP (cited in 10.3; find via 2605.03213's bibliography).

**Read in full 2026-12-19: the §10 backlog pass** (survey §3.14's new
"System-level comparisons and the delegation gap" subsection, §3.2's
detection-side subsection and "New leads" entries, §3.13's RedAgent entry,
§3.15's ControlArena paragraph, §8's detection paragraph, and §9's triage
entries). This clears the four "How to resume" priorities that were listed
on 2026-12-19.

| Local copy | External URL | What it is | Survey § |
| ------------- | --------------- | ---------------------------- | ----- |
| `sources/arxiv-2506.12104.html`, `sources/fulltext-2506.12104.txt` | <https://arxiv.org/abs/2506.12104> | DRIFT (Li et al., v3 Mar 2026): secure planner + dynamic validator (Read/Write/Execute) + injection isolator; Progent's named comparison (app A.2). Read in full 2026-12-19. | 3.14 |
| `sources/arxiv-2409.19091.html`, `sources/fulltext-2409.19091.txt` | <https://arxiv.org/abs/2409.19091> | f-secure (Wu, Cecchetti, Xiao, v2 Oct 2024): planner/executor IFC split; ι-execution trace non-compromise (Thm 6.2); Progent's other named comparison. Read in full 2026-12-19. | 3.14 |
| `sources/arxiv-2504.20984.html`, `sources/fulltext-2504.20984.txt` | <https://arxiv.org/abs/2504.20984> | ACE (Li, Mallick, Rose, Robertson, Oprea, Nita-Rotaru; NDSS 2026): abstract/concrete/execute planning; three new attacks on IsolateGPT; 100% security on InjecAgent. Read in full 2026-12-19. | 3.14 |
| `sources/arxiv-2609.00267.html`, `sources/fulltext-2609.00267.txt` | <https://arxiv.org/abs/2609.00267> | Delegation Without Trust (Dantuluri, Sundi): untrusted-model property; R1-R8 requirements; framework gap analysis (LangGraph/CrewAI/AutoGen/MCP); attenuation broker. Read in full 2026-12-19. | 3.14 |
| `sources/arxiv-2612.02318.html`, `sources/fulltext-2612.02318.txt` | <https://arxiv.org/abs/2612.02318> | AETHON (Bruscagini de Lima et al., BTSym 2026): re-analysis of a pre-inference detector; AUROC 0.9515 → 0.5500 under distribution shift. Read in full 2026-12-19. | 3.2, 8 |
| `sources/arxiv-2612.00822.html`, `sources/fulltext-2612.00822.txt` | <https://arxiv.org/abs/2612.00822> | PARSE / "Parse, Don't Read" (Pinjari et al.): grammatical provenance monitor on AgentDojo; 41.5% → 9.5% under recalibration. Read in full 2026-12-19. | 3.2, 8 |
| `sources/arxiv-2611.35642.html`, `sources/fulltext-2611.35642.txt` | <https://arxiv.org/abs/2611.35642> | Guardrails Between Agents (Hyland-Wood, Robinson, Ewin): signed shared record + typed rules between agents of different parties (CoordX World). Read in part 2026-12-19; filed in §9 with a revisit condition. | 9 |
| `sources/arxiv-2612.23078.html` | <https://arxiv.org/abs/2612.23078> | PreGuard (Sun et al.): pre-LLM guardrails for implicit malicious content (ImplicitHarmBench). Abstract read 2026-12-19; dropped to §9 (content-harm detection, not agent enforcement). | 9 |
| `sources/arxiv-2612.25038.html` | <https://arxiv.org/abs/2612.25038> | Multi-Agent Zero Trust Framework (Roy, Praharaj, Gupta): LLM agents for network attack detection on an IoBT testbed. Abstract read 2026-12-19; dropped to §9 (agents as defenders, not confined). | 9 |
| `sources/controlarena-readme.md` | <https://github.com/UKGovernmentBEIS/control-arena> (raw README, fetched 2026-12-19) | ControlArena (UK AISI + Redwood): AI-control experiments; main/side tasks; defer-to-trusted; IAC/Infra/SWE-django settings. Read in full 2026-12-19. | 3.15, 10.4 |

## 2. Vendor / official docs and engineering posts

| Local copy | External URL | What it is | Survey § |
| ------------ | --------------------- | ----------------------- | ----- |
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
| `sources/llamacpp-SECURITY.md` | <https://github.com/ggml-org/llama.cpp/blob/master/SECURITY.md> (raw, fetched 2026-12-18) | llama.cpp security policy: untrusted models/inputs/networks, multi-tenant, private disclosure disabled. | 2.12 |
| `sources/llamacpp-advisories.html`, `.txt` | <https://github.com/ggml-org/llama.cpp/security/advisories> (fetched 2026-12-18) | llama.cpp published advisories, with dates and severities. | 2.12 |
| `sources/llamacpp-pr-13061.json` | <https://github.com/ggml-org/llama.cpp/pull/13061> (GitHub API, fetched 2026-12-18) | PR adding the RPC/server note to SECURITY.md (merged 2025-04-22, commit ab47dec). | 2.12 |
| `sources/nvidia-sandboxing.html`, `.txt` | <https://developer.nvidia.com/blog/practical-security-guidance-for-sandboxing-agentic-workflows-and-managing-execution-risk> (fetched 2026-12-18) | NVIDIA AI Red Team (Rich Harang, 2026-01-30), mandatory and recommended sandbox controls. Read. | 3.3, 2.14 |
| `sources/docker-sandboxes.html`, `.txt` | <https://docs.docker.com/ai/sandboxes/> (fetched 2026-12-18) | Docker Sandboxes overview (microVMs, credentials, network). | 1.2 |
| `sources/docker-sbx-claude.html`, `.txt` | <https://docs.docker.com/ai/sandboxes/agents/claude-code/> (fetched 2026-12-18) | Docker Sandboxes' Claude Code page (API key or subscription via `/login`). | 1.2 |
| `sources/opensandbox-readme.md` | <https://github.com/opensandbox-group/OpenSandbox> (raw README via the old `alibaba/OpenSandbox` URL, fetched 2026-12-18) | OpenSandbox README. | 1.4 |
| `sources/k8s-agent-sandbox-readme.md` | <https://github.com/kubernetes-sigs/agent-sandbox> (raw README, fetched 2026-12-18) | Kubernetes agent-sandbox README ("Scope": delegates isolation to gVisor/Kata). | 1.4 |
| `sources/daytona-readme.md` | <https://github.com/daytonaio/daytona> (raw README, fetched 2026-12-18) | Daytona README: core development moved private as of June 2026. | 1.4 |
| `sources/lind.html`, `.txt` | <https://lind-project.github.io/> (fetched 2026-12-18) | Lind project home page. | 1.5 |
| `sources/opensandbox-egress-readme.md` | <https://github.com/opensandbox-group/OpenSandbox> `components/egress/README.md` (raw, fetched 2026-12-19) | Pointer to the egress architecture doc. | 1.4 |
| `sources/opensandbox-egress-architecture.md` | <https://github.com/opensandbox-group/OpenSandbox> `docs/architecture/network/egress.md` (raw, fetched 2026-12-19) | OpenSandbox egress architecture: DNS + nftables + transparent L7 TLS layers, fail-closed rule order, credential-bound MITM mode. Read. | 1.4, 10.5 |
| `sources/opensandbox-policy-traffic-vault-flow.md` | <https://github.com/opensandbox-group/OpenSandbox> `components/egress/docs/policy-traffic-vault-flow.md` (raw, fetched 2026-12-19) | Fast-sandbox profile: per-subject lifecycle (deny-first), policy/vault delivery, fail-closed invariants table. Read. | 1.4, 10.5 |
| `sources/opensandbox-credential-vault-skill.md` | <https://github.com/opensandbox-group/OpenSandbox> `cli/src/opensandbox_cli/skills/opensandbox-credential-vault.md` (raw, fetched 2026-12-19) | CLI skill doc: vault create/patch/delete, write-only plaintext, sanitized read APIs. Read. | 1.4 |
| `sources/opensandbox-network-egress-skill.md` | <https://github.com/opensandbox-group/OpenSandbox> `cli/src/opensandbox_cli/skills/opensandbox-network-egress.md` (raw, fetched 2026-12-19) | CLI skill doc: runtime egress patching workflow, deny-by-default, verify behavior not just rule text. Read. | 1.4 |

## 3. Security research and attack write-ups

| Local copy | External URL | What it is | Survey § |
| ------------ | -------------------------- | ------------------- | ----- |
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
| `sources/esecurityplanet-defcon34-llamacpp.html`, `.txt` | <https://www.esecurityplanet.com/threats/def-con-34-10-vulnerabilities-put-local-ai-at-risk/> (fetched 2026-12-18) | Underhill, eSecurity Planet (2026-08-10): Cyera's ten llama.cpp bugs at DEF CON 34. Read. | 2.12 |
| `sources/bleeding-llama.html`, `.txt` | <https://pasqualepillitteri.it/en/news/2343/bleeding-llama-malicious-gguf-local-llm-memory-leak> (copy from <https://web.archive.org/web/20260611041628/https://pasqualepillitteri.it/en/news/2343/bleeding-llama-malicious-gguf-local-llm-memory-leak>) | Pillitteri (2026-05-11), "Bleeding Llama" CVE-2026-7482. Live site gave HTTP 520 on 2026-12-18; via Wayback (2026-06-11 snapshot). Read. | 2.12 |
| `sources/cisco-talos-ollama.html`, `.txt` | <https://blogs.cisco.com/security/detecting-exposed-llm-servers-shodan-case-study-on-ollama> (fetched 2026-12-18) | Cisco Talos (2025-09-01), exposed Ollama servers via Shodan. Read. | 2.12 |
| `sources/register-ollama.html`, `.txt` | <https://www.theregister.com/2025/09/02/exposed_ollama_servers_insecure_research/> (fetched 2026-12-18) | The Register's coverage of the Cisco study. | 2.12 |
| `sources/sentinelone-ollama.html`, `.txt` | <https://www.sentinelone.com/labs/silent-brothers-ollama-hosts-form-anonymous-ai-network-beyond-platform-guardrails/> | SentinelLABS with Censys, 175,108 exposed Ollama hosts. Live site gave HTTP 429; via Wayback (2026-10-10 snapshot). | 2.12 |
| `sources/csa-exposed-ai.html`, `.txt` | <https://labs.cloudsecurityalliance.org/research/csa-research-note-exposed-ai-infrastructure-selfhosted-secur/> (fetched 2026-12-18) | CSA research note (2026-05-07), exposed self-hosted AI services. | 2.12 |
| `sources/csa-labs-home.html` | <https://labs.cloudsecurityalliance.org/> (fetched 2026-12-18) | CSA Labs home page ("not yet an official project"). | 2.12 |
| `sources/cso-lazarus.html`, `.txt` | <https://www.csoonline.com/article/4247354/rewriting-less-than-10-neurons-in-an-llm-can-turn-it-into-a-sleeper-backdoor.html> (fetched 2026-12-18) | Swain, CSO Online (2026-11-11), Microsoft's Lazarus weight backdoor. Read. | 2.13 |
| `sources/osv-CVE-2025-49847.json` | <https://osv.dev/vulnerability/CVE-2025-49847> (OSV API, fetched 2026-12-18) | llama.cpp vocabulary-loading overflow; fixed in b5662. | 2.12 |
| `sources/osv-CVE-2025-53630.json` | <https://osv.dev/vulnerability/CVE-2025-53630> (OSV API, fetched 2026-12-18) | llama.cpp GGUF parser integer overflow. | 2.12 |
| `sources/nvd-CVE-2024-21825.json` | <https://nvd.nist.gov/vuln/detail/CVE-2024-21825> (NVD API, fetched 2026-12-18) | llama.cpp GGUF heap overflow (TALOS-2024-1912). | 2.12 |
| `sources/redhat-CVE-2026-52131.html`, `.txt` | <https://access.redhat.com/security/cve/CVE-2026-52131> (fetched 2026-12-18) | llama.cpp GGUF reachable assertion (DoS). | 2.12 |

## 4. Community lists (the awesome-lists behind section 1)

| Local copy | External URL | What it is |
| ------------- | -------------------------- | --------------------- |
| `sources/awesome-agent-sandbox.md` | <https://github.com/fishman/awesome-agent-sandbox> | fishman's list (microVM/container/process sandboxes). |
| `sources/wincent-gist.md` | <https://gist.github.com/wincent/2752d8d97727577050c043e4ff9e386e> | wincent's "Coding Agent Sandboxes" gist. |
| `sources/restyler.md` | <https://github.com/restyler/awesome-sandbox> | restyler's deep guide + feature matrix. |
| `sources/webcoyote.md` | <https://github.com/webcoyote/awesome-AI-sandbox> | webcoyote's curated OSS list. |
| `sources/bureado.md` | <https://github.com/bureado/awesome-agent-runtime-security> | bureado's runtime-security list (secrets, identity). |

## 5. Analysis, comparison articles, and discussions

| Local copy | External URL | What it is | Survey § |
| ----------- | -------------------- | ------------------------- | ----- |
| `sources/pierce-sandboxes.html`, `.txt` | <https://pierce.dev/notes/a-deep-dive-on-agent-sandboxes> | pierce.dev, "A deep dive on agent sandboxes" (Codex CLI internals). | 2.5 |
| `sources/browseruse-sandbox.html`, `.txt` | <https://browser-use.com/posts/two-ways-to-sandbox-agents> | browser-use, "How We Built Secure, Scalable Agent Sandbox Infrastructure". | 2.6 |
| `sources/penligent.html`, `.txt` | <https://www.penligent.ai/hackinglabs/sandboxes-for-coding-agents/> | Penligent, "Sandboxes for Coding Agents" (threat framing, CVE lessons). | 3.5 |
| `sources/willison-dual.html`, `.txt` | <https://simonwillison.net/2023/Apr/25/dual-llm-pattern/> | Willison, "The Dual LLM pattern" (with the 2025 CaMeL update). | 3.11 |
| `sources/ask-hn-46699324.txt` | <https://news.ycombinator.com/item?id=46699324> | "Ask HN: Why are so many rolling out their own AI/LLM agent sandboxing solution?" (comments extracted to text). | 2.7 |
| `sources/korman-3-reasons-sandboxing.txt` | <https://www.youtube.com/watch?v=TsYDazwHJ6U> | Zack Korman, "3 reasons sandboxing won't secure your AI agent" (video, Feb 28 2026). Cleaned transcript; raw captions at `korman-transcript.txt` (workspace root). | 10 |
| `sources/open-plugins-essay.html`, `.txt` | <https://abhi4u1947.github.io/2026/05/open-plugins-standard/> | Dadhich, "What Open Plugins gets right, and what it still needs" (2026-05-22): the Open Plugins extension/hooks standard. | 6.6 |
| `sources/ganglani-local-llm.html`, `.txt` | <https://www.kunalganglani.com/blog/secure-local-llm-inference> (fetched 2026-12-18) | Ganglani (2026-09-20, updated 2026-12-06), securing local inference with sandboxing and egress controls. Read. | 2.12, 2.14 |
| `sources/engineered-at-macos.html`, `.txt` | <https://engineered.at/articles/sandboxing-local-models-on-macos> (fetched 2026-12-18) | Universal Bits via Engineered.at (2026-03-12), llama-server under `sandbox-exec`. Short page. | 2.12 |
| `sources/andrewlock-sbx.html`, `.txt` | <https://andrewlock.net/running-ai-agents-safely-in-a-microvm-using-docker-sandbox/> (fetched 2026-12-18) | Andrew Lock (2026-04-07), Docker `sbx` walkthrough. | 1.2 |

## 6. Source code (single-file fetches)

Fetched as individual files (not full clones) to verify specific claims.
Taken from each repo's `main` branch on 2026-12-15; these files may
change upstream.

| Local copy | Source | What it verifies | Survey § |
| ---------- | --------------------- | ------------------------- | ----- |
| `sources/goose-egress_inspector.rs` | <https://github.com/aaif-goose/goose> `crates/goose/src/security/egress_inspector.rs` | Goose's egress inspector logs only and returns `InspectionAction::Allow` unconditionally. | 6.2 |
| `sources/goose-adversary_inspector.rs` | <https://github.com/aaif-goose/goose> `crates/goose/src/security/adversary_inspector.rs` | Goose's adversary reviewer "fails open (allows the tool call)" per its own code comment; disabled when `adversary.md` absent. | 6.2 |

## 7. Cloned repositories (bulkhead, compart, nono)

These are full git clones, not single-file downloads. The survey cites
specific files in them. **Always cite these repos by their clone URLs
below, not by local paths**: local layouts vary by checkout, and the
nono clone in particular is gitignored and not checked in.

The local paths below are relative to the compart repo root (this repo,
which contains `research/`). The research lives here, so someone with
just compart can re-create the layout by cloning nono into `nono/` (it
is gitignored; see `.gitignore`). bulkhead is a separate repo; in the
current workspace it is the parent directory this compart checkout is
nested in.

| Repo | Clone URL | Local path (rel. to compart repo root) | Files cited in the survey |
| ----- | --------- | ----- | ------------------------------------------- |
| bulkhead | <https://github.com/david-a-wheeler/bulkhead> | `bulkhead/` (the parent workspace; a separate repo) | `README.md`, `architecture.md`, `research.md` (merged into the survey and deleted 2026-12-18; see git history), `local-ai-plan.md`, `config.sh`, `manage-models.sh`, `goose.md`, `nftables.template.conf` (lines 38-40, the DNS gap) |
| compart | <https://github.com/david-a-wheeler/compart> | `compart/` (this repo) | `README.md`, `design.md`, `compartments.md`, `ASSURANCE_CASE.md`, `other-sandboxes.md` (merged into the survey and deleted 2026-12-18; see git history), `history/threat-model.md` |
| nono | <https://github.com/always-further/nono> | `nono/` (nested clone; gitignored) | `README.md`, `crates/nono/src/sandbox/linux.rs` (io_uring/ seccomp), `crates/nono-proxy/src/connect.rs` (re-resolve-and-dial), `crates/nono-proxy/src/config.rs` (<code>ALWAYS_DEN&#73;ED_HOSTS</code>, ambiguous-path refusal), `crates/nono-proxy/src/filter.rs`, `crates/nono-proxy/src/tls_intercept/` |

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