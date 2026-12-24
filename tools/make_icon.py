"""앱 아이콘 1024px 만들기 — ecom 표식(SVG)을 흰색으로, 바탕은 ecom 초록(#005034) 꽉 채움.

iOS 앱 아이콘은 투명 부분이 없어야 한다(둥근 모서리는 iOS 가 깎는다).
쓰는 법: python -I -X utf8 tools/make_icon.py <economic-site 의 ecom-mark.svg 경로>
Mac: python3 -m venv .venv && .venv/bin/pip install pillow (처음 한 번), 그다음 .venv/bin/python -I -X utf8 tools/make_icon.py <경로>
"""
import pathlib
import subprocess
import sys
import tempfile

if sys.platform == "darwin":
    # Mac: 깔려 있는 크롬, 없으면 엣지
    _MAC = ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"]
    EDGE = next((p for p in _MAC if pathlib.Path(p).exists()), None) or sys.exit("Google Chrome 이나 Microsoft Edge 를 설치해 주세요")
else:
    EDGE = r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"
ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "App" / "Assets.xcassets" / "AppIcon.appiconset" / "icon-1024.png"

svg = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
html = f"""<!doctype html><html><head><meta charset="utf-8"><style>
html,body{{margin:0;width:1024px;height:1024px;background:#005034;overflow:hidden}}
.m{{position:absolute;left:50%;top:48%;height:47%;transform:translate(-50%,-50%);color:#fff}}
.m svg{{height:100%;width:auto;display:block}}
</style></head><body><div class="m">{svg}</div></body></html>"""

with tempfile.TemporaryDirectory() as tmp:
    page = pathlib.Path(tmp) / "icon.html"
    page.write_text(html, encoding="utf-8")
    shot = pathlib.Path(tmp) / "shot.png"
    subprocess.run([EDGE, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=1", "--window-size=1024,1024",
                    f"--screenshot={shot}", page.as_uri()], check=True, timeout=60)
    from PIL import Image
    im = Image.open(shot).convert("RGB")
    assert im.size == (1024, 1024), im.size
    im.save(OUT)
print(OUT)
