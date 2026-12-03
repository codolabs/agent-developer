---
name: component-preview
description: Make a self-contained HTML preview of ONE changed UI component (before/after, at phone and desktop width) for review. Use after a visual UI change, when asked for a preview/mock-up of a component, or when the issue-agent prompt asks for a preview file.
---

# Component preview

Output: one static HTML file the owner opens locally. It shows **only the component that changed** (e.g. one button
row, one card), never the whole page or app shell. Each state is rendered at 375 px and 1280 px, each width in its own
`<iframe srcdoc>` so `@media` rules apply like on a real screen. It is a mock-up for judging layout, not a test of the code.

## Steps

Work in a scratch dir (`~/scratch/<repo>/preview/`), never in the repo. Write these files, then run the generator.

1. `after.html`: the component's markup **after** your change, as the browser would see it: the JSX/template output with
   real class names, sample values filled in (e.g. `01/11 – 28/11/2026`), conditional classes resolved to one
   representative state (e.g. first option selected). No framework code, no `onClick`, no scripts.
2. `before.html`: the same component on the default branch (`git show origin/<default>:<file>`). Skip for a brand-new
   component.
3. `head.html`: the UI library from a CDN at the **exact installed version** (read `node_modules/<lib>/package.json`),
   e.g. `<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/beercss@5.0.3/dist/cdn/beer.min.css">`.
   Check the URL returns 200 (`curl -sI`).
4. CSS, only what the component needs:
   - `shared.css`: theme variables (e.g. the `:root, body.light { ... }` palette block) and unchanged rules that apply.
   - `before.css` / `after.css`: the component's rules from the project stylesheet in each state (copy the rules
     verbatim, with their `@media` wrappers).
5. Run:

```sh
python3 <this skill's folder>/make-preview.py \
  --title "<repo> #<issue>: <component>" --head head.html --css shared.css \
  --before before.html --before-css before.css --after after.html --after-css after.css \
  --out <output path>
```

Options: `--widths 375,1280` (default), `--height 104` (frame px; raise for taller components), `--body-class light`,
`--note "<one line>"`.

## Rules

- Sample data only: never real user data, tokens or API responses.
- Smallest scope: the changed component and nothing around it. If two separate components changed, make one preview per
  component (two files) or pass both fragments in one markup file stacked, nothing else.
- Don't commit the preview or its input files.
- In issue-agent runs the output path is given in the prompt; the runner publishes it (secret gist) and links it in the PR.
- Open locally: `open <file>` (macOS) / `xdg-open <file>`. Needs internet for the CDN stylesheet and icon font.
