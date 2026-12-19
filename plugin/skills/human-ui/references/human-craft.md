# Human craft: UI that does not look generated

The goal is not to hide how something was made. It is to avoid the generic defaults that make unrelated products look alike, and to make choices that belong to this product, these users and this brand. The `scripts/scan.ps1` scanner finds common generic-template patterns; it cannot judge taste or detect who wrote the code.

## The swap test
Cover the logo and product name. Could this page belong to any of a hundred other products? If yes, it needs specifics: the brand's own colours, its real content, its vocabulary, a layout shaped by what users actually do.

## Start from the product, not from a template
1. **Collect real inputs first**: the logo and brand colours, existing screens, the README and docs, real labels and data, screenshots of what users do daily. Derive the palette and tone from these.
2. **Name the context**: who uses it, on what device, how often, in what mood (a network engineer at a rack, a shopper on a phone, an admin doing weekly checks). Density, contrast and tone follow.
3. **Write down 3 to 5 design decisions** specific to this product (for example "dense tables, quiet chrome, one teal accent, tabular numbers, no hero sections") and apply them everywhere.

## Common generic tells and what to do instead
| Tell | Do instead |
|---|---|
| Purple/indigo-to-blue or pink gradients, glow blobs | Flat or very subtle tonal surfaces; use the brand's own colour; gradient only where it carries meaning |
| Glassmorphism and blur on everything | Solid surfaces; blur only for one overlay if it helps legibility |
| Everything rounded 16-28px, pill buttons everywhere | A small radius scale chosen once (for example 4, 8, 12); radius matched to the brand's character |
| Soft oversized shadows on every card | Borders or spacing for grouping; one or two shadow levels, used for elevation only |
| Emoji or generic icon blobs as feature icons | One consistent icon set, or none; real screenshots or illustrations for features |
| Three equal feature cards, then four stat counters, then a CTA band | Structure that follows the content; vary scale and rhythm; lead with the real thing (the product, the data) |
| Centred text blocks and centred hero over a gradient | Left-aligned reading text; layouts anchored to a grid with deliberate asymmetry |
| One default font at one weight, or a trendy font without pairing logic | One family with real weight range, or a considered pair; set sizes on a scale; use the font's tabular and optical features |
| Hover that scales everything 1.05, bounce and pulse animations | Small, purposeful feedback (colour, 1-2px movement, focus rings); motion only to explain change |
| "Unlock the power of...", "seamless", "elevate", "supercharge", "revolutionize" | Plain statements of what it does, in the product's own voice, with specifics (numbers, names, outcomes) |
| Perfect lorem-ipsum symmetry, stock photos of handshakes, invented testimonials | Real content or honest placeholders marked as such; never fabricate people, quotes or logos |
| Dark mode as inverted default, neon accents on near-black | A designed second palette with softened colour and checked contrast |
| Every section the same height, padding and background | Rhythm: dense areas next to open ones; spacing from a scale, varied on purpose |

## Second-round defaults
Removing the obvious tells often lands on the next set of habits. Treat these as defaults too, unless the brand asks for them:
- Cream background, high-contrast serif and a terracotta accent; or near-black with one acid accent.
- Hairline rules, zero radius and newspaper columns applied to content that is not editorial.
- A tracked-out capitals label above every heading; one headline word in a different colour or italic.
- Details joined with middle dots; an arrow on every link; monospace for any small number.
- 01 / 02 / 03 beside things that are not a sequence.
- The same fade-up as each section scrolls in; every card reacting to hover.
- Product screens: "+12% from last month" tiles nobody asked for, "No items yet" with no next step, "Something went wrong" toasts.

Ask of each choice: would I have done this for any similar page? If yes, it came from habit, not from the product.

## What natural looks like
- **A point of view.** A small number of decisive choices repeated consistently beat many decorative ones.
- **Restraint.** One accent colour, a neutral ramp tinted toward the brand hue, status colours used only for status.
- **Hierarchy through type and space**, not boxes and effects.
- **Content-first.** Real labels, real numbers, realistic edge cases (long names, empty states). Tools for experts can be dense; marketing pages can be spacious. Match the domain.
- **Details that show care**: aligned baselines, optical alignment of icons and text, consistent states, thoughtful empty and error states, keyboard behaviour, sensible tab order, proper focus styling restyled rather than removed.
- **Voice.** Short, specific, human wording. Say "Couldn't save. Check your connection and try again." not "An unexpected error occurred." Use the same words the users use.
- **Honest imperfection is fine.** A slightly irregular layout that suits the content beats a flawless template.

## Process for building or restyling
1. Gather inputs (above; `scan.ps1 -Tokens` lists the values already in use) and write the product's design decisions, in the project's `DESIGN.md` if it has or wants one.
2. Build structure and content with real text before any styling.
3. Apply tokens: palette from the brand, type scale, spacing scale, radius scale, shadow levels (two at most).
4. Run `scripts/scan.ps1` on the changed files; remove each flagged pattern unless there is a stated reason to keep it.
5. Review in a real browser at phone and desktop widths (see `frontend-ui-ux` references), then re-run the scanner. Squint at a screenshot: if every block has the same size, weight and spacing, nothing leads.
6. In the report, list the product-specific decisions made and anything deliberately kept that the scanner flagged.

## Never
- Pass off fabricated testimonials, customer logos, statistics or reviews as real.
- Copy another product's distinctive layout, imagery or branding; take principles, not pixels.
- Claim a page "passes AI detection" or is "undetectable". Quality and fit are the goal.
