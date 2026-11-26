import os
from flask import Flask, render_template, request, redirect, url_for, flash
import mysql.connector
from mysql.connector import Error

app = Flask(__name__)
app.secret_key = os.getenv("SECRET_KEY", "change-this-secret-key")

DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "user": os.getenv("DB_USER", "root"),
    "password": os.getenv("DB_PASSWORD", ""),
    "database": os.getenv("DB_NAME", "student_project_matcher"),
    "port": int(os.getenv("DB_PORT", "3306")),
}

def get_db():
    return mysql.connector.connect(**DB_CONFIG)

def query_all(sql, params=()):
    conn = get_db()
    try:
        cur = conn.cursor(dictionary=True)
        cur.execute(sql, params)
        return cur.fetchall()
    finally:
        cur.close()
        conn.close()

def execute(sql, params=()):
    conn = get_db()
    try:
        cur = conn.cursor()
        cur.execute(sql, params)
        conn.commit()
        return cur.lastrowid
    finally:
        cur.close()
        conn.close()

@app.context_processor
def inject_globals():
    return {"app_name": "CampusHub"}

@app.route("/")
def dashboard():
    try:
        stats = {}
        for key, table in {
            "students": "student", "projects": "project",
            "teams": "team", "technologies": "technology"
        }.items():
            stats[key] = query_all(f"SELECT COUNT(*) AS total FROM {table}")[0]["total"]
        recent = query_all("""
            SELECT p.project_id, p.project_name, p.category, p.status,
                   GROUP_CONCAT(DISTINCT t.technology_name ORDER BY t.technology_name SEPARATOR ', ') AS technologies
            FROM project p
            LEFT JOIN project_technology pt ON p.project_id = pt.project_id
            LEFT JOIN technology t ON pt.technology_id = t.technology_id
            GROUP BY p.project_id ORDER BY p.project_id DESC LIMIT 5
        """)
        popular = query_all("""
            SELECT t.technology_name, COUNT(pt.project_id) AS project_count
            FROM technology t LEFT JOIN project_technology pt ON t.technology_id = pt.technology_id
            GROUP BY t.technology_id, t.technology_name
            ORDER BY project_count DESC, t.technology_name LIMIT 5
        """)
        return render_template("dashboard.html", stats=stats, recent=recent, popular=popular)
    except Error as e:
        return render_template("setup_error.html", error=str(e))

@app.route("/students")
def students():
    term = request.args.get("q", "").strip()
    rows = query_all("""
        SELECT s.student_id, s.name, s.email, s.course, s.semester,
               GROUP_CONCAT(CONCAT(sk.skill_name, ' (', ss.skill_level, '/5)') ORDER BY sk.skill_name SEPARATOR ', ') AS skills
        FROM student s
        LEFT JOIN student_skill ss ON s.student_id = ss.student_id
        LEFT JOIN skill sk ON ss.skill_id = sk.skill_id
        WHERE s.name LIKE %s OR s.email LIKE %s OR s.course LIKE %s
        GROUP BY s.student_id ORDER BY s.name
    """, (f"%{term}%", f"%{term}%", f"%{term}%"))
    return render_template("students.html", students=rows, q=term)

@app.route("/students/add", methods=["POST"])
def add_student():
    try:
        execute("INSERT INTO student(name,email,course,semester) VALUES(%s,%s,%s,%s)",
                (request.form["name"], request.form["email"], request.form["course"], request.form["semester"]))
        flash("Student added successfully.", "success")
    except Error as e:
        flash(f"Could not add student: {e}", "error")
    return redirect(url_for("students"))

@app.route("/projects")
def projects():
    term = request.args.get("q", "").strip()
    rows = query_all("""
        SELECT p.project_id, p.project_name, p.description, p.category, p.status, p.github_link,
               GROUP_CONCAT(DISTINCT t.technology_name ORDER BY t.technology_name SEPARATOR ', ') AS technologies,
               COUNT(DISTINCT tm.team_id) AS team_count
        FROM project p
        LEFT JOIN project_technology pt ON p.project_id = pt.project_id
        LEFT JOIN technology t ON pt.technology_id = t.technology_id
        LEFT JOIN team tm ON p.project_id = tm.project_id
        WHERE p.project_name LIKE %s OR p.category LIKE %s OR p.description LIKE %s
        GROUP BY p.project_id ORDER BY p.project_id DESC
    """, (f"%{term}%", f"%{term}%", f"%{term}%"))
    return render_template("projects.html", projects=rows, q=term)

@app.route("/projects/add", methods=["POST"])
def add_project():
    try:
        project_id = execute("""
            INSERT INTO project(project_name,description,category,status,github_link)
            VALUES(%s,%s,%s,%s,%s)
        """, (request.form["project_name"], request.form["description"], request.form["category"],
              request.form["status"], request.form.get("github_link") or None))
        tech_names = [x.strip() for x in request.form.get("technologies", "").split(",") if x.strip()]
        for name in tech_names:
            execute("INSERT INTO technology(technology_name) VALUES(%s) ON DUPLICATE KEY UPDATE technology_id=LAST_INSERT_ID(technology_id)", (name,))
            tech_id = query_all("SELECT technology_id FROM technology WHERE technology_name=%s", (name,))[0]["technology_id"]
            execute("INSERT IGNORE INTO project_technology(project_id,technology_id) VALUES(%s,%s)", (project_id, tech_id))
        flash("Project added successfully.", "success")
    except Error as e:
        flash(f"Could not add project: {e}", "error")
    return redirect(url_for("projects"))

@app.route("/matching")
def matching():
    project_list = query_all("SELECT project_id, project_name FROM project ORDER BY project_name")
    project_id = request.args.get("project_id", type=int)
    matches = []
    if project_id:
        conn = get_db()
        try:
            cur = conn.cursor(dictionary=True)
            cur.callproc("FindMatchingStudents", [project_id])
            for result in cur.stored_results():
                matches = result.fetchall()
        finally:
            cur.close()
            conn.close()
    return render_template("matching.html", project_list=project_list, selected=project_id, matches=matches)

@app.route("/teams")
def teams():
    rows = query_all("""
        SELECT tm.team_id, tm.team_name, p.project_name, p.status,
               COUNT(tmb.student_id) AS member_count,
               GROUP_CONCAT(CONCAT(s.name, ' — ', tmb.role) ORDER BY s.name SEPARATOR ', ') AS members
        FROM team tm
        JOIN project p ON tm.project_id=p.project_id
        LEFT JOIN team_member tmb ON tm.team_id=tmb.team_id
        LEFT JOIN student s ON tmb.student_id=s.student_id
        GROUP BY tm.team_id ORDER BY tm.team_id DESC
    """)
    projects_list = query_all("SELECT project_id, project_name FROM project ORDER BY project_name")
    student_list = query_all("SELECT student_id, name FROM student ORDER BY name")
    return render_template("teams.html", teams=rows, projects=projects_list, students=student_list)

@app.route("/teams/add", methods=["POST"])
def add_team():
    try:
        execute("INSERT INTO team(team_name,project_id) VALUES(%s,%s)",
                (request.form["team_name"], request.form["project_id"]))
        flash("Team created. Project status was updated when applicable.", "success")
    except Error as e:
        flash(f"Could not create team: {e}", "error")
    return redirect(url_for("teams"))

@app.route("/teams/member", methods=["POST"])
def add_team_member():
    try:
        execute("INSERT INTO team_member(team_id,student_id,role) VALUES(%s,%s,%s)",
                (request.form["team_id"], request.form["student_id"], request.form["role"]))
        flash("Team member added.", "success")
    except Error as e:
        flash(f"Could not add member: {e}", "error")
    return redirect(url_for("teams"))

@app.route("/reports")
def reports():
    unassigned = query_all("""
        SELECT s.student_id, s.name, s.email
        FROM student s LEFT JOIN team_member tm ON s.student_id=tm.student_id
        WHERE tm.student_id IS NULL ORDER BY s.name
    """)
    stats = query_all("""
        SELECT category, COUNT(*) AS project_count
        FROM project GROUP BY category ORDER BY project_count DESC
    """)
    techs = query_all("""
        SELECT t.technology_name, COUNT(pt.project_id) AS usage_count
        FROM technology t LEFT JOIN project_technology pt ON t.technology_id=pt.technology_id
        GROUP BY t.technology_id ORDER BY usage_count DESC, t.technology_name
    """)
    return render_template("reports.html", unassigned=unassigned, stats=stats, techs=techs)

@app.route("/team-summary/<int:team_id>")
def team_summary(team_id):
    conn = get_db()
    try:
        cur = conn.cursor(dictionary=True)
        cur.callproc("GenerateTeamMemberSummary", [team_id])
        result_rows = []
        for result in cur.stored_results():
            result_rows = result.fetchall()
        team = query_all("SELECT team_name FROM team WHERE team_id=%s", (team_id,))
        return render_template("team_summary.html", members=result_rows,
                               team_name=team[0]["team_name"] if team else "Team")
    finally:
        cur.close()
        conn.close()

if __name__ == "__main__":
    app.run(debug=True)
