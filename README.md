# awesome-agent-skills

A growing collection of **portable agent skills** — reusable, CLI-agnostic playbooks for agentic
coding LLMs. They're written to work across the major agentic CLIs as the **driver**:

- **Claude Code** (Anthropic) — primary target
- **Codex** (OpenAI) — first-class
- **grok** (xAI)
- **agy** (Google / Antigravity)

Each skill is a self-contained directory under [`skills/`](skills/) with a `SKILL.md` (the entry point)
plus any companion docs and scripts it needs. Skills avoid hard-wiring any single project, repo layout, or
runtime so you can drop them into different projects and machines.

## Skills

| Skill | What it does |
|---|---|
| [`grand-council-consensus`](skills/grand-council-consensus/) | Convene every available LLM family (claude · codex · grok · agy) at max reasoning to debate a hard, high-stakes decision to **unanimous consensus**, or to run a self-verifying **gate** that certifies a human-pre-authorized automated action (e.g. an auto-merge). One veto rejects. Ships with `run-council.sh`, a codified, liveness-smoked, quorum-enforcing gate runner. |

More skills will be added over time.

## Installing a skill into your CLI

Skills follow the [Anthropic "skills"](https://docs.claude.com) convention (a directory with a `SKILL.md`
carrying YAML frontmatter: `name` + `description`). How you make it discoverable depends on your CLI:

- **Claude Code** — copy or symlink the skill directory into `~/.claude/skills/<name>/` (user-global) or
  `<project>/.claude/skills/<name>/` (project-local). It's then invocable via the `Skill` tool.
- **Codex / grok / agy** — point your skill/prompt-loading mechanism at the skill directory, or paste the
  relevant `SKILL.md` + companion files into context. The skills are plain Markdown + shell, so they work
  even where there's no native skill loader.

A simple way to get them all:

```bash
git clone https://github.com/lukasz7251/awesome-agent-skills.git
ln -s "$PWD/awesome-agent-skills/skills/grand-council-consensus" ~/.claude/skills/grand-council-consensus
```

## Requirements

Individual skills note their own dependencies. `grand-council-consensus` expects:

- A POSIX `bash` (the runner is bash 3.2-safe) and `gtimeout`/`timeout` (`brew install coreutils` on macOS).
- The CLIs you want on the council reachable on `PATH` (`codex`, `grok`, `agy`, `claude`). At least **3
  distinct vendor families** must be available to convene.

## Conventions

- One skill per directory; `SKILL.md` is always the entry point.
- No project-, repo-, or company-specific details baked in — skills stay portable.
- Scripts are POSIX/`bash 3.2`-friendly and self-verifying where they gate an automated action.

## License

[MIT](LICENSE).
