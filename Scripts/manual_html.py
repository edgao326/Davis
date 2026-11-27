#!/usr/bin/env python3
"""Convert docs/manual/operation-manual.md to print-ready HTML (stdlib only, the subset the manual uses)."""
import html
import re
import sys
from pathlib import Path

CSS = """
@page { size: A4; margin: 18mm 16mm 18mm 16mm; }
body { font: 10.5pt/1.5 -apple-system, "Helvetica Neue", Helvetica, sans-serif; color: #1d1d1f; }
h1 { font-size: 26pt; margin: 0 0 4pt; letter-spacing: -0.3pt; }
h2 { font-size: 17pt; margin: 22pt 0 8pt; padding-bottom: 4pt; border-bottom: 1px solid #d2d2d7;
     break-before: page; }
h2:first-of-type { break-before: auto; }
h3 { font-size: 12.5pt; margin: 16pt 0 6pt; }
p, li { margin: 4pt 0; }
ul, ol { padding-left: 18pt; }
code { font: 9.5pt "SF Mono", Menlo, monospace; background: #f2f2f5; padding: 0 3pt; border-radius: 3pt; }
pre { background: #f5f5f7; padding: 8pt 10pt; border-radius: 6pt; break-inside: avoid; }
pre code { background: none; padding: 0; }
table { border-collapse: collapse; width: 100%; margin: 8pt 0; font-size: 9.5pt; break-inside: avoid; }
th, td { text-align: left; vertical-align: top; padding: 4pt 6pt; border-bottom: 1px solid #e5e5ea; }
th { background: #f5f5f7; font-weight: 600; }
figure { margin: 10pt 0; text-align: center; break-inside: avoid; }
figure img { max-width: 100%; max-height: 105mm; border: 1px solid #d2d2d7; border-radius: 6pt; }
figcaption { font-size: 9pt; color: #6e6e73; margin-top: 3pt; }
hr { display: none; }
.subtitle { color: #6e6e73; font-size: 12pt; margin-bottom: 14pt; }
"""


def inline(text: str) -> str:
    parts = re.split(r"(`[^`]+`)", text)
    out = []
    for part in parts:
        if part.startswith("`") and part.endswith("`") and len(part) > 1:
            out.append("<code>" + html.escape(part[1:-1]) + "</code>")
            continue
        s = html.escape(part, quote=False).replace("\\\\", "\\")
        s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
        s = re.sub(r"(?<![\w*])\*(?!\s)(.+?)\*(?!\w)", r"<em>\1</em>", s)
        s = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', s)
        out.append(s)
    return "".join(out)


def cells(row: str) -> list[str]:
    return [c.strip() for c in row.strip().strip("|").split("|")]


def convert(md: str) -> str:
    lines = md.splitlines()
    out: list[str] = []
    i = 0
    title_seen = False
    while i < len(lines):
        line = lines[i]
        if line.startswith("```"):
            i += 1
            code = []
            while i < len(lines) and not lines[i].startswith("```"):
                code.append(lines[i])
                i += 1
            out.append("<pre><code>" + html.escape("\n".join(code)) + "</code></pre>")
            i += 1
            continue
        m = re.match(r"(#{1,3}) (.*)", line)
        if m:
            level = len(m.group(1))
            out.append(f"<h{level}>{inline(m.group(2))}</h{level}>")
            if level == 1 and not title_seen:
                title_seen = True
                i += 1
                while i < len(lines) and not lines[i].strip():
                    i += 1
                if i < len(lines):
                    out.append(f'<p class="subtitle">{inline(lines[i])}</p>')
            i += 1
            continue
        img = re.match(r"!\[([^\]]*)\]\(([^)]+)\)$", line.strip())
        if img:
            alt = html.escape(img.group(1))
            out.append(f'<figure><img src="{img.group(2)}" alt="{alt}"><figcaption>{alt}</figcaption></figure>')
            i += 1
            continue
        if line.startswith("|"):
            rows = []
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(lines[i])
                i += 1
            head, body = cells(rows[0]), [cells(r) for r in rows[2:]]
            t = ["<table><thead><tr>"] + [f"<th>{inline(c)}</th>" for c in head] + ["</tr></thead><tbody>"]
            for r in body:
                t += ["<tr>"] + [f"<td>{inline(c)}</td>" for c in r] + ["</tr>"]
            out.append("".join(t) + "</tbody></table>")
            continue
        lm = re.match(r"(\s*)(- |\d+\. )", line)
        if lm:
            tag = "ul" if lm.group(2) == "- " else "ol"
            items: list[str] = []
            while i < len(lines) and lines[i].strip():
                cur = lines[i]
                im = re.match(r"(\s*)(- |\d+\. )(.*)", cur)
                if im and len(im.group(1)) == len(lm.group(1)):
                    items.append(im.group(3))
                elif im:
                    items[-1] += "\n- " + im.group(3)
                else:
                    items[-1] += " " + cur.strip()
                i += 1
            rendered = []
            for it in items:
                head, *subs = it.split("\n- ")
                sub = "".join(f"<li>{inline(s)}</li>" for s in subs)
                rendered.append(f"<li>{inline(head)}" + (f"<ul>{sub}</ul>" if sub else "") + "</li>")
            out.append(f"<{tag}>" + "".join(rendered) + f"</{tag}>")
            continue
        if line.strip() == "---":
            out.append("<hr>")
            i += 1
            continue
        if not line.strip():
            i += 1
            continue
        para = []
        while i < len(lines) and lines[i].strip() and not re.match(r"(#|\||```|!\[|\s*- |\d+\. )", lines[i]):
            para.append(lines[i].strip())
            i += 1
        out.append("<p>" + inline(" ".join(para)) + "</p>")
    return "\n".join(out)


def main() -> None:
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    body = convert(src.read_text(encoding="utf-8"))
    dst.write_text(
        f'<!doctype html><html><head><meta charset="utf-8"><title>Davis Operation Manual</title>'
        f"<style>{CSS}</style></head><body>{body}</body></html>",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
