---
name: Kettlebell Buddy
description: A pocket-synth look for a kettlebell coach. Studio-grey ground, near-black ink, one signal orange, light lowercase Albert Sans, hardware keys and black display panels. Website and macOS app share it.
colors:
  ground: "#ededeb"
  ink: "#141414"
  soft: "#5c5c58"
  hair: "#c6c6c1"
  key: "#f7f7f5"
  signal: "#ff5a00"
  screen: "#0d0d0d"
  screen-text: "#f2f2ef"
  screen-soft: "#a8a8a2"
  screen-rule: "#2a2a28"
  pain-mild: "#ffd633"
  pain-moderate: "#e8a100"
  pain-severe: "#c71729"
  key-edge: "rgba(0, 0, 0, 0.16)"
typography:
  display:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "64px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "-0.02em"
  headline:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "44px"
    fontWeight: 300
    lineHeight: 1.12
    letterSpacing: "-0.015em"
  section:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "40px"
    fontWeight: 300
    lineHeight: 1.15
    letterSpacing: "-0.015em"
  panel-heading:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "28px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  readout:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "64px"
    fontWeight: 200
    lineHeight: 1
    letterSpacing: "-0.02em"
    fontFeature: "\"tnum\" 1"
  key-numeral:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "34px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
    fontFeature: "\"tnum\" 1"
  lead:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "21px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  body:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "19px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
    fontFeature: "\"tnum\" 1"
  body-small:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "16px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  key-label:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "21px"
    fontWeight: 500
    lineHeight: 1.5
    letterSpacing: "0em"
  label-caps:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "12px"
    fontWeight: 350
    lineHeight: 1.6
    letterSpacing: "0.03em"
  mono:
    fontFamily: "ui-monospace, SF Mono, Menlo, monospace"
    fontSize: "15px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0em"
  caption:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: 1.5
    letterSpacing: "0em"
  section-lead:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "20px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  spec-value:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "17px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  body-mobile:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "18px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "0em"
  name-mobile:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "38px"
    fontWeight: 300
    lineHeight: 1.5
    letterSpacing: "-0.02em"
  headline-mobile:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "27px"
    fontWeight: 300
    lineHeight: 1.12
    letterSpacing: "-0.015em"
  section-mobile:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "30px"
    fontWeight: 300
    lineHeight: 1.15
    letterSpacing: "-0.015em"
  readout-mobile:
    fontFamily: "Albert Sans, Helvetica Neue, Arial, sans-serif"
    fontSize: "48px"
    fontWeight: 200
    lineHeight: 1
    letterSpacing: "-0.02em"
    fontFeature: "\"tnum\" 1"
rounded:
  tag: "5px"
  kbd: "6px"
  row: "8px"
  field: "10px"
  copy-key: "12px"
  card: "14px"
  key: "16px"
  panel: "18px"
  disc: "50%"
spacing:
  hair-gap: "7px"
  key-gap: "14px"
  card-padding: "20px"
  gutter: "24px"
  panel-padding: "30px"
  rule-gap: "40px"
  section: "120px"
components:
  key-signal:
    backgroundColor: "{colors.signal}"
    textColor: "{colors.ink}"
    typography: "{typography.key-label}"
    rounded: "{rounded.key}"
    padding: "16px 28px 18px"
  key-plain:
    backgroundColor: "{colors.key}"
    textColor: "{colors.ink}"
    typography: "{typography.key-label}"
    rounded: "{rounded.key}"
    padding: "0 20px"
    height: "44px"
  key-ink:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.screen-text}"
    typography: "{typography.key-label}"
    rounded: "{rounded.key}"
    padding: "0 20px"
    height: "44px"
  hour-key:
    backgroundColor: "{colors.key}"
    textColor: "{colors.ink}"
    typography: "{typography.key-numeral}"
    rounded: "{rounded.key}"
  hour-key-pressed:
    backgroundColor: "{colors.signal}"
    textColor: "{colors.ink}"
  copy-key:
    backgroundColor: "{colors.signal}"
    textColor: "{colors.ink}"
    rounded: "{rounded.copy-key}"
    padding: "11px 18px 13px"
  display-panel:
    backgroundColor: "{colors.screen}"
    textColor: "{colors.screen-text}"
    rounded: "{rounded.panel}"
    padding: "26px 30px 28px"
  card:
    backgroundColor: "{colors.key}"
    textColor: "{colors.ink}"
    rounded: "{rounded.key}"
    padding: "{spacing.card-padding}"
  field:
    backgroundColor: "{colors.key}"
    textColor: "{colors.ink}"
    rounded: "{rounded.field}"
  name-tag:
    textColor: "{colors.ink}"
    rounded: "{rounded.tag}"
    padding: "1px 7px 2px"
  kbd:
    backgroundColor: "{colors.key}"
    textColor: "{colors.ink}"
    rounded: "{rounded.kbd}"
    padding: "3px 7px 4px"
  list-row-selected:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.screen-text}"
    rounded: "{rounded.row}"
    padding: "6px 12px"
  pain-badge-severe:
    backgroundColor: "{colors.pain-severe}"
    textColor: "#ffffff"
    rounded: "{rounded.disc}"
---

# Design System: Kettlebell Buddy

## Overview

**Creative North Star: "The Pocket Synth"**

Kettlebell Buddy is presented the way teenage engineering presents an OP-1: one well-lit object on a seamless studio-grey backdrop, plainspoken lowercase copy that lists what it does without selling, and tiny uppercase annotations pinned to the parts they name. Everything that can be pressed is a physical key; everything you read from across the room is a black display panel. The website (docs/index.html) and the macOS app (Theme.swift and the screens that use it) are one world, built from the same tokens.

The system is quiet on purpose. A light grey ground, near-black ink, and exactly one chromatic voice (signal orange, taken from the app icon) that marks the single thing to press or the thing currently lit. There is no gradient, no card grid and no stock-photo energy. It refuses gym-bro intensity, a clinical physio office, a generic dark AI landing page and anything cute or childish: the object is the proof, the copy is Pete talking.

Depth is mechanical rather than atmospheric: a key has a darker lower edge and sinks 2px when pressed; a display panel is a recessed black glass; product screenshots sit on the grey with one long soft shadow. Motion is a single authored moment (the kettlebell easing up on load) plus the key press.

**Key Characteristics:**
- Studio-grey ground, near-black ink, one signal orange; nothing else chromatic except the three pain-level colors in the body map.
- One face, Albert Sans, light and lowercase for headlines and body; small uppercase for annotations and spec sheets; tabular numerals for times and weights.
- Rounded-square hardware keys with a lower edge; black display panels for big readouts.
- Hairline leader lines and 1px rules, not boxes, to organise information.
- Lowercase, first-person, plain statements. No sales language.

## Colors

A grey studio with black ink and a single orange key light. Neutrals are slightly warm and carry the whole page; orange is rationed to the primary action, the pressed key, readout accents and annotation dots.

### Primary
- **Signal Orange** (#ff5a00): The one thing to press or the thing that is lit: the download key, the copy key, a pressed hour key, annotation dots, numerals and the active unit inside display panels, the focus outline, text selection, and the app tint. Text on it is always Ink, never white.

### Neutral
- **Studio Grey** (#ededeb): The page and window ground, like a seamless backdrop.
- **Ink** (#141414): All text, the dark key, selected rows, the outline on badges, dots and leader lines.
- **Soft Ink** (#5c5c58): Secondary text, captions, spec-sheet labels, the nav at rest. 5.7:1 on Studio Grey.
- **Hairline** (#c6c6c1): 1px rules between spec rows and steps, idle dots, card outlines in the app.
- **Key Cap** (#f7f7f5): Key faces, cards, inputs, inline code and kbd.
- **Display Black** (#0d0d0d): Display panels, command and prompt blocks.
- **Display Text** (#f2f2ef), **Display Soft** (#a8a8a2) and **Display Rule** (#2a2a28): Text, secondary text and rules inside a display panel (the timer ring track in the app uses Display Rule).

### Tertiary: pain levels (app only)
The body map is the one place color carries meaning beyond the signal. Mild **Pain Yellow** (#ffd633), moderate **Pain Amber** (#e8a100), severe **Pain Red** (#c71729); level 0 is Ink at 7% opacity. They stay apart from each other and from Signal Orange, and every badge carries its numeral (1, 2, 3; ink on yellow and amber, white on red) inside a 1.5px Ink ring, so level never relies on color alone.

### Named Rules
**The One Orange Rule.** Orange appears only where something is pressable or currently lit. If two oranges compete on a screen, one of them is wrong.

**The Ink On Orange Rule.** Text on Signal Orange is Ink (#141414). White on orange fails and looks like a fitness brand.

**The Numeral Carries Level Rule.** Pain level is never conveyed by color alone; the numeral stays on every badge.

## Typography

**Display, Body and Label Font:** Albert Sans (variable, 100 to 900, self-hosted latin woff2 on the site, bundled in the .app), falling back to Helvetica Neue, Arial. **Mono:** the system monospace, used only inside command and prompt blocks and inline code.

One neo-grotesk does everything. Headlines and body are light (300) and lowercase, which gives the page its plainspoken, un-hyped voice; weight rises only for the key label (500). Numbers (times, weights, hour keys, counters) use tabular figures. Display readouts drop to 200.

### Hierarchy
- **Display** (300, 64px, -0.02em, 1.5): the name "kettlebell buddy" on the site hero. In the app the same 64px light is the session title.
- **Headline** (300, 44px, -0.015em, 1.12): the lowercase hero sentence; also the 44px light titles of the check-in and onboarding screens.
- **Section** (300, 40px, -0.015em, 1.15): centered section headings, balanced wrap.
- **Panel Heading** (300, 28px): the session title inside the site's display panel.
- **Readout** (200, 64px, -0.02em, 1, tabular): the time inside the display panel; the numerals of the quick-start steps are the same 200 weight at 44px. In the app, countdown numerals are light and tabular inside a ring at about 0.4 of its diameter.
- **Key Numeral** (300, 34px, tabular): the hour on an hour key, with its am/pm in Label Caps.
- **Lead** (300, 21px for the hero paragraph, 20px for section leads, max 640 to 700px): one centered run-on paragraph.
- **Body** (300, 19px, 1.5, tabular; 16px for small notes and captions under figures, 15 to 17px in lists and spec values): everything else.
- **Key Label** (500, 21px on the site's download key, 15px on the copy key; 17px medium on app keys, 20 to 24px on app primary keys): lowercase action words.
- **Label Caps** (350, 12px, 0.03em, uppercase, 1.6): annotations, the feature list, legend, spec-sheet labels, hour-key am/pm (11.5px at 0.06em). In the app, `Caps` is regular weight with tracking at 4% of size.
- **Mono** (400, 15px, 1.5): commands and inline code only.

### Platform notes
- **Mobile ramp (site, under 760px):** name 38px (nowrap), headline 27px, hero paragraph 16.5px, section heading 30px, hour key numeral 28px, display time 48px, step text 18px with 34px numerals.
- **App ramp (SwiftUI, `Theme.font(size, weight)`):** 64 light session title; 56 light and 48 light large readouts and the skip title; 44 light check-in and onboarding titles; 34 light exercise name and big values; 22 to 30 medium move names; 17 regular body (the window default); 14 to 16 in the menu bar popover and secondary notes. Weights used: light, regular, medium; bold only inside pain badges.

## Layout

A single centered column on the grey ground; sections are separated by generous space, not boxes. Content width is 1180px max (960px for the key row, display panel and spec sheet, 760px for quick-start steps and the install prompt, 1080px for the figure pair). Page gutters are 24px (32px on the nav and footer). Sections are separated by 120px of top padding (88px on mobile) and the footer by 140px.

The rhythm inside a section is deliberate and loose: heading 14px above its lead, lead 48px above its object, an object-to-caption gap of 14 to 22px. The hour keys sit in an eight-column grid with a 14px gap (four columns and 10px under 760px). The spec sheet is two columns (56px column gap) of 170px-label rows; under 760px it is one column with 130px labels.

The first viewport at 1440x900 is a centered stack, name, headline, paragraph, spec list and the orange download key, with the kettlebell entering from the lower right, cropped by the viewport edge and rotated -14deg, and one uppercase callout at lower left. Under 760px the bell shrinks to 320px and the stack gains bottom padding for it.

Annotated product shots are an aspect-ratio frame (100:50): the screenshot at 70% width, hairline leader lines in SVG running from 13%-wide uppercase captions on either side to 9px orange dots on the parts they name. Under 1000px the leaders and dots are dropped and the captions stack beneath, each under a 1px hairline.

Breakpoints are 1000px (annotations stack) and 760px (single-column, smaller type). In the app, content width tops out at 680px inside a window, with 20 to 24px padding and 14 to 32px stack spacing.

## Elevation & Depth

Surfaces are flat and mechanical, not atmospheric. Depth comes from the key's physical edge, the recessed display panel and one long ambient shadow under product screenshots. No glows, no blurs, no colored shadows.

### Shadow Vocabulary
- **Key at rest** (`inset 0 -3px 0 rgba(0,0,0,0.07..0.16), 0 1px 0 rgba(0,0,0,0.12..0.2), 0 8px 16px -10px rgba(0,0,0,0.35..0.5)`): the inset line at the bottom is the key's lower edge (lighter on plain keys, 16% black on the orange key); the 1px line and the tight soft drop seat it on the grey.
- **Key pressed** (`translateY(2px)`, bottom edge 1px, drop shortened to `0 3px 8px -6px`): the key sinks; the transition is 90ms ease-out.
- **Display panel** (`inset 0 0 0 1px #000, inset 0 2px 10px rgba(255,255,255,0.04)`): recessed black glass with a faint top highlight.
- **Product screenshot** (`0 30px 60px -30px rgba(0,0,0,0.45), 0 0 0 1px rgba(0,0,0,0.08)`): the only long shadow; it lifts window screenshots off the backdrop.
- **App key (SwiftUI)**: a 16% black lower layer under the cap (3px exposed at rest, 1px pressed), 1px and 6 to 8px blurred shadows, a 2pt downward offset when pressed, 45% opacity when disabled.

### Named Rules
**The Sinks When Pressed Rule.** Every key goes down 2px on press and its lower edge flattens. A control that doesn't move is not a key.

**The No Atmosphere Rule.** No gradient, blur or glow. If a surface needs emphasis, make it a black display panel or an orange key.

## Shapes

Rounded squares, continuously curved in the app (`.continuous`). Radius scales with the object: the larger the key, the rounder.

- **Key and hour key** 16px (app default 14pt, session keys up to 16): the signature shape; hour keys are square (1:1).
- **Display panel** 18px; **command and prompt blocks** 18px and 16px.
- **Card** 14 to 16px with a 1px hairline in the app; **text field** 10px with a 1px hairline.
- **Copy key** 12px; **selected list row** 8px; **kbd and inline code** 6px; **boxed name tag** 5px with a 1px Ink border.
- **Dots** are circles: 7px legend and key indicator dots (solid Ink = strength, Ink ring = practice, Hairline = mobility), 9px orange annotation dots with a 1px Ink ring, pain badges as discs with a 1.5px Ink ring. Screenshots have 12px corners.
- **Lines:** 1px Hairline rules separate rows; 1px Ink leader lines connect captions to parts; a 1.5px Ink outline marks the plate-diagram banner in the app.

## Components

### Buttons (keys)
Rounded-square hardware keys. The **Signal key** is the one primary action per screen: Signal Orange, Ink 500 label (21px, 16px 28px 18px padding on the site; 17pt and up in the app, minimum height 44), 16px radius, lower edge, 2px sink. The **Plain key** is a Key Cap face with Ink label for everything else; the **Ink key** is Ink with Display Text for a dark key. Hover has no color change; the press is the feedback. Focus is a 2px Signal outline, 3px offset. Disabled is 45% opacity (app). The site's small **copy key** pairs with a command block (Signal, 12px radius, 11px 18px 13px, 500 15px).

### Hour keys (signature component)
Eight 1:1 rounded-square keys, 9 to 4, like an OP-1 key row. Tabular 34px light hour numeral centered, a tiny uppercase am/pm at the bottom, and a 7px kind dot at the top (solid, ringed, or Hairline). Pressing one sets `aria-pressed` and turns it fully Signal Orange, and the display panel below shows that slot's real default session. 28px numeral under 760px.

### Display panel
A black 18px panel for what you read at a distance: a 64px 200-weight time, the session title at 28px light, an orange counter before each numbered move, hairline-dark rules between moves, a caps meta line with the kind in orange. In the app it holds the move, rep and weight readouts and the timer ring (Display Rule track, round-capped tinted arc, 0.25s linear). Padding 24pt in the app, 26 to 30px on the site.

### Cards and fields
Key Cap fill with a 1px Hairline stroke, 16px radius (14 for a compact banner, 10 for text fields), 20px padding. Used for grouped content and inputs in the app; the site avoids card grids and uses rules and spec rows instead.

### Spec sheet and steps
Two-column rows with a 170px soft caps label and a 17px value over a 1px Hairline top rule; quick-start steps are 56px numerals in weight 200 beside 20px text over the same rule.

### Annotation (callout)
A 13%-wide Label Caps caption in Soft Ink, a 1px Ink leader on a 3px Studio Grey underlay (so it reads over the screenshot), ending in a 9px Signal dot with an Ink ring.

### Name tag
A 15px boxed "for mac" beside the name: 1px Ink border, 5px radius, raised 14px (9px on mobile).

### Navigation
A plain bar of 15px links, Soft Ink at rest, Ink on hover, 18px 32px padding, no underline. In the app, the menu bar popover and dashboard use lowercase titles and key-style tabs; the selected library row is an Ink fill with Display Text (8px radius), hover is Hairline at 55%.

### Pain badge and body map (app)
A disc with the level numeral, bold at 65% of its diameter, on Pain Yellow, Pain Amber or Pain Red with a 1.5px Ink ring; each marked spot has a small pill key (10px radius, 30px high, key-cap face, 2pt lower edge). Muscle regions outline in Hairline, 55% Ink when marked, Ink on hover.

## Do's and Don'ts

### Do:
- **Do** write headlines and body in lowercase, light (300) Albert Sans, first person, plain statements.
- **Do** use Signal Orange (#ff5a00) only for the primary key, a lit or pressed key, orange dots, display accents, focus and selection, with Ink (#141414) text on it.
- **Do** build every pressable thing as a key: rounded-square, lower edge, 2px sink on a 90ms ease-out press.
- **Do** put numbers you must read from across the room on a Display Black (#0d0d0d) panel at 18px radius, in tabular light numerals.
- **Do** annotate with 12px Label Caps captions in Soft Ink and 1px hairline leaders ending in a 9px orange dot.
- **Do** separate content with 1px Hairline (#c6c6c1) rules and generous space (120px between site sections).
- **Do** keep a numeral on every pain badge and an adjustable row per body area and side for VoiceOver.
- **Do** honor `prefers-reduced-motion`: the bell's entrance and key transitions switch off.

### Don't:
- **Don't** use dark gradients, feature-card grids, glass, glows or colored shadows; this is not a startup landing page.
- **Don't** add a second accent color. Yellow, amber and red exist only for pain levels and never for decoration.
- **Don't** put white text on Signal Orange.
- **Don't** use gym-bro intensity (all-caps shouting, bold slabs, flames) or a clinical physio look (teal, stock figures).
- **Don't** convey pain level by color alone.
- **Don't** invent testimonials, counts or ratings; the site has none.

### Not canonized
Defects the build carries that future surfaces must not inherit: the app's plate-banner label uses an SF Symbol glyph (`slider.horizontal.3`, `hand.raised.fill`) as an icon; the site's uppercase annotation lines act as small captions beside parts, which is valid only where they name a part (a decorative eyebrow above a heading is not part of this system); `Theme.capsFont` and the Mono code face are the only non-light faces and are not a license for a second display face.
