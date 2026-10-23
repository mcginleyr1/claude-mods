"""Render truecolor ANSI terminal output as an SVG of glyph outlines, so it shows the same anywhere, no fonts needed.

usage: render.py REGULAR.ttf BOLD.ttf [FALLBACK.ttf|.ttc ...] < output.ans > output.svg
"""
import re
import sys
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

SGR = re.compile(r"\x1b\[([0-9;]*)m")
CANVAS, INK = "#282c34", "#abb2bf"
DIM = ' opacity="0.55"'
SIZE_PX = 14


def apply_sgr(style, codes):
    if not codes:
        return style
    head, rest = codes[0], codes[1:]
    if head == 0:
        return apply_sgr({}, rest)
    if head in (1, 2):
        return apply_sgr({**style, "bold" if head == 1 else "dim": True}, rest)
    if head in (38, 48) and rest[:1] == [2]:
        r, g, b = rest[1:4]
        return apply_sgr({**style, "fg" if head == 38 else "bg": f"#{r:02x}{g:02x}{b:02x}"}, rest[4:])
    return apply_sgr(style, rest)


def parse(text):
    """Rows of (char, style) cells."""
    parts = SGR.split(text)
    styles = [{}]
    for params in parts[1::2]:
        styles.append(apply_sgr(styles[-1], [int(c) for c in params.split(";") if c] or [0]))
    cells = [(ch, style) for chunk, style in zip(parts[::2], styles) for ch in chunk]
    rows = [[]]
    for cell in cells:
        if cell[0] == "\n":
            rows.append([])
        else:
            rows[-1].append(cell)
    return rows[:-1] if not rows[-1] else rows


def runs(row, key):
    """Consecutive cells sharing key(style), as (start column, length, value)."""
    out = []
    for col, (_, style) in enumerate(row):
        value = key(style)
        if out and out[-1][2] == value and out[-1][0] + out[-1][1] == col:
            out[-1] = (out[-1][0], out[-1][1] + 1, value)
        else:
            out.append((col, 1, value))
    return [r for r in out if r[2] is not None]


def outline(fonts, char, cw, upem):
    """The first font's outline of char, scaled to the first font's units and centred in a cell."""
    for font in fonts:
        name = font.getBestCmap().get(ord(char))
        if name is not None:
            r = upem / font["head"].unitsPerEm
            glyphs = font.getGlyphSet()
            pen = SVGPathPen(glyphs)
            glyphs[name].draw(TransformPen(pen, (r, 0, 0, -r, (cw - font["hmtx"][name][0] * r) / 2, 0)))
            return pen.getCommands()
    return None


def render(text, regular, bold, fallbacks):
    extra = [TTFont(path, fontNumber=0) for path in fallbacks]
    fonts = {False: [TTFont(regular), *extra], True: [TTFont(bold), *extra]}
    hhea, upem = fonts[False][0]["hhea"], fonts[False][0]["head"].unitsPerEm
    cw = fonts[False][0]["hmtx"]["space"][0]
    ch = hhea.ascent - hhea.descent + hhea.lineGap
    pad = cw
    rows = parse(text)
    width = max(len(r) for r in rows) * cw + 2 * pad
    height = len(rows) * ch + 2 * pad

    used = sorted({(c, bool(s.get("bold"))) for row in rows for c, s in row if not c.isspace() and c != "⠀"})
    paths = {key: outline(fonts[key[1]], key[0], cw, upem) for key in used}
    missing = [c for (c, _), d in paths.items() if d is None]
    if missing:
        print(f"no glyph for: {' '.join(sorted(set(missing)))}", file=sys.stderr)
    ids = {key: f"g{i}" for i, key in enumerate(k for k in used if paths[k])}

    defs = [f'<path id="{ids[k]}" d="{paths[k]}"/>' for k in ids]
    rects = [
        f'<rect x="{pad + col * cw}" y="{pad + y * ch}" width="{n * cw}" height="{ch}" fill="{bg}"/>'
        for y, row in enumerate(rows)
        for col, n, bg in runs(row, lambda s: s.get("bg"))
    ]
    glyphs = [
        f'<use href="#{ids[(c, bool(s.get("bold")))]}" x="{pad + col * cw}" y="{pad + y * ch + hhea.ascent}"'
        f' fill="{s.get("fg", INK)}"{DIM if s.get("dim") else ""}/>'
        for y, row in enumerate(rows)
        for col, (c, s) in enumerate(row)
        if (c, bool(s.get("bold"))) in ids
    ]
    scale = SIZE_PX / upem
    return "\n".join([
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}"'
        f' width="{round(width * scale)}" height="{round(height * scale)}">',
        f"<defs>{''.join(defs)}</defs>",
        f'<rect width="{width}" height="{height}" rx="{cw}" fill="{CANVAS}"/>',
        *rects,
        *glyphs,
        "</svg>",
    ])


if __name__ == "__main__":
    print(render(sys.stdin.read(), sys.argv[1], sys.argv[2], sys.argv[3:]))
