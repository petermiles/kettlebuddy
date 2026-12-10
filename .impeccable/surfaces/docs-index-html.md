---
version: 1
slug: "docs-index-html"
primary_target: "docs/index.html"
related_targets: []
---

# Surface brief: docs/index.html (GitHub Pages site)

Scope: the one-page site Pete sends to coworkers. Mode: persuade. Audience and facts: PRODUCT.md.
Job: a coworker who has never held a kettlebell understands what the app does in seconds, believes "I can actually do this at my desk", downloads it, and gets through the unsigned-app first launch.
Proof on hand: real app screens (debug flags), the tour video, a rendered kettlebell. No testimonials, counts or press.
Must not feel like: a generic startup/AI landing page, gym-bro energy, a clinical physio office, or cute/childish.
Constraints: static HTML/CSS/JS on GitHub Pages; download button resolves the latest release dmg via the GitHub API with releases/latest as fallback; the app's own redesign follows this world later (visual only).

## Direction contract

THESIS: Present Kettlebell Buddy the way teenage engineering presents a pocket synth: one beautifully lit object, plainspoken lowercase copy that lists what it does without selling, tiny uppercase annotations pinned to the parts. It refuses the category default of dark gradients, feature-card grids and fitness hype.

OWN-WORLD: Light studio grey ground (#ededeb family) like a seamless backdrop, near-black ink, one signal orange taken from the app icon for the action and active states, and nothing else. A light-weight neo-grotesk in lowercase for headlines and body; the same face in small uppercase for annotations and the spec sheet; tabular numerals for times and weights. Components are drawn like hardware: rounded-square keys for the hour sequencer, thin hairline leader lines for callouts, a boxed tag beside the name.

STORY: The visitor reads "kettlebell buddy [for mac]", one sentence of what it does, a run-on paragraph in Pete's voice listing what's inside, a short uppercase feature list, then "download for mac" in orange. They see the kettlebell and the session window as objects, press hour keys to see what a day holds, see that check-in knows left from right, scan the spec sheet, then install: copy a prompt for their AI assistant (Pete's chosen simplest path), or paste the one-line installer in Terminal, or open the .dmg steps.

FIRST VIEWPORT: Centered stack on the grey backdrop: name with boxed "for mac" tag at ~64px light, lowercase headline at ~44px, a five-line centered paragraph, a four-line uppercase spec list, and the orange "download for mac. 1.3.0" link as the primary action, all above the fold at 1440x900. A large rendered cast-iron kettlebell enters from the lower right, cropped by the viewport edge at an angle, with one small uppercase callout on the left.

FORM: teenage engineering product page (OP-1 field), pinned by the user. seed: none (pinned) "i liked the teenage engineering one". Signature interaction: the hour sequencer, eight rounded-square keys 9 to 4 like an OP-1 key row; pressing one lights it orange and shows that slot's real default session (title, kind, minutes, moves). Motion: one authored moment, the kettlebell easing up into place on load; keys depress on press.

FINISH: "unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance"
