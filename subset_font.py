import sys, io, base64
from fontTools.ttLib import TTCollection, TTFont
from fontTools.subset import Subsetter, Options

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
    src_file = sys.argv[1]
    font_file = sys.argv[2]
    font_name = sys.argv[3]
    with open(src_file, 'r', encoding='utf-8', errors='replace') as f:
        code = f.read()
    unicodes = [ord(c) for c in set(code)]
    if font_file.lower().endswith('.ttc'):
        font = find_font_in_ttc(font_file, font_name)
        if font is None:
            sys.stderr.write(f"Font '{font_name}' not found in TTC\n")
            sys.exit(1)
    else:
        font = TTFont(font_file)
    opts = Options()
    opts.drop_tables += ['DSIG', 'hdmx', 'LTSH', 'PCLT', 'VDMX']
    opts.hinting = False
    opts.gasp = False
    opts.legacy_cmap = False
    opts.symbol_cmap = False
    opts.layout_features = ['*']
    opts.name_IDs = ['*']
    subsetter = Subsetter(options=opts)
    subsetter.populate(unicodes=unicodes)
    subsetter.subset(font)
    buf = io.BytesIO()
    font.save(buf)
    buf.seek(0)
    sys.stdout.write(base64.b64encode(buf.read()).decode('ascii'))

if __name__ == '__main__':
    main()
