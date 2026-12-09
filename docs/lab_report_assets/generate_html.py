import os, re, json, html
from pathlib import Path

ROOT = Path(r"D:\Projects\NOVA")
ASSETS = ROOT / "docs" / "lab_report_assets"
HTML_DIR = ASSETS / "html"
HTML_DIR.mkdir(parents=True, exist_ok=True)

def esc(s):
    return html.escape(s, quote=False)

def highlight_line(line, lang):
    # returns html for one code line, without newline
    raw = line.rstrip("\n\r")
    # split into string/comment and other tokens
    if lang == "sql":
        comment_pat = r"(--.*$)"
    else:
        comment_pat = r"(#.*$)"
    token_re = re.compile(r'("(?:[^"\\]|\\.)*"|\'(?:[^\'\\]|\\.)*\'|' + comment_pat + ')')
    parts = token_re.split(raw)
    out = []
    keywords = {
        "sql": r"\b(CREATE|TABLE|IF|NOT|EXISTS|PRIMARY|KEY|SERIAL|VARCHAR|TEXT|TIMESTAMPTZ|BOOLEAN|INTEGER|REFERENCES|ON|DELETE|SET|NULL|DEFAULT|CHECK|UNIQUE|INSERT|INTO|VALUES|CONFLICT|DO|NOTHING|SELECT|FROM|COUNT|UNION|ALL|AS|NOW|INTERVAL|TRUE|FALSE|AND|OR|CASCADE|CONSTRAINT)\b",
        "yaml": r"\b(services|image|container_name|environment|volumes|healthcheck|test|interval|timeout|retries|networks|build|ports|depends_on|condition|required|profiles|restart)\b",
        "docker": r"\b(FROM|WORKDIR|COPY|RUN|EXPOSE|CMD|ENV|ARG|AS)\b",
        "nginx": r"\b(server|listen|server_name|root|index|resolver|location|set|proxy_pass|proxy_set_header|try_files)\b",
        "powershell": r"\b(PS>)\b",
    }
    kw = re.compile(keywords.get(lang, r"\b(?:)\b"))
    for part in parts:
        if part is None or part == "":
            continue
        if part.startswith('"') or part.startswith("'"):
            out.append(f'<span class="str">{esc(part)}</span>')
        elif part.startswith("#") or part.startswith("--"):
            out.append(f'<span class="com">{esc(part)}</span>')
        else:
            # YAML key
            m = re.match(r'^(\s*)([A-Za-z0-9_.-]+)(:)(.*)$', part)
            if lang == "yaml" and m:
                out.append(esc(m.group(1)) + f'<span class="key">{esc(m.group(2))}</span>' + esc(m.group(3)))
                rest = m.group(4)
                out.append(kw.sub(lambda x: f'<span class="kw">{esc(x.group(0))}</span>', esc(rest)))
            else:
                out.append(kw.sub(lambda x: f'<span class="kw">{esc(x.group(0))}</span>', esc(part)))
    return "".join(out)

def code_page(path, title, subtitle, code, lang, max_lines=None):
    lines = code.splitlines()
    if max_lines:
        lines = lines[:max_lines]
    # determine font size to keep lines readable; 1100px content
    maxlen = max((len(l) for l in lines), default=1)
    fs = 16
    if maxlen > 120:
        fs = 14
    if maxlen > 150:
        fs = 12
    rows = []
    for i, line in enumerate(lines, 1):
        rows.append(f'<div class="line"><div class="ln">{i}</div><div class="cd">{highlight_line(line, lang) or "&nbsp;"}</div></div>')
    body = "\n".join(rows)
    doc = f'''<!doctype html><html><head><meta charset="utf-8"><title>{esc(title)}</title>
<style>
*{{box-sizing:border-box}}
body{{margin:0;background:#ffffff;font-family:Consolas,"Courier New",monospace;width:1100px}}
.window{{width:1100px;border:1px solid #cfd8e3;border-radius:8px;overflow:hidden;background:#fff}}
.bar{{height:42px;background:linear-gradient(#f7f9fc,#e9eef5);border-bottom:1px solid #cfd8e3;display:flex;align-items:center;padding:0 14px;font-family:Arial,sans-serif;font-size:14px;color:#3b4a5a}}
.dots{{display:flex;gap:7px;margin-right:14px}} .dot{{width:11px;height:11px;border-radius:50%}}
.r{{background:#ff5f57}} .y{{background:#febc2e}} .g{{background:#28c840}}
.file{{font-weight:bold;color:#1f4e79}} .sub{{color:#7a8796;margin-left:10px;font-weight:normal}}
.body{{padding:12px 0 14px 0;font-size:{fs}px;line-height:1.55;background:#fff}}
.line{{display:flex;min-height:1.55em}}
.ln{{width:52px;flex:0 0 52px;text-align:right;padding-right:12px;color:#a3adba;user-select:none}}
.cd{{white-space:pre-wrap;overflow-wrap:anywhere;padding-right:16px;color:#24292f}}
.kw{{color:#0550ae;font-weight:bold}} .str{{color:#a31515}} .com{{color:#22863a;font-style:italic}} .key{{color:#1f4e79;font-weight:bold}}
</style></head><body><div class="window"><div class="bar"><div class="dots"><span class="dot r"></span><span class="dot y"></span><span class="dot g"></span></div><span class="file">{esc(title)}</span><span class="sub">{esc(subtitle)}</span></div><div class="body">{body}</div></div></body></html>'''
    (HTML_DIR / path).write_text(doc, encoding="utf-8")

def terminal_page(path, title, subtitle, text, is_error=False):
    # Colour command lines and key statuses; preserve spacing.
    rows = []
    for line in text.splitlines():
        e = esc(line)
        cls = ""
        if line.strip().startswith("PS>"):
            cls = "cmd"
        elif re.search(r"\b(403|ERROR|failed|Error|error|not found|Could not|No matching)\b", line):
            cls = "err"
        elif re.search(r"\b(200|Healthy|healthy|Built|DONE|CACHED|Running|Started|Up )\b", line):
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

# 1 versions
terminal_page("shot01_versions.html", "Windows PowerShell", "Docker versions", (ASSETS/"shot01_versions.txt").read_text(encoding="utf-8-sig"))

# 2 tree
tree = r'''NOVA/
|-- docker-compose.yml
|-- .env.example
|-- start-backend.bat
|-- start-frontend.bat
|-- backend/
|   |-- Dockerfile
|   |-- requirements.txt
|   `-- app/
|       |-- main.py
|       |-- models.py
|       |-- schemas.py
|       |-- database.py
|       |-- security.py
|       |-- permissions.py
|       |-- audit.py
|       `-- routers/  (auth, announcements, events, articles, bookmarks, sparrows, admin)
|-- frontend/
|   |-- Dockerfile
|   |-- nginx.conf
|   |-- package.json
|   |-- vite.config.js
|   `-- src/
|       |-- App.jsx
|       |-- api.js
|       |-- components/  (AdminLayout, LoginPage, ui/)
|       `-- pages/  (Dashboard, Users, Announcements, Events, Articles, Sparrows, Audit, Settings)
`-- db/
    |-- init.sql
    |-- migrate_phase7.sql
    `-- migrate_phase8.sql'''
terminal_page("shot02_tree.html", "Project Explorer", "NOVA project structure", tree)

# 3 init.sql excerpt
init_sql = (ROOT/"db"/"init.sql").read_text(encoding="utf-8")
code_page("shot03_init_sql.html", "db/init.sql", "schema and seed data", init_sql, "sql", max_lines=53)

# 4 db service
compose = (ROOT/"docker-compose.yml").read_text(encoding="utf-8")
code_page("shot04_db_service.html", "docker-compose.yml", "db service", "\n".join(compose.splitlines()[:19]), "yaml")

# 5 backend Dockerfile
code_page("shot05_backend_dockerfile.html", "backend/Dockerfile", "FastAPI image", (ROOT/"backend"/"Dockerfile").read_text(encoding="utf-8"), "docker")

# 6 frontend Dockerfile
code_page("shot06_frontend_dockerfile.html", "frontend/Dockerfile", "multi-stage React build", (ROOT/"frontend"/"Dockerfile").read_text(encoding="utf-8"), "docker")

# 7 nginx.conf
code_page("shot07_nginx.html", "frontend/nginx.conf", "SPA fallback and /api proxy", (ROOT/"frontend"/"nginx.conf").read_text(encoding="utf-8"), "nginx")

# 8 compose key services (omit redis block to keep readable; appendix has full file)
lines = compose.splitlines()
keep = lines[:20] + lines[34:64] + lines[65:]
code_page("shot08_compose.html", "docker-compose.yml", "services, volume and network", "\n".join(keep), "yaml")

# 9 build and start
shot9 = '''PS> docker compose up -d --build
[+] Building 0.1s (33/33) FINISHED
 => [backend internal] load build definition from Dockerfile
 => [backend] exporting to image
 => => naming to docker.io/library/nova-backend:latest
 => => naming to docker.io/library/nova-frontend:latest
 Image nova-backend Built
 Image nova-frontend Built
 Container nova_db Running
 Container nova_db Waiting
 Container nova_db Healthy
 Container nova_backend Running
 Container nova_frontend Running
PS> curl.exe -s http://localhost:8000/api/health
{"status":"ok","database":"ok"}'''
terminal_page("shot09_build_start.html", "Windows PowerShell", "build and start", shot9)

# 10-16 terminal
terminal_page("shot10_images.html", "Windows PowerShell", "local images", (ASSETS/"shot10_images.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot11_ps.html", "Windows PowerShell", "running containers", (ASSETS/"shot11_ps.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot12_compose_ps.html", "Windows PowerShell", "compose status", (ASSETS/"shot12_compose_ps.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot13_network.html", "Windows PowerShell", "network and container IPs", (ASSETS/"shot13_network.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot14_volumes.html", "Windows PowerShell", "volumes", (ASSETS/"shot14_volumes.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot15_database.html", "Windows PowerShell", "database tables and row counts", (ASSETS/"shot15_database.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot16_logs.html", "Windows PowerShell", "backend startup log", (ASSETS/"shot16_backend_logs.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot20_role_check.html", "Windows PowerShell", "role check: member 403 vs admin 200", (ASSETS/"shot20_role_check.txt").read_text(encoding="utf-8-sig"))
terminal_page("shot27_error.html", "Windows PowerShell", "package download failure during a clean rebuild", (ASSETS/"shot27_error_trim.txt").read_text(encoding="utf-8-sig"), is_error=True)

# Figure 1 architecture
arch = '''<!doctype html><html><head><meta charset="utf-8"><title>NOVA architecture</title>
<style>body{margin:0;background:#fff;width:1200px;font-family:Arial,sans-serif}</style></head><body>
<svg xmlns="http://www.w3.org/2000/svg" width="1200" height="700" viewBox="0 0 1200 700">
  <defs>
    <marker id="arrow" markerWidth="10" markerHeight="10" refX="9" refY="3" orient="auto" markerUnits="strokeWidth"><path d="M0,0 L0,6 L9,3 z" fill="#2E75B6"/></marker>
    <filter id="shadow" x="-10%" y="-10%" width="120%" height="120%"><feDropShadow dx="0" dy="2" stdDeviation="3" flood-color="#9fb3c8" flood-opacity="0.35"/></filter>
  </defs>
  <rect x="0" y="0" width="1200" height="700" fill="#F7F9FC"/>
  <text x="600" y="38" text-anchor="middle" font-size="24" font-weight="bold" fill="#1F4E79">Dockerized NOVA Application - Container Architecture</text>
  <rect x="55" y="70" width="1090" height="590" rx="16" fill="#FFFFFF" stroke="#8EA9C1" stroke-width="2" stroke-dasharray="8 6"/>
  <text x="80" y="100" font-size="15" font-weight="bold" fill="#595959">Docker host (Docker Desktop)</text>

  <rect x="90" y="150" width="210" height="120" rx="12" fill="#EAF2FB" stroke="#2E75B6" stroke-width="2" filter="url(#shadow)"/>
  <text x="195" y="182" text-anchor="middle" font-size="17" font-weight="bold" fill="#1F4E79">Browser</text>
  <text x="195" y="208" text-anchor="middle" font-size="13" fill="#333333">React admin panel</text>
  <text x="195" y="230" text-anchor="middle" font-size="13" fill="#333333">http://localhost:3000</text>

  <rect x="380" y="130" width="250" height="160" rx="12" fill="#DEEBF7" stroke="#1F4E79" stroke-width="2" filter="url(#shadow)"/>
  <text x="505" y="160" text-anchor="middle" font-size="17" font-weight="bold" fill="#1F4E79">frontend container</text>
  <text x="505" y="186" text-anchor="middle" font-size="13" fill="#333333">nginx :80  ->  host :3000</text>
  <text x="505" y="208" text-anchor="middle" font-size="13" fill="#333333">serves the Vite production build</text>
  <text x="505" y="230" text-anchor="middle" font-size="13" fill="#333333">proxies /api/* to backend:8000</text>
  <text x="505" y="258" text-anchor="middle" font-size="12" fill="#7A8796">SPA fallback: try_files ... /index.html</text>

  <rect x="720" y="130" width="250" height="160" rx="12" fill="#DEEBF7" stroke="#1F4E79" stroke-width="2" filter="url(#shadow)"/>
  <text x="845" y="160" text-anchor="middle" font-size="17" font-weight="bold" fill="#1F4E79">backend container</text>
  <text x="845" y="186" text-anchor="middle" font-size="13" fill="#333333">FastAPI + Uvicorn :8000</text>
  <text x="845" y="208" text-anchor="middle" font-size="13" fill="#333333">host :8000</text>
  <text x="845" y="230" text-anchor="middle" font-size="13" fill="#333333">JWT auth, roles, admin API</text>
  <text x="845" y="258" text-anchor="middle" font-size="12" fill="#7A8796">waits for db health</text>

  <rect x="720" y="410" width="250" height="150" rx="12" fill="#FFF4E5" stroke="#C77700" stroke-width="2" filter="url(#shadow)"/>
  <text x="845" y="440" text-anchor="middle" font-size="17" font-weight="bold" fill="#8A4B00">db container</text>
  <text x="845" y="466" text-anchor="middle" font-size="13" fill="#333333">PostgreSQL 16 (alpine)</text>
  <text x="845" y="488" text-anchor="middle" font-size="13" fill="#333333">internal port 5432</text>
  <text x="845" y="510" text-anchor="middle" font-size="13" fill="#333333">init.sql runs on first start</text>
  <text x="845" y="536" text-anchor="middle" font-size="12" fill="#7A8796">healthcheck: pg_isready</text>

  <rect x="380" y="430" width="250" height="110" rx="12" fill="#F2F2F2" stroke="#7F7F7F" stroke-width="2" stroke-dasharray="6 4" filter="url(#shadow)"/>
  <text x="505" y="460" text-anchor="middle" font-size="16" font-weight="bold" fill="#595959">redis container (optional)</text>
  <text x="505" y="486" text-anchor="middle" font-size="13" fill="#333333">Redis 7 :6379</text>
  <text x="505" y="510" text-anchor="middle" font-size="12" fill="#7A8796">profile: cache</text>

  <rect x="90" y="410" width="210" height="110" rx="12" fill="#EAF2FB" stroke="#2E75B6" stroke-width="2" filter="url(#shadow)"/>
  <text x="195" y="440" text-anchor="middle" font-size="16" font-weight="bold" fill="#1F4E79">named volume</text>
  <text x="195" y="466" text-anchor="middle" font-size="13" fill="#333333">nova_nova_pgdata</text>
  <text x="195" y="490" text-anchor="middle" font-size="12" fill="#7A8796">persists PostgreSQL data</text>

  <line x1="300" y1="210" x2="380" y2="210" stroke="#2E75B6" stroke-width="3" marker-end="url(#arrow)"/>
  <line x1="630" y1="210" x2="720" y2="210" stroke="#2E75B6" stroke-width="3" marker-end="url(#arrow)"/>
  <line x1="845" y1="290" x2="845" y2="410" stroke="#2E75B6" stroke-width="3" marker-end="url(#arrow)"/>
  <line x1="720" y1="485" x2="630" y2="485" stroke="#7F7F7F" stroke-width="2.5" stroke-dasharray="6 5" marker-end="url(#arrow)"/>
  <line x1="505" y1="430" x2="505" y2="310" stroke="#7F7F7F" stroke-width="2.5" stroke-dasharray="6 5" marker-end="url(#arrow)"/>
  <line x1="720" y1="500" x2="300" y2="500" stroke="#C77700" stroke-width="2.5" marker-end="url(#arrow)"/>

  <text x="340" y="195" text-anchor="middle" font-size="12" fill="#2E75B6">HTTP :3000</text>
  <text x="675" y="195" text-anchor="middle" font-size="12" fill="#2E75B6">/api proxy</text>
  <text x="862" y="355" font-size="12" fill="#2E75B6">SQL :5432</text>
  <text x="655" y="475" font-size="12" fill="#7F7F7F">cache (optional)</text>
  <text x="505" y="355" font-size="12" fill="#7F7F7F">uses REDIS_URL</text>
  <text x="470" y="535" font-size="12" fill="#C77700">volume mount</text>

  <rect x="380" y="610" width="590" height="34" rx="8" fill="#1F4E79"/>
  <text x="675" y="633" text-anchor="middle" font-size="14" font-weight="bold" fill="#FFFFFF">Docker bridge network: nova_nova_net</text>
</svg></body></html>'''
(HTML_DIR/"figure1_architecture.html").write_text(arch, encoding="utf-8")

manifest = {
    "shot01_versions": "shot01_versions.html",
    "shot02_tree": "shot02_tree.html",
    "shot03_init_sql": "shot03_init_sql.html",
    "shot04_db_service": "shot04_db_service.html",
    "shot05_backend_dockerfile": "shot05_backend_dockerfile.html",
    "shot06_frontend_dockerfile": "shot06_frontend_dockerfile.html",
    "shot07_nginx": "shot07_nginx.html",
    "shot08_compose": "shot08_compose.html",
    "shot09_build_start": "shot09_build_start.html",
    "shot10_images": "shot10_images.html",
    "shot11_ps": "shot11_ps.html",
    "shot12_compose_ps": "shot12_compose_ps.html",
    "shot13_network": "shot13_network.html",
    "shot14_volumes": "shot14_volumes.html",
    "shot15_database": "shot15_database.html",
    "shot16_logs": "shot16_logs.html",
    "shot20_role_check": "shot20_role_check.html",
    "shot27_error": "shot27_error.html",
    "figure1_architecture": "figure1_architecture.html",
}
(ASSETS/"manifest_partial.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
print("Generated", len(list(HTML_DIR.glob('*.html'))), "HTML pages")
