# Student Project Repository & Team Matcher

A Flask + MySQL web application based on the supplied DBMS synopsis.

## Features
- Dashboard with student, project, team and technology counts
- Student directory with search and skill overview
- Project repository with search and technology tags
- Skill-based teammate matching using `FindMatchingStudents`
- Team creation and member assignment
- Reports for unassigned students, project categories and popular technologies
- Team-member report generated through a MySQL cursor procedure
- MySQL function and trigger

## Requirements
- Python 3.10+
- MySQL Server 8.0+
- MySQL Workbench (recommended for importing and inspecting the database)

## 1. Create the database
1. Open MySQL Workbench and connect to your local MySQL Server.
2. Open `database.sql`.
3. Execute the complete script using the lightning button.
4. The script creates `student_project_matcher`, all 9 tables, sample data, procedure, function and trigger.

> The script drops and recreates the project's tables. Use it only in a project database where you do not need to preserve existing data.

## 2. Configure the application
Open a terminal in this project folder and install dependencies:

```bash
python -m venv venv
```

Windows:
```bash
venv\Scripts\activate
```

macOS/Linux:
```bash
source venv/bin/activate
```

Install packages:
```bash
pip install -r requirements.txt
```

Set your MySQL password in the environment before running.

Windows PowerShell:
```powershell
$env:DB_PASSWORD="your_mysql_password"
```

Windows Command Prompt:
```cmd
set DB_PASSWORD=your_mysql_password
```

macOS/Linux:
```bash
export DB_PASSWORD="your_mysql_password"
```

If your MySQL username or database settings differ, set `DB_USER`, `DB_HOST`, `DB_PORT`, or `DB_NAME` as well.

## 3. Run the website
```bash
python app.py
```
Open this address in your browser:
`http://127.0.0.1:5000`

## Sample login
There is no login page in this version because authentication is not part of the supplied synopsis.

## Sample data
The database is seeded with five students, eight skills, three projects, seven technologies and two teams. You can add more students and projects from the interface.

## Project structure
```text
student_project_repository_team_matcher/
│ app.py
│ database.sql
│ requirements.txt
│ .env.example
│ README.md
├── templates/
│   ├── base.html
│   ├── dashboard.html
│   ├── setup_error.html
│   ├── students.html
│   ├── projects.html
│   ├── matching.html
│   ├── teams.html
│   ├── reports.html
│   └── team_summary.html
└── static/
    ├── style.css
    └── app.js
```

## Important notes
- Skill level uses a 1–5 scale.
- A student matches a project when their skill level is at least the project's required level for one or more required skills.
- The trigger changes a project from `Planning` to `In Progress` when a team is created. It does not overwrite `Completed`, `On Hold`, or already `In Progress`.
- For a real deployment, use a production WSGI server, set a strong secret key, add authentication/authorization, and use HTTPS.
