import sys, io, base64
from fontTools.ttLib import TTCollection, TTFont
from fontTools.subset import Subsetter, Options

SPLIT_MARKER = '|||FONT_SPLIT|||'


def find_font_in_ttc(ttc_path, font_name):
    ttc = TTCollection(ttc_path)
    for font in ttc:
        for record in font['name'].names:
            if record.nameID in (1, 6):
                try:
                    if record.toUnicode() == font_name:
                        return font
                except Exception:
                    continue
    return None


def main():
    if len(sys.argv) < 6 or (len(sys.argv) - 2) % 2 != 1:
        sys.stderr.write(
            "Usage: subset_font.py <src_file> <font_file1> <font_name1> "
            "[<font_file2> <font_name2> ...] <output_file>\n"
        )
        sys.exit(1)

    src_file = sys.argv[1]
    output_file = sys.argv[-1]
    font_pairs = []
    for i in range(2, len(sys.argv) - 1, 2):
        font_pairs.append((sys.argv[i], sys.argv[i + 1]))

    with open(src_file, 'r', encoding='utf-8-sig', errors='replace') as f:
        code = f.read()

    all_chars = set(code)
    uncovered = {ord(c) for c in all_chars}

    results = []

    for idx, (font_file, font_name) in enumerate(font_pairs):
        if not uncovered:
            sys.stderr.write(
                "All characters covered, skipping remaining fonts.\n"
            )
            break

        if font_file.lower().endswith('.ttc'):
            font = find_font_in_ttc(font_file, font_name)
            if font is None:
                sys.stderr.write(
                    f"Font '{font_name}' not found in TTC '{font_file}'\n"
                )
                continue
        else:
            font = TTFont(font_file)

        cmap = font.getBestCmap()
        font_codepoints = set(cmap.keys()) if cmap else set()
        coverable = uncovered & font_codepoints

        if not coverable:
            sys.stderr.write(
                f"Font [{idx}] '{font_name}' covers no additional characters, skipping.\n"
            )
            continue

        opts = Options()
        opts.drop_tables += ['DSIG', 'hdmx', 'LTSH', 'PCLT', 'VDMX']
        opts.hinting = False
        opts.gasp = False
        opts.legacy_cmap = False
        opts.symbol_cmap = False
        opts.layout_features = ['*']
        opts.name_IDs = ['*']
        subsetter = Subsetter(options=opts)
        subsetter.populate(unicodes=sorted(coverable))
        subsetter.subset(font)
        buf = io.BytesIO()
        font.save(buf)
        buf.seek(0)
        results.append(base64.b64encode(buf.read()).decode('ascii'))

        uncovered -= coverable
        sys.stderr.write(
            f"Font [{idx}] '{font_name}': covered {len(coverable)} chars, "
            f"{len(uncovered)} remaining\n"
        )

    if uncovered:
        uncovered_chars = [chr(c) for c in sorted(uncovered)]
        sample = ''.join(uncovered_chars[:20])
        if len(uncovered_chars) > 20:
            sample += '...'
        sys.stderr.write(
            f"Warning: {len(uncovered)} characters not covered by any font. "
            f"Sample: {sample}\n"
        )

    with open(output_file, 'w', encoding='utf-8') as f:
        f.write(SPLIT_MARKER.join(results))


if __name__ == '__main__':
    main()
