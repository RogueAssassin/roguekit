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
powershell -NoProfile -File scan.ps1 -Path .\src -Tokens                 # colours, fonts, sizes, radii, shadows in use
powershell -NoProfile -File scan.ps1 -Path .\src -SaveBaseline base.txt  # record what is there today
powershell -NoProfile -File scan.ps1 -Path .\src -Baseline base.txt      # report only what is new
```
It reads `.css .scss .less .html .htm .vue .svelte .jsx .tsx .js .ts .mjs .php .cshtml .razor .astro` files and skips dependency, build, minified, test and `wwwroot\lib` files. It writes only the baseline file you ask for. Windows PowerShell 5.1 only; no network; works in Constrained Language Mode.

`-Tokens` saves context: a few lines instead of reading whole stylesheets.

### Keeping an intentional choice
- On the line or the line above: `human-ui-ignore: radius,shadow -- brand cards`
- Anywhere in a file, for the whole file: `human-ui-ignore-file: animation -- live status`
- In `.human-ui-ignore` at the scanned folder, one `rule [path wildcard]` per line: `eyebrow`, or `radius marketing\*`

The report says how many findings were ignored or already in the baseline. Baselines match on rule, file and line text, so moving a line does not report it again.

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
| gradient-text | gradient-filled text |
| fade-up | scroll or entrance fade-up effects |
| eyebrow | tracked-out capitals labels (also flags some legitimate table headers) |
| accent-word | one headline word styled differently |
| dot-meta, arrow-cta | middle-dot detail strings, arrows appended to link or button text |
| numbered-markers | three or more 01 / 02 / 03 markers in a file |
| focus-removed | `outline: none` with no visible focus replacement nearby |
| generic-error | "Something went wrong", "Oops" |
| project checks | palette-sprawl (over 24 colours), type-drift (over 12 sizes), radius-drift (over 6), stock-fonts, reduced-motion, default-look (cream + terracotta, or near-black + acid green) |

Results are weighted and banded (minor, notable, heavy). Every flag is a prompt to decide: keep what is intentional and say why (for example, a pulse that marks a live port is fine).

## Where it is used
`frontend-ui-ux` and the `ui-reviewer` agent use it for web work. `flutter-dart`, `php-wordpress`, `android-root-modules`, `selfhosted-containers`, `dotnet-csharp`, `python-development` and `game-server-tooling` point to it for any UI. The global rules block adds a short "User interfaces" section.

## Limits
- Heuristic. A clean scan does not mean good design, and a flag is not proof of a problem.
- It checks source text, not rendered pages; use the browser review for that.
- It cannot judge brand fit; the swap test and your own eye do.
