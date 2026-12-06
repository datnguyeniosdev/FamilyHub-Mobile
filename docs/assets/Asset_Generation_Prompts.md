# Asset generation prompts

## Master prompt (shared by every illustration; do not rewrite per asset)
"Create a premium Family Hug Modern Care illustration of [SUBJECT]. Soft matte ceramic and subtle clay-inspired 2.5D forms, warm ivory and sage green color palette, restrained teal accents, consistent upper-left soft lighting, gentle ambient shadows, rounded but refined geometry, friendly human-centered design, clean silhouette, minimal composition, carefully controlled visual hierarchy, suitable for an accessible family lifestyle mobile application. Isolated subject, generous transparent padding, no text, no letters, no logos, no interface elements, no glossy plastic, no metallic surfaces, no glassmorphism, no photorealism, no excessive decorative details."

## Subject briefs for the approval set
| Asset ID | [SUBJECT] | Screens | Output |
|---|---|---|---|
| ill.onboarding.connection | three small rounded figures of different ages linked by one soft heart-shaped ribbon | onboarding 1 | 1:1, transparent, 1024 px master |
| ill.family.empty | a small warm house with a heart-shaped window | family empty state | 1:1 |
| ill.onboarding.pairing | two phones facing each other with a soft QR-like pattern between them | pairing intro | 4:3 |
| ill.empty.notifications | a bell resting on a soft cushion | empty inbox | 1:1 |
| ill.offline | two soft shapes with a small gap between them and a faint signal arc | offline state | 1:1 |
| ill.routine.empty | a calendar page with a small heart | empty routines | 1:1 |

## Rules
Generate one asset at a time with the same style reference, then: remove background, clean alpha, remove artifacts and any text, normalise padding and scale, validate palette, optimise size. Record tool, date, prompt and licence per asset in `Asset_License_Inventory.md`. Functional and action icons are never generated as raster images.
