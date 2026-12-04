# human-ui

Helps interfaces look designed for a specific product instead of interchangeable. It is about quality and fit, not about hiding how something was made, and it makes no claim about who wrote the code.

## What it provides
- A workflow: gather real inputs (logo, brand colours, existing screens, real content), write 3 to 5 product-specific design decisions, build with tokens, scan, review in a browser, scan again.
- `references/human-craft.md`: the swap test, a table of generic patterns with better choices, what natural looks like, and the build process.
- `scripts/scan.ps1`: an offline scanner for common generic-template patterns.

## The scanner
```powershell
powershell -NoProfile -File scan.ps1 -Path E:\site\src
powershell -NoProfile -File scan.ps1 -Path .\styles.css -Top 8
powershell -NoProfile -File scan.ps1 -Path .\src -Strict -MaxWeight 12   # exit code 1 above the weight
```
It reads `.css .scss .less .html .htm .vue .svelte .jsx .tsx .php .cshtml .razor .astro` files, skips dependency and build folders, and writes nothing. Windows PowerShell 5.1 only; no network; works in Constrained Language Mode.

| Flag | What it looks for |
|---|---|
| gradient-purple | purple, indigo or pink gradients and default-palette utility classes |
| glass | `backdrop-filter: blur`, `backdrop-blur` |
| radius | corner radius 24px and above |
| shadow | box shadows with 40px+ blur |
| emoji-icon | emoji used as icons in markup |
| hover-scale | hover scale effects |
| transition-all | `transition: all` |
| animation | bounce, pulse, ping, float loops |
| copy | marketing cliches ("unlock the power", "seamless", "elevate", ...) |
| placeholder | lorem ipsum, "John Doe", "Acme Inc" |
| center-heavy, em-dash | heavy centred text, many em dashes in page text |
| project checks | palette sprawl (24+ colours), type scale drift (12+ sizes), radius drift (6+), stock-fonts-only |

Results are weighted and banded (minor, notable, heavy). Every flag is a prompt to decide: keep what is intentional and say why (for example, a pulse that marks a live port is fine).

## Where it is used
`frontend-ui-ux` and the `ui-reviewer` agent use it for web work. `flutter-dart`, `php-wordpress`, `android-root-modules`, `selfhosted-containers`, `dotnet-csharp`, `python-development` and `game-server-tooling` point to it for any UI. The global rules block adds a short "User interfaces" section.

## Limits
- Heuristic. A clean scan does not mean good design, and a flag is not proof of a problem.
- It checks source text, not rendered pages; use the browser review for that.
- It cannot judge brand fit; the swap test and your own eye do.
