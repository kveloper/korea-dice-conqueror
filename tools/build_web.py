"""Build an offline, self-contained web release using only Python's standard library."""
import base64
import json
import re
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'tools' / 'web_src'
BUILD = ROOT / 'build'
OUT = BUILD / 'korea-dice-conqueror'
MIME = {'png': 'image/png', 'svg': 'image/svg+xml', 'ttf': 'font/ttf', 'wav': 'audio/wav'}


def embed(match):
    name = match[1]
    ext = name.rsplit('.', 1)[1]
    if ext in MIME:
        encoded = base64.b64encode((ROOT / name).read_bytes()).decode()
        return f'data:{MIME[ext]};base64,{encoded}'
    if ext == 'json':
        data = json.loads((ROOT / name).read_text(encoding='utf-8'))
        return json.dumps(data, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
    return (SOURCE / name).read_text(encoding='utf-8')


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    template = (SOURCE / 'index.html').read_text(encoding='utf-8')
    page = re.sub(r'@@([\w.]+)@@', embed, template)
    output = OUT / 'index.html'
    output.write_text(page, encoding='utf-8', newline='\n')
    # The offline archive stays outside the Pages artifact.
    with ZipFile(BUILD / 'KoreaDice-Web.zip', 'w', ZIP_DEFLATED) as archive:
        archive.write(output, output.name)
    print(f'{output}: {output.stat().st_size:,} bytes')
