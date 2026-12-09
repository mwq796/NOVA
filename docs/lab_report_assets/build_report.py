from docx import Document
from docx.shared import Inches, Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
from pathlib import Path
import shutil

ROOT = Path(r"D:\Projects\NOVA")
ASSETS = ROOT / "docs" / "lab_report_assets"
TEMPLATE = Path(r"D:\IIUI\Sem F26\Cyber\Assignment\Assignment 02 CyberSec MWQ.docx")
OUT = Path(r"C:\Users\mwq79\Downloads\Dockerized NOVA Application Lab Report - Completed.docx")
OUT2 = ROOT / "docs" / "Dockerized NOVA Application Lab Report - Completed.docx"

shutil.copy2(TEMPLATE, OUT)
doc = Document(str(OUT))

# clear body but keep sectPr
body = doc.element.body
for child in list(body):
    tag = child.tag.split('}')[-1]
    if tag != 'sectPr':
        body.remove(child)

BLUE = RGBColor(0x1F, 0x4E, 0x79)
BLUE2 = RGBColor(0x2E, 0x75, 0xB6)
GRAY = RGBColor(0x59, 0x59, 0x59)
DARK = RGBColor(0x33, 0x33, 0x33)
BLACK = RGBColor(0x00, 0x00, 0x00)
WHITE = RGBColor(0xFF, 0xFF, 0xFF)


def set_font(run, name='Arial', size=10, bold=None, italic=None, color=DARK):
    run.font.name = name
    rPr = run._element.get_or_add_rPr()
    rFonts = rPr.get_or_add_rFonts()
    rFonts.set(qn('w:eastAsia'), name)
    run.font.size = Pt(size)
    if bold is not None:
        run.font.bold = bold
    if italic is not None:
        run.font.italic = italic
    if color is not None:
        run.font.color.rgb = color


def set_para(p, align=None, before=None, after=None, line=None, left=None, style='Normal'):
    p.style = doc.styles[style]
    if align is not None:
        p.alignment = align
    pf = p.paragraph_format
    if before is not None:
        pf.space_before = Pt(before)
    if after is not None:
        pf.space_after = Pt(after)
    if line is not None:
        pf.line_spacing = line
    if left is not None:
        pf.left_indent = Pt(left)


def add_para(text='', style='Normal', align=None, before=None, after=6, size=10, bold=None, color=DARK, italic=None, name='Arial', space=1.15):
    p = doc.add_paragraph()
    set_para(p, align=align, before=before, after=after, line=space, style=style)
    if text:
        r = p.add_run(text)
        set_font(r, name=name, size=size, bold=bold, color=color, italic=italic)
    return p


def add_runs(parts, align=None, before=None, after=6, style='Normal', space=1.15):
    p = doc.add_paragraph()
    set_para(p, align=align, before=before, after=after, line=space, style=style)
    for text, opts in parts:
        r = p.add_run(text)
        set_font(r, **opts)
    return p


def add_title(text):
    return add_para(text, align=WD_ALIGN_PARAGRAPH.CENTER, before=0, after=2, size=22, bold=True, color=BLUE, space=1.15)


def add_subtitle(text):
    return add_para(text, align=WD_ALIGN_PARAGRAPH.CENTER, before=0, after=16, size=14, bold=True, color=GRAY, space=1.15)


def add_section(text):
    return add_para(text, before=10, after=4, size=15, bold=True, color=BLUE, space=1.15)


def add_step(step, text):
    return add_runs([
        (f'Step {step}: ', dict(name='Arial', size=11, bold=True, color=BLUE2)),
        (text, dict(name='Arial', size=11, bold=True, color=BLACK)),
    ], before=8, after=2, space=1.15)


def add_body(text, before=0, after=6, bold=None, color=DARK, size=10, align=None, italic=None, space=1.15):
    return add_para(text, align=align, before=before, after=after, size=size, bold=bold, color=color, italic=italic, space=space)


def add_bullet(text, level=0):
    p = doc.add_paragraph()
    p.style = doc.styles['List Bullet']
    set_para(p, before=0, after=2, left=18 * level if level else None, style='List Bullet', line=1.15)
    p.clear()
    if ':' in text:
        head, rest = text.split(':', 1)
        r1 = p.add_run(head + ':')
        set_font(r1, name='Arial', size=10, bold=True, color=DARK)
        r2 = p.add_run(rest)
        set_font(r2, name='Arial', size=10, bold=False, color=DARK)
    else:
        r = p.add_run(text)
        set_font(r, name='Arial', size=10, color=DARK)
    return p


def add_caption(text):
    return add_para(text, align=WD_ALIGN_PARAGRAPH.CENTER, before=0, after=10, size=9, bold=True, color=BLUE2, italic=False, space=1.1)


def add_picture(filename, caption, width=5.5):
    path = ASSETS / filename
    if not path.exists():
        add_body(f'[Missing screenshot: {filename} - {caption}]', color=RGBColor(0xAA, 0x00, 0x00), bold=True)
        return
    p = doc.add_paragraph()
    set_para(p, align=WD_ALIGN_PARAGRAPH.CENTER, before=2, after=2, line=1)
    run = p.add_run()
    run.add_picture(str(path), width=Inches(width))
    add_caption(caption)


def add_table(headers, rows):
    t = doc.add_table(rows=1, cols=len(headers))
    t.style = 'Light List Accent 1' if 'Light List Accent 1' in [s.name for s in doc.styles] else 'Table Grid'
    hdr = t.rows[0].cells
    for i, h in enumerate(headers):
        hdr[i].text = h
        for para in hdr[i].paragraphs:
            for run in para.runs:
                set_font(run, name='Arial', size=10, bold=True, color=WHITE)
        shading = OxmlElement('w:shd')
        shading.set(qn('w:val'), 'clear')
        shading.set(qn('w:color'), 'auto')
        shading.set(qn('w:fill'), '1F4E79')
        hdr[i]._tc.get_or_add_tcPr().append(shading)
    for row in rows:
        rc = t.add_row().cells
        for i, val in enumerate(row):
            rc[i].text = str(val)
            for para in rc[i].paragraphs:
                for run in para.runs:
                    set_font(run, name='Arial', size=10, color=DARK)
    doc.add_paragraph()
    return t


def add_info_table():
    t = doc.add_table(rows=5, cols=2)
    t.style = 'Table Grid'
    data = [
        ('Student Name:', 'Muhammad Wasiq Qureshi'),
        ('Registration No:', '1113-FOC/BSIT/F23'),
        ('Course Name:', 'Cyber Security'),
        ('Course Instructor:', 'Dr. Qaiser Ali Shah'),
        ('Date:', 'December 8, 2026'),
    ]
    for i, (k, v) in enumerate(data):
        row = t.rows[i].cells
        row[0].text = k
        row[1].text = v
        for para in row[0].paragraphs:
            for run in para.runs:
                set_font(run, name='Arial', size=10, bold=True, color=BLACK)
        for para in row[1].paragraphs:
            for run in para.runs:
                set_font(run, name='Arial', size=10, bold=False, color=DARK)
        for idx, fill in [(0, 'F2F2F2'), (1, 'FBFBFB')]:
            shading = OxmlElement('w:shd')
            shading.set(qn('w:val'), 'clear')
            shading.set(qn('w:color'), 'auto')
            shading.set(qn('w:fill'), fill)
            row[idx]._tc.get_or_add_tcPr().append(shading)
    for row in t.rows:
        row.cells[0].width = Inches(2.2)
        row.cells[1].width = Inches(4.3)
    doc.add_paragraph()


# Title block
add_title('Dockerized NOVA Application')
add_subtitle('Lab Report - Docker & Docker Compose')
add_info_table()

# 1. Introduction
add_section('1. Introduction')
add_body("NOVA is a small community application where admins publish announcements and events and users see content based on their role (member, sparrow, admin). To run it reliably on any machine, the application is split into three Docker containers: a PostgreSQL database, a FastAPI backend and a React frontend served by nginx. All three start together with one Docker Compose command, communicate over a Docker network, and the database keeps its data in a named volume.")
add_body("This report explains the project structure, the key configuration files, the commands used to build and run the stack, proof that the containers are running and connected, proof that data persists, and the one problem that was fixed during setup.")
add_body('GitHub repository: https://github.com/HeyItsMeShivi/NOVA', before=0, after=2)
add_picture('figure1_architecture.png', 'Figure 1: NOVA Docker architecture (browser, frontend/nginx, backend/FastAPI, PostgreSQL volume, optional Redis).', width=6.2)

add_section('2. Docker concepts used in this project')
add_bullet('Docker: A tool that packages an application and its dependencies into a container so it runs the same on any machine.')
add_bullet('Container: A running instance of an image; isolated but lightweight compared to a virtual machine.')
add_bullet('Image: A read-only template used to create containers. Images are built from a Dockerfile.')
add_bullet('Dockerfile: A text file with instructions (base image, dependencies, copy files, startup command) for building an image.')
add_bullet('Docker Compose: A tool that defines and runs multiple containers from one docker-compose.yml file.')
add_bullet('Volume: Docker-managed storage that keeps data outside the container lifecycle (used here for PostgreSQL data).')
add_bullet('Network: A private virtual network that lets containers reach each other by service name (e.g., backend reaches db).')

# 3. Environment and prerequisites
add_section('3. Environment and prerequisites')
add_body('The following tools were used on the host machine:')
add_bullet('Operating system: Windows (Docker Desktop with Linux containers / WSL2 backend)')
add_bullet('Docker Desktop / Docker Engine: Docker version 29.2.0, build 0b9d198')
add_bullet('Docker Compose: Docker Compose version v5.0.2')
add_bullet('Git (for cloning the repository): used to clone and manage the project source')
add_picture('shot01_versions.png', 'Screenshot 1: Docker and Docker Compose versions (docker --version and docker compose version).')

# 4. Project structure
add_section('4. Project structure')
add_body('The project is organized into separate folders for the backend, frontend, database initialization, and Docker configuration. The docker-compose.yml at the root ties the services together.')
add_picture('shot02_tree.png', 'Screenshot 2: Project folder structure (root of the NOVA repository).')
add_body('The backend folder contains the FastAPI app, SQLAlchemy models, routers, and the backend Dockerfile. The frontend folder contains the React/Vite admin panel, nginx config, and a multi-stage Dockerfile. The db folder contains init.sql, which PostgreSQL runs automatically on the first database startup.')

# 5. Database setup
add_section('5. Database setup')
add_body('The database is a PostgreSQL 16 container. On the first start, PostgreSQL runs the SQL file mounted into /docker-entrypoint-initdb.d/. The init script creates the required tables and inserts a small set of demo data so the app can be tested immediately.')
add_picture('shot03_init_sql.png', 'Screenshot 3: Database initialization SQL (db/init.sql) showing tables and seed data.')
add_body('The Docker Compose service mounts the init script as read-only and stores PostgreSQL data in a named volume. The healthcheck uses pg_isready so the backend waits until the database is actually ready to accept connections.')
add_picture('shot04_db_service.png', 'Screenshot 4: Database service in docker-compose.yml (image, volume, healthcheck).')
add_body('Explanation: The db service uses the official postgres:16-alpine image, reads credentials from environment variables, mounts init.sql into the initialization directory, and stores /var/lib/postgresql/data in the named volume nova_nova_pgdata. The healthcheck makes Docker report the container as healthy only after PostgreSQL is ready.')

# 6. Backend Dockerfile
add_section('6. Backend Dockerfile (FastAPI)')
add_body('The backend is a FastAPI application started with Uvicorn. The Dockerfile installs Python dependencies, copies the application code, exposes port 8000, and runs the API server.')
add_picture('shot05_backend_dockerfile.png', 'Screenshot 5: backend/Dockerfile.')
add_body('Line-by-line explanation:', bold=True, after=2)
for line in [
    'FROM python:3.12-slim: uses a small official Python base image.',
    'WORKDIR /app: sets /app as the working directory inside the container.',
    'COPY requirements.txt . and RUN pip install ...: installs dependencies first so Docker can cache this layer when code changes but requirements do not.',
    'COPY app ./app: copies the FastAPI source code into the image.',
    'EXPOSE 8000: documents the port used by Uvicorn.',
    'CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]: starts the API server and listens on all container interfaces so Docker port mapping can reach it.',
]:
    add_bullet(line)

# 7. Frontend Dockerfile and nginx
add_section('7. Frontend Dockerfile and nginx configuration')
add_body('The frontend is a React application built with Vite. A multi-stage Dockerfile builds the production bundle with Node, then serves only the static dist/ files with nginx. nginx also forwards /api requests to the backend container.')
add_picture('shot06_frontend_dockerfile.png', 'Screenshot 6: frontend/Dockerfile (multi-stage build).')
add_body('Explanation: The first stage (node:20-alpine) installs npm packages and runs npm run build to produce static files. The second stage (nginx:alpine) copies only the built dist/ folder and the nginx config. This keeps the final image small because Node and source files are not included in the runtime image.')
add_picture('shot07_nginx.png', 'Screenshot 7: frontend/nginx.conf (SPA routing and /api proxy).')
add_body('The nginx config serves index.html for client-side routes and proxies /api/ requests to http://backend:8000. Using the Docker service name "backend" works because both containers are on the same Docker network.')

# 8. Docker Compose
add_section('8. Docker Compose configuration')
add_body('Docker Compose starts the full stack: db, backend, and frontend. It also defines the named volume for PostgreSQL data and the shared network. An optional Redis service is included under a Compose profile for future caching, but it is not required for the default 3-container run.')
add_picture('shot08_compose.png', 'Screenshot 8: docker-compose.yml (services, volume, network).')
add_body('Explanation:', bold=True, after=2)
add_bullet('db: PostgreSQL 16 with init.sql mounted and a healthcheck; data is stored in nova_nova_pgdata.')
add_bullet('backend: built from ./backend, receives DATABASE_URL/JWT/CORS settings, exposes port 8000, and depends on a healthy db.')
add_bullet('frontend: built from ./frontend, exposes port 3000 to container port 80, and depends on backend.')
add_bullet('redis (optional): only starts when the cache profile is enabled; backend can still run without it.')
add_bullet('nova_nova_pgdata volume: keeps database records after containers stop or are recreated.')
add_bullet('nova_net network: allows containers to reach each other by service name.')

# 9. Build and run
add_section('9. Build and run the application')
add_body('From the project root, the full stack is built and started with Docker Compose.')
add_step(1, 'Build and start the stack')
add_body('Command:', bold=True, after=2)
add_body('docker compose up -d --build', before=0, after=6, color=BLACK)
add_picture('shot09_build_start.png', 'Screenshot 9: Build and start output (docker compose up -d --build).')
add_body('After startup, the health endpoint confirms the API and database connection are working: curl http://localhost:8000/api/health returns {"status":"ok","database":"ok"}.')

add_step(2, 'Confirm images and containers')
add_body('Command:', bold=True, after=2)
add_body('docker images\ndocker ps\ndocker compose ps', before=0, after=6, color=BLACK)
add_picture('shot10_images.png', 'Screenshot 10: Docker images list (docker images).')
add_picture('shot11_ps.png', 'Screenshot 11: Running containers (docker ps).')
add_picture('shot12_compose_ps.png', 'Screenshot 12: Compose service status (docker compose ps).')
add_picture('real/report/real_docker_desktop.png', 'Screenshot 13: Docker Desktop showing the NOVA containers running (nova_db, nova_backend and nova_frontend).')
add_body('The output shows the three required containers running: nova_db (healthy), nova_backend, and nova_frontend. The frontend is reachable on localhost:3000 and the backend on localhost:8000. The Docker Desktop view shows the same running containers.')

# 10. Networking
add_section('10. Container networking proof')
add_body('Docker Compose creates a project network so services can communicate by name. The backend connects to PostgreSQL using the hostname db, and nginx proxies browser /api requests to the hostname backend.')
add_picture('shot13_network.png', 'Screenshot 14: Docker network and connected NOVA containers (docker network ls / inspect).')
add_body('The network inspection shows nova_db, nova_backend, and nova_frontend attached to the same nova_nova_net bridge network, each with its own container IP address. This confirms container-to-container communication is configured by Compose.')

# 11. Volume persistence
add_section('11. Volume and data persistence proof')
add_body('The PostgreSQL data directory is stored in a named Docker volume. This keeps records even when containers are removed and recreated (as long as the volume is not deleted).')
add_picture('shot14_volumes.png', 'Screenshot 15: Docker volume list (docker volume ls).')
add_picture('shot15_database.png', 'Screenshot 16: Database tables and row counts inside the PostgreSQL container.')
add_picture('shot16_logs.png', 'Screenshot 17: Backend container logs showing successful startup.')

# 12. App working
add_section('12. Application working (end-to-end)')
add_body('With the stack running, the frontend loads in the browser, the backend serves the API, and the admin panel can log in and manage data. The screenshots below follow the real admin workflow, from login to each management page.')
add_picture('real/report/real_swagger.png', 'Screenshot 18: Backend API documentation (Swagger UI at http://localhost:8000/docs).')
add_picture('real/report/real_login.png', 'Screenshot 19: NOVA admin panel login page (http://localhost:3000/login).')
add_picture('real/report/real_dashboard.png', 'Screenshot 20: Admin dashboard after login, showing live counts and charts from the database.')
add_picture('real/report/real_users.png', 'Screenshot 21: Users page with the current accounts and role filters.')
add_picture('real/report/real_announcements.png', 'Screenshot 22: Announcements page showing pinned and audience-targeted announcements.')
add_picture('real/report/real_announcement_modal.png', 'Screenshot 23: New announcement modal opened from the top action button.')
add_picture('real/report/real_events.png', 'Screenshot 24: Events page with upcoming events and attendee actions.')
add_picture('real/report/real_articles.png', 'Screenshot 25: Articles moderation page with pending and published articles.')
add_picture('real/report/real_sparrow.png', 'Screenshot 26: Sparrow applications page for reviewing volunteer requests.')
add_picture('real/report/real_audit.png', 'Screenshot 27: Audit log page with administrator actions recorded by the backend.')
add_picture('real/report/real_settings.png', 'Screenshot 28: Settings page for the signed-in administrator.')
add_picture('real/report/real_settings_modal.png', 'Screenshot 29: Change password modal opened from the Settings page.')
add_picture('real/report/real_role_check.png', 'Screenshot 30: Role-based access check (member gets 403, admin gets 200 on /api/admin/stats).')

add_body('Data persistence check (volume):', bold=True, before=2, after=2)
add_body('A test announcement row was inserted into the database, the stack was stopped with docker compose down (without -v), started again, and the same row was queried. The row still existed, proving the named volume preserved PostgreSQL data.')
add_picture('real/report/real_persist_before.png', 'Screenshot 31: Test announcement inserted before docker compose down.')
add_picture('real/report/real_persist_down.png', 'Screenshot 32: Stack stopped with docker compose down (containers removed, volume kept).')
add_picture('real/report/real_persist_up.png', 'Screenshot 33: Stack started again with docker compose up -d (db healthcheck passes first).')
add_picture('real/report/real_persist_after.png', 'Screenshot 34: Same test row still present after the restart (volume persistence proof).')

# 13. Problem and solution
add_section('13. Problem faced and solution')
add_body('One problem was encountered during the setup: the backend could not connect to PostgreSQL on the first run because the database was still initializing. The fix was to add a pg_isready healthcheck and wait for it with depends_on: condition: service_healthy.')
add_table(
    ['Problem', 'Cause', 'Fix'],
    [
        ['Backend could not connect to DB on first run', 'Backend started before PostgreSQL finished initializing', 'Added a pg_isready healthcheck on db and used depends_on: condition: service_healthy for backend'],
    ],
)
add_picture('real/report/real_db_error.png', 'Screenshot 35: Backend log showing the database connection failure when PostgreSQL is not ready.')
add_picture('real/report/real_db_fixed.png', 'Screenshot 36: PostgreSQL healthy again and API requests returning HTTP 200 after the healthcheck fix.')

# 14. Conclusion
add_section('14. Conclusion')
add_body('The NOVA application was containerized successfully using Docker and Docker Compose. The PostgreSQL database, FastAPI backend, and React/nginx frontend run as separate containers on a shared Docker network, with a named volume preserving database data across restarts. The screenshots show the build, running containers, network/volume setup, database connectivity, the full admin workflow, and a persistence test. One first-run database connection issue was fixed with a healthcheck, and the healthy stack then served every page and API request correctly.')

# 15. Appendix
add_section('15. Appendix (optional)')
add_body('Full docker-compose.yml:', bold=True, after=2)
add_picture('shot08_compose.png', 'Appendix A: docker-compose.yml used for the 3-container NOVA stack (with optional Redis profile).')
add_body('Useful commands:', bold=True, before=2, after=2)
for cmd in [
    'docker compose up -d --build  (build and start)',
    'docker compose ps  (check status)',
    'docker compose logs -f backend  (follow backend logs)',
    'docker compose down  (stop and remove containers, keep volume)',
    'docker compose down -v  (stop and remove containers and volume)',
]:
    add_bullet(cmd)

# footer note
add_body('Report prepared from the running NOVA Docker stack with command prompt and application screenshots.', before=6, after=0, size=9, color=GRAY, italic=True, align=WD_ALIGN_PARAGRAPH.CENTER)

doc.save(str(OUT))
shutil.copy2(OUT, OUT2)
print('saved:', OUT)
print('copy:', OUT2)

