# RogueKit

A lean, token-conscious toolkit for [Claude Code](https://claude.com/claude-code) on Windows: engineering skills, review/debug/architecture agents, a local token-saver hook, and a small set of global rules. **Sonnet by default, Opus only when the job needs it.**

RogueKit is an independent community project. It is not affiliated with or endorsed by Anthropic.

## What you get

| Part | What it is | Context cost |
|---|---|---|
| **Plugin `roguekit`** | 29 skills, 6 agents, 1 hook, installed through Claude Code's native plugin system | Skill/agent *descriptions* only; skill bodies load when used |
| **Global rules** | One marked block appended to your `~/.claude/CLAUDE.md` (the one thing a plugin cannot ship) | About 1.3k tokens every session |
| **Installer** | `scripts/Install-RogueKit.ps1`: install, doctor, audit, uninstall, optional extras | None |

Run `.\scripts\Install-RogueKit.ps1 -Action Audit` any time to see the real numbers on your machine.

### Skills

Skills load on demand. Claude picks them when the task matches their description, or you can invoke one by name (plugin skills show up as `roguekit:<name>` when you type `/`).

| Skill | Use it for |
|---|---|
| `plan-and-verify` | Plan, test first, implement, fresh-context review, verify, for non-trivial changes |
| `session-handoff` | Save or resume a compact handoff note before `/clear` or when pausing |
| `context-budget` | Diagnose what is eating your context and pick the smallest fix |
| `model-routing` | When to stay on Sonnet and when to escalate to Opus |
| `token-efficiency` | Token-aware workflow for long or heavy sessions, with a script that trims build and test output to the errors |
| `mcp-plugins` | Choosing, vetting, auditing MCP servers and plugins |
| `graphify-guide` | When and how to use Graphify on large codebases |
| `dotnet-csharp`, `java-development`, `python-development`, `rust-oxide-carbon`, `powershell-windows` | Language and platform guidance |
| `frontend-ui-ux`, `sql-database`, `azure-cloud`, `api-automation`, `git-github-ci` | Frontend, data, cloud, APIs, Git/CI |
| `game-server-tooling` | Dedicated game server managers, SteamCMD, RCON |
| `free-model-assist` | Hand small side tasks to free or local model APIs (built-in PowerShell script, nothing to install) |
| `free-apis` | Check current package versions, vulnerabilities, end-of-life dates and releases from free public APIs |
| `code-map` | Find definitions, usages, outlines and imports in a large codebase with a built-in offline map |
| `human-ui` | Make interfaces look designed for the product, not templated, with an offline scanner for generic patterns |
| `selfhosted-containers`, `linux-server-admin` | Docker/Podman Compose services and update scripts; lockout-safe SSH, firewall, nginx, systemd, cleanup |
| `php-wordpress`, `flutter-dart`, `android-root-modules` | WordPress/PHP plugins and themes; Flutter apps; Android root modules and companion apps |
| `security-review`, `performance-review` | Security audits and profiling-led optimisation |

### Agents

| Agent | Model | Use it for |
|---|---|---|
| `code-reviewer` | Sonnet | Review a diff from a fresh context |
| `ui-reviewer` | Sonnet | Review a page in a real browser and prioritise UI/UX fixes |
| `debugger` | Sonnet | Reproduce and root-cause bugs |
| `architect` | **Opus** | Architecture and migration design |
| `deep-debugger` | **Opus** | Escalation for bugs that survived two fix attempts |
| `context-auditor` | Haiku | Read-only audit of context and token waste |

### Token-saver hook

A local `PreToolUse` hook denies, with a reason Claude can act on:

- `Read` of files over 150 KB with no `limit`, lockfiles, minified bundles, source maps, and anything inside `node_modules` or `.git/objects`.
- `git log` with no count or date bound.

It makes no network requests, stores nothing, and lets the call through if anything goes wrong. Set `ROGUEKIT_TOKEN_SAVER=off` to disable it, or `ROGUEKIT_READ_MAX_KB=300` to change the size limit. It is a guard against waste, not a compressor.

## Requirements

- Windows 10/11 with Windows PowerShell 5.1 or PowerShell 7 (`powershell` on PATH)
- [Claude Code](https://claude.com/claude-code) 2.1 or newer (`claude --version`)
- Git (to clone this repo)

## Install

### Option A: clone and run the installer (recommended)

```powershell
git clone https://github.com/RogueAssassin/roguekit.git
cd roguekit
.\scripts\Install-RogueKit.ps1 -WhatIf     # preview, changes nothing
.\scripts\Install-RogueKit.ps1             # install
```

Then **restart Claude Code** (CLI and Desktop) and verify:

```powershell
.\scripts\Install-RogueKit.ps1 -Action Doctor
```

Keep the cloned folder: the plugin marketplace points at it. To install straight from GitHub instead, so you can delete the clone, use `-Source RogueAssassin/roguekit`.

### Option B: plugin only, no clone

Inside Claude Code:

```text
/plugin marketplace add RogueAssassin/roguekit
/plugin install roguekit@roguekit
```

This installs the skills, agents and hook but not the global rules block. Add the rules later by cloning and running `.\scripts\Install-RogueKit.ps1 -SkipPlugin`.

Use **one** install path. Do not install the plugin by hand and then run the installer's plugin step again, and do not stack RogueKit on top of other large bundles that ship the same skills.

### What the installer changes

- Adds or updates one block in `~/.claude/CLAUDE.md`, between `<!-- BEGIN ROGUEKIT MANAGED -->` and `<!-- END ROGUEKIT MANAGED -->`. Everything else in that file is left alone, and a timestamped backup goes to `~/.roguekit/backups/` first.
- Registers the `roguekit` marketplace and installs the plugin using the `claude` CLI.
- Writes `~/.roguekit/state.json`.

It never edits `settings.json`, credentials, MCP configuration or any project files, and every step honours `-WhatIf`.

### Upgrading from the earlier "ClaudePack"

Just run `.\scripts\Install-RogueKit.ps1`. It detects an old ClaudePack install, removes its files only if they are byte-for-byte unmodified (modified files are kept with a warning), uninstalls the old plugin, and replaces the old rules block in place. The old `~/ClaudeCode-Global-Pack` data folder is left for you to delete. Use `-KeepOldPack` to skip this.

## Using it

1. Work normally. Start on Sonnet (`"model": "sonnet"` in `~/.claude/settings.json`, or `/model sonnet`). The rules tell Claude to hand the hard step to an Opus agent only for architecture, security-sensitive reasoning, big cross-cutting refactors, or a failure that survives two distinct fix attempts.
2. For a real feature or bug, ask for `plan-and-verify`. For a design question, delegate to the `architect` agent. For a stubborn bug, use `deep-debugger`.
3. Before `/clear` or when pausing, ask for `session-handoff`; resume later by asking it to read the handoff.
4. If a session feels slow or costly, ask for `context-budget` and run `/context`.
5. If the token saver blocks a call, follow its message (ranged read, bounded command). Do not disable it to work around one denial.

### Model strategy

Sonnet is the baseline. Escalate for one hard step with the Opus agents or `/model opus`, then return with `/model sonnet`. `/model opusplan` (Opus plans, Sonnet executes) is also available. The `sonnet` and `opus` aliases resolve to Sonnet 5.6 and Opus 5.6 on the Anthropic API with Claude Code 2.1.354 or later (`claude update`). RogueKit never changes your main model or settings by itself.

## Optional extras

### MCP servers (opt-in)

```powershell
.\scripts\Install-RogueKit.ps1 -McpServers context7
```

Choices: `context7` (current library docs), `playwright` (browser testing of an existing UI), `chrome-devtools` (live DOM/console/performance). They run third-party npm packages through `npx`, so **Node.js 18+ must be installed**, and each one adds tool definitions to every session. Add only what you need. Existing servers with the same name are preserved. Remove with `claude mcp remove <name>`.

### Free models and free APIs (built in, nothing to install)

Two skills use small PowerShell scripts that ship inside the plugin. They need only the Windows PowerShell that comes with Windows: no Python, Node, proxy or background service, and no changes to your machine unless you save a key yourself.

- `free-model-assist` lets Claude hand small, low-risk side tasks (summaries, drafts, second opinions) to **free or local model APIs** such as Groq, OpenRouter, Gemini, NVIDIA, Mistral, GitHub Models or Ollama. Keys are optional, stored encrypted for your Windows user if you choose, and prompts that look like secrets are refused. See [docs/free-model-assist.md](docs/free-model-assist.md).
- `free-apis` lets Claude check **current facts** (latest package versions, known vulnerabilities, end-of-life dates, GitHub releases) from free public APIs with no key. See [docs/free-apis.md](docs/free-apis.md).

Free models are weaker than Claude and free tiers change, so both tools send only what you approve and treat results as drafts to verify.

## Documentation

Everything RogueKit provides, with uses and examples, is in [docs/](docs/README.md): [skills](docs/skills.md), [agents](docs/agents.md), [hook and rules](docs/hook-and-rules.md), [installer](docs/installer.md), [free model assist](docs/free-model-assist.md), [free APIs](docs/free-apis.md), [code map](docs/code-map.md), [human UI](docs/human-ui.md).

## Monthly check

```powershell
.\scripts\Install-RogueKit.ps1 -Action Audit
```

Estimates the always-on cost of your global rules, skills, plugins and MCP servers. Remove what you did not use (`claude plugin uninstall <name>`, `claude mcp remove <name>`).

## Update

```powershell
cd roguekit
git pull
.\scripts\Install-RogueKit.ps1
```

Restart Claude Code afterwards.

## Uninstall

```powershell
.\scripts\Install-RogueKit.ps1 -Action Uninstall
```

Removes the plugin, the marketplace entry and the managed rules block (with a backup). It does not remove MCP servers or `~/.roguekit`; the command prints how to remove those.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Skills do not appear | Restart Claude Code; run `-Action Doctor` |
| `Doctor` says plugin not installed | Run the installer without `-SkipPlugin`, or use Option B |
| Rules block appears twice | Run the installer once more; if it persists, remove the extra block by hand |
| Duplicate skills listed | An old copy exists under `~/.claude/skills`; Doctor lists them. Delete the user-level copies |
| A read or `git log` was blocked | Read with `offset`/`limit`, or add `-n 20`. Temporarily: `$env:ROGUEKIT_TOKEN_SAVER='off'` |
| MCP server fails to connect | Install Node.js 18+, then `claude mcp list` |
| Script blocked by execution policy | Your policy is doing its job. On your own PC, `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned` is the usual setting. On a work or managed device, do not bypass it: ask your administrator, or use Option B (plugin only) and see [docs/managed-devices.md](docs/managed-devices.md) |

## Security and privacy

- No telemetry, no network calls from the hook or installer (MCP servers fetch npm packages only if you opt in; the free-model and free-API helpers contact third-party services only when you or Claude run them, and can be switched off with `ROGUEKIT_OFFLINE=1`).
- All content is plain text you can read before installing: `plugin/` (skills, agents, hook) and `rules/global-rules.md`.
- Plugins and MCP servers run with your permissions. Review anything you add, including this repo.

## Repository layout

```text
.claude-plugin/marketplace.json   marketplace definition
plugin/                           the plugin (skills, agents, hooks)
rules/global-rules.md             text of the managed CLAUDE.md block
scripts/Install-RogueKit.ps1      installer, doctor, audit, uninstall
docs/                             full documentation
```

## Credits

Ideas for the plan/test/review/verify workflow, session handoff and the lifecycle-style installer were inspired by the MIT-licensed [ECC](https://github.com/affaan-m/ecc) project. No ECC code or content is included. The free-model and free-API helpers follow a common community idea (see projects such as free-claude-code, AGPL); they are independent implementations and contain none of that code.

## License

MIT. See [LICENSE](LICENSE).
