from pathlib import Path
import html, re

ASSETS = Path(r"D:\Projects\NOVA\docs\lab_report_assets")
HTML_DIR = ASSETS / "html"

def esc(s):
    return html.escape(s, quote=False)

def terminal_page(path, title, subtitle, text, is_error=False):
    rows = []
    for line in text.splitlines():
        e = esc(line)
        cls = ""
        if line.strip().startswith("PS>"):
            cls = "cmd"
        elif re.search(r"\b(403|ERROR|failed|Error|error|not found|Could not|No matching)\b", line):
            cls = "err"
        elif re.search(r"\b(200|Healthy|healthy|Built|DONE|CACHED|Running|Started|Up |Removed|Stopped|Created)\b", line):
            cls = "ok"
        rows.append(f'<div class="tline {cls}">{e or "&nbsp;"}</div>')
    body = "\n".join(rows)
    accent = "#c0392b" if is_error else "#1f4e79"
    doc = f'''<!doctype html><html><head><meta charset="utf-8"><title>{esc(title)}</title>
<style>
*{{box-sizing:border-box}}
body{{margin:0;background:#ffffff;width:1100px;font-family:Consolas,"Courier New",monospace}}
.window{{width:1100px;border:1px solid #1c2733;border-radius:8px;overflow:hidden;background:#0c1117}}
.bar{{height:42px;background:#161e27;border-bottom:1px solid #2b3947;display:flex;align-items:center;padding:0 14px;font-family:Arial,sans-serif;font-size:14px;color:#c9d6e3}}
.dots{{display:flex;gap:7px;margin-right:14px}} .dot{{width:11px;height:11px;border-radius:50%}}
.r{{background:#ff5f57}} .y{{background:#febc2e}} .g{{background:#28c840}}
.title{{font-weight:bold;color:{accent}}} .sub{{color:#7f93a8;margin-left:10px;font-weight:normal}}
.body{{padding:16px 20px 18px 20px;font-size:14px;line-height:22px;color:#cfd8e3;white-space:normal;overflow:hidden}}
.tline{{min-height:22px;white-space:pre}}
.cmd{{color:#7ee787;font-weight:bold}}
.err{{color:#ff7b72}}
.ok{{color:#7ee787}}
</style></head><body><div class="window"><div class="bar"><div class="dots"><span class="dot r"></span><span class="dot y"></span><span class="dot g"></span></div><span class="title">{esc(title)}</span><span class="sub">{esc(subtitle)}</span></div><div class="body">{body}</div></div></body></html>'''
    (HTML_DIR / path).write_text(doc, encoding="utf-8")

for name, sub in [
    ("shot21_before.txt", "record before docker compose down"),
    ("shot22_down.txt", "docker compose down (no -v)"),
    ("shot23_after.txt", "same record after up (persistence proof)"),
    ("shot24_start_order.txt", "restart showing dependency order"),
    ("shot26_cleanup.txt", "cleanup with down -v and volume check"),
]:
    terminal_page(name.replace('.txt','.html'), 'Windows PowerShell', sub, (ASSETS/name).read_text(encoding='utf-8-sig'))

print('ok')
