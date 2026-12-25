"""Writes the small PDFs used by the tests into test/fixtures."""
from pathlib import Path

OUT = Path(__file__).parent.parent / "test" / "fixtures"
TITLES = ["The Old Lighthouse", "A Letter Arrives", "Across the Water", "Home Again"]
BODY = ("Mr. Hale climbed the narrow stairs slowly. The lamp had gone out, and "
        "the sea was loud. \"Who is there?\" he asked. Nobody answered him, but "
        "the door moved. He paid 3.50 for the oil and waited for the morn-|ing. "
        "It was a long night. ").split(" ")


def wrap(words, width=62):
    lines, line = [], ""
    for w in words:
        if "|" in w:  # a word hyphenated at the end of a line
            a, b = w.split("|")
            lines.append(f"{line} {a}".strip()); line = b
        elif len(line) + len(w) + 1 > width:
            lines.append(line); line = w
        else:
            line = f"{line} {w}".strip()
    return lines + ([line] if line else [])


def esc(s):
    return s.replace("\\", r"\\").replace("(", r"\(").replace(")", r"\)")


def book(name, front, outline=False, links=False, contents=True, scan=False):
    """front = pages before printed page 1. Each chapter has 3 pages."""
    pages, starts = [], []
    toc = 2
    for i in range(front):
        if i == 0:
            pages.append([(24, 150, 600, "The Lighthouse Book")])
        elif i == toc and contents:
            rows = [(20, 72, 720, "Contents")]
            for c, t in enumerate(TITLES):
                dots = "." * (40 - len(t))
                rows.append((12, 72, 670 - 24 * c, f"{t} {dots} {c * 3 + 1}"))
            pages.append(rows)
        else:
            pages.append([(12, 72, 700, "This page is part of the introduction.")])
    n = 0
    for t in TITLES:
        starts.append(len(pages))
        for k in range(3):
            n += 1
            rows = [(9, 72, 770, "The Lighthouse Book"), (9, 300, 30, str(n))]
            y = 720
            if k == 0:
                rows.append((22, 72, y, t)); y -= 50
            shift = (n - 1) * 7  # so that pages do not end with the same lines
            for line in wrap(BODY[shift:] + BODY + BODY[:shift]):
                rows.append((12, 72, y, line)); y -= 16
            pages.append(rows)
    if scan:
        pages = [[] for _ in range(5)]
    objs = [None, None, b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>"]
    first = len(objs) + 1
    for i, rows in enumerate(pages):
        s = "".join(f"BT /F1 {z} Tf {x} {y} Td ({esc(t)}) Tj ET\n" for z, x, y, t in rows)
        if scan:
            s = "0.7 g 100 200 400 400 re f\n"
        annots = ""
        if links and i == toc:
            annots = "/Annots [" + " ".join(
                f"<< /Type /Annot /Subtype /Link /Rect [72 {666-24*c} 400 {682-24*c}] "
                f"/Border [0 0 0] /Dest [{first + 2*p} 0 R /Fit] >>"
                for c, p in enumerate(starts)) + "]"
        objs.append(f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 800] "
                    f"/Resources << /Font << /F1 3 0 R >> >> {annots} "
                    f"/Contents {first + 2*i + 1} 0 R >>".encode())
        objs.append(f"<< /Length {len(s)} >>\nstream\n{s}endstream".encode())
    root = "/Type /Catalog /Pages 2 0 R"
    if outline:
        o = len(objs) + 1
        root += f" /Outlines {o} 0 R"
        k = len(TITLES)
        objs.append(f"<< /Type /Outlines /First {o+1} 0 R /Last {o+k} 0 R /Count {k} >>".encode())
        for c, t in enumerate(TITLES):
            link = (f"/Prev {o+c} 0 R " if c else "") + (f"/Next {o+c+2} 0 R" if c < k-1 else "")
            objs.append(f"<< /Title ({t}) /Parent {o} 0 R {link} "
                        f"/Dest [{first + 2*starts[c]} 0 R /Fit] >>".encode())
    objs[0] = f"<< {root} >>".encode()
    kids = " ".join(f"{first + 2*i} 0 R" for i in range(len(pages)))
    objs[1] = f"<< /Type /Pages /Kids [{kids}] /Count {len(pages)} >>".encode()
    data, offsets = b"%PDF-1.4\n", []
    for i, o in enumerate(objs, 1):
        offsets.append(len(data)); data += f"{i} 0 obj\n".encode() + o + b"\nendobj\n"
    x = len(data)
    data += f"xref\n0 {len(objs)+1}\n0000000000 65535 f \n".encode()
    data += b"".join(f"{o:010d} 00000 n \n".encode() for o in offsets)
    data += f"trailer << /Size {len(objs)+1} /Root 1 0 R >>\nstartxref\n{x}\n%%EOF\n".encode()
    (OUT / f"{name}.pdf").write_bytes(data)


OUT.mkdir(parents=True, exist_ok=True)
book("outline", 5, outline=True)
book("links", 5, links=True)
book("printed", 5)
book("no_contents", 5, contents=False)
book("scan", 0, scan=True)
