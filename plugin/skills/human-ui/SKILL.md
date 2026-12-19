---
name: human-ui
description: Use when building, restyling or reviewing any user interface (web, mobile, desktop, admin tools, dashboards, emails) so it looks designed for this product, not like a generic template. Includes an offline scanner for common generic patterns.
---
# Human UI

Make interfaces feel designed by a person who understands the product: specific, restrained, consistent and honest. This is about quality and fit, not hiding how it was made.

## Workflow
1. **Gather real inputs** before styling: logo and brand colours, existing screens and CSS, README or docs, real labels and data. Derive palette, tone and vocabulary from them. Read `DESIGN.md` first if the project has one; to see existing values without reading the stylesheets, run `scan.ps1 -Path <folder> -Tokens`.
2. **Write 3 to 5 product-specific design decisions** (density, accent colour, type, radius scale, voice) and keep to them. Offer to record them in `DESIGN.md` so later sessions match.
3. **Build with tokens**: brand-derived palette, one type scale, one spacing scale, a small radius set, at most two shadow levels.
4. **Scan the files you changed**: `powershell -NoProfile -File <skill dir>/scripts/scan.ps1 -Path <folder or file>`. It lists generic-template patterns with file and line, including markup built in JS. Fix each one or keep it with a reason: `human-ui-ignore: <rule> -- reason` on or above the line. In an existing project, run `-SaveBaseline <file>` before editing and `-Baseline <file>` after, so only what you added is reported.
5. **Review in a real browser** with the `frontend-ui-ux` skill and the `ui-reviewer` agent, then re-scan.

## Load when needed (in this skill folder)
- `references/human-craft.md`: the swap test, a table of generic tells and better choices, what natural looks like, and the build process. Read before any new or restyled UI.

## Rules
- The scanner is advisory and heuristic. A flag is a prompt to decide, not a verdict, and a clean scan does not mean good design. It never judges who wrote the code.
- Do not invent testimonials, customer logos, statistics or people. Use real content or clearly marked placeholders.
- Do not imitate another product's distinctive branding; use principles, not pixels.
- Keep the project's existing design system when there is one; apply this to new work and gaps.
- Never promise a page is "undetectable as AI". Report the decisions made and what the scan found.

More: `docs/human-ui.md` in the RogueKit repository.
