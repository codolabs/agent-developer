#!/usr/bin/env python3
"""Build a self-contained HTML preview of one UI component: before/after, each rendered at several viewport widths.

Each width is an <iframe srcdoc> of that width, so @media rules apply as on a real screen. Inputs are plain files the
caller writes: component markup fragments and the CSS rules they need. See SKILL.md.

  make-preview.py --title "Analytics filter row" --head head.html --css palette.css \
      --before before.html --before-css before.css --after after.html --after-css after.css --out preview.html
"""
import argparse
import html
import sys


def read(path):
    if not path:
        return ""
    with open(path, encoding="utf-8") as f:
        return f.read()


def frame(head, css, body_class, markup, width, height):
    doc = (
        '<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
        f"{head}<style>{css}\nbody{{margin:0;padding:12px}}</style></head>"
        f'<body class="{html.escape(body_class)}">{markup}</body></html>'
    )
    return f'<iframe width="{width}" height="{height}" srcdoc="{html.escape(doc, quote=True)}"></iframe>'


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--title", required=True)
    p.add_argument("--note", default="", help="one line shown under the title")
    p.add_argument("--head", help="file with <link>/<script> tags for the UI library (CDN, exact version)")
    p.add_argument("--css", help="CSS shared by both states (theme variables, unchanged rules)")
    p.add_argument("--before", help="markup of the component before the change (omit for a new component)")
    p.add_argument("--before-css", help="CSS rules only the before state needs")
    p.add_argument("--after", required=True, help="markup of the component after the change")
    p.add_argument("--after-css", help="CSS rules only the after state needs")
    p.add_argument("--body-class", default="light")
    p.add_argument("--widths", default="375,1280")
    p.add_argument("--height", type=int, default=104, help="frame height in px")
    p.add_argument("--out", required=True)
    a = p.parse_args()

    head, shared = read(a.head), read(a.css)
    widths = [int(w) for w in a.widths.split(",")]
    states = [("After", read(a.after), read(a.after_css))]
    if a.before:
        states.insert(0, ("Before", read(a.before), read(a.before_css)))

    sections = []
    for label, markup, css in states:
        figs = "".join(
            f"<figure>{frame(head, shared + chr(10) + css, a.body_class, markup, w, a.height)}"
            f"<figcaption>{w} px</figcaption></figure>"
            for w in widths
        )
        sections.append(f'<h2>{label}</h2><div class="sizes">{figs}</div>')

    title = html.escape(a.title)
    note = html.escape(a.note or "Static mock-up of one component: markup and CSS copied from the change, sample values.")
    page = f"""<!doctype html><html lang="en"><head><meta charset="utf-8"><title>{title}</title>
<style>body{{font:14px system-ui,sans-serif;margin:24px;background:#f4f5f7;color:#1b1c1f}}h1{{font-size:18px}}
h2{{font-size:15px;margin:24px 0 8px}}.sizes{{display:flex;flex-direction:column;gap:12px;align-items:flex-start}}
figure{{margin:0}}iframe{{border:1px solid #c7c9cf;border-radius:8px;background:#fff;display:block}}
figcaption,p{{color:#5d5f66;font-size:12px;margin-top:4px}}p{{font-size:14px;max-width:70ch}}</style></head><body>
<h1>{title}</h1><p>{note}</p>
{''.join(sections)}
</body></html>"""
    with open(a.out, "w", encoding="utf-8") as f:
        f.write(page)
    print(f"{a.out}: {len(page)} bytes, {len(states)} state(s) x {len(widths)} width(s)")


if __name__ == "__main__":
    sys.exit(main())
