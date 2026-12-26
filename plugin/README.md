# roguekit (plugin)

Skills, agents and a local token-saver hook for Claude Code, part of the RogueKit toolkit. It contains 29 on-demand skills (engineering workflows, language guidance, UI, token and context management), six agents (Sonnet by default, Opus for architecture and stubborn bugs) and a `PreToolUse` hook that blocks oversized or generated-file reads and unbounded `git log`. The hook makes no network requests and stores nothing; set `ROGUEKIT_TOKEN_SAVER=off` to disable it.

```text
/plugin install roguekit --marketplace RogueAssassin/roguekit
```

The repository is private, so you need access to it. Install, usage and the optional global rules block are documented in the README at the repo root.