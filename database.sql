CREATE DATABASE IF NOT EXISTS student_project_matcher;
USE student_project_matcher;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS team_member;
DROP TABLE IF EXISTS team;
DROP TABLE IF EXISTS project_skill;
DROP TABLE IF EXISTS project_technology;
DROP TABLE IF EXISTS student_skill;
DROP TABLE IF EXISTS project;
DROP TABLE IF EXISTS technology;
DROP TABLE IF EXISTS skill;
DROP TABLE IF EXISTS student;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE student (
    student_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(150) NOT NULL UNIQUE,
    course VARCHAR(80) NOT NULL,
    semester TINYINT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE skill (
    skill_id INT AUTO_INCREMENT PRIMARY KEY,
    skill_name VARCHAR(80) NOT NULL UNIQUE
);

CREATE TABLE student_skill (
    student_id INT NOT NULL,
    skill_id INT NOT NULL,
    skill_level TINYINT NOT NULL CHECK (skill_level BETWEEN 1 AND 5),
    PRIMARY KEY(student_id, skill_id),
    FOREIGN KEY(student_id) REFERENCES student(student_id) ON DELETE CASCADE,
    FOREIGN KEY(skill_id) REFERENCES skill(skill_id) ON DELETE CASCADE
);

CREATE TABLE project (
    project_id INT AUTO_INCREMENT PRIMARY KEY,
    project_name VARCHAR(150) NOT NULL,
    description TEXT,
    category VARCHAR(80) NOT NULL,
    status ENUM('Planning','In Progress','Completed','On Hold') DEFAULT 'Planning',
    github_link VARCHAR(255),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE technology (
    technology_id INT AUTO_INCREMENT PRIMARY KEY,
    technology_name VARCHAR(80) NOT NULL UNIQUE
);

CREATE TABLE project_technology (
    project_id INT NOT NULL,
    technology_id INT NOT NULL,
    PRIMARY KEY(project_id, technology_id),
    FOREIGN KEY(project_id) REFERENCES project(project_id) ON DELETE CASCADE,
    FOREIGN KEY(technology_id) REFERENCES technology(technology_id) ON DELETE CASCADE
);

CREATE TABLE project_skill (
    project_id INT NOT NULL,
    skill_id INT NOT NULL,
    required_level TINYINT NOT NULL CHECK (required_level BETWEEN 1 AND 5),
    PRIMARY KEY(project_id, skill_id),
    FOREIGN KEY(project_id) REFERENCES project(project_id) ON DELETE CASCADE,
    FOREIGN KEY(skill_id) REFERENCES skill(skill_id) ON DELETE CASCADE
);

CREATE TABLE team (
    team_id INT AUTO_INCREMENT PRIMARY KEY,
    team_name VARCHAR(100) NOT NULL,
    project_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(project_id) REFERENCES project(project_id)
);

CREATE TABLE team_member (
    team_id INT NOT NULL,
    student_id INT NOT NULL,
    role VARCHAR(80) NOT NULL,
    joined_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY(team_id, student_id),
    FOREIGN KEY(team_id) REFERENCES team(team_id) ON DELETE CASCADE,
    FOREIGN KEY(student_id) REFERENCES student(student_id) ON DELETE CASCADE
);

INSERT INTO student(name,email,course,semester) VALUES
('Aarav Sharma','aarav@example.com','MCA',1),
('Diya Verma','diya@example.com','MCA',1),
('Kabir Mehta','kabir@example.com','MCA',1),
('Meera Singh','meera@example.com','MCA',1),
('Rohan Gupta','rohan@example.com','MCA',1);

INSERT INTO skill(skill_name) VALUES
('Python'),('Java'),('MySQL'),('HTML'),('CSS'),('JavaScript'),('Flask'),('Machine Learning');

INSERT INTO student_skill(student_id,skill_id,skill_level) VALUES
(1,1,5),(1,3,4),(1,7,4),(1,4,4),
(2,2,4),(2,3,3),(2,4,5),(2,5,5),
(3,1,4),(3,6,5),(3,4,5),(3,5,4),
(4,8,5),(4,1,4),(4,3,4),
(5,2,5),(5,6,4),(5,3,3);

INSERT INTO project(project_name,description,category,status,github_link) VALUES
('Campus Event Portal','A portal to publish campus events and manage registrations.','Web Application','Planning','https://github.com/example/campus-event'),
('Smart Attendance System','An attendance management solution for academic classes.','Automation','In Progress','https://github.com/example/smart-attendance'),
('Student Performance Predictor','A machine learning project to explore student performance trends.','Machine Learning','Completed','https://github.com/example/performance');

INSERT INTO technology(technology_name) VALUES
('Python'),('Flask'),('MySQL'),('HTML'),('CSS'),('JavaScript'),('Scikit-learn');

INSERT INTO project_technology(project_id,technology_id) VALUES
(1,2),(1,3),(1,4),(1,5),(1,6),
(2,1),(2,3),(2,4),(2,5),
(3,1),(3,7),(3,3);

INSERT INTO project_skill(project_id,skill_id,required_level) VALUES
(1,3,3),(1,4,3),(1,5,3),(1,6,3),
(2,1,3),(2,3,3),(2,4,2),
(3,1,4),(3,8,4),(3,3,3);

INSERT INTO team(team_name,project_id) VALUES ('Event Portal Team',1),('Attendance Team',2);
INSERT INTO team_member(team_id,student_id,role) VALUES
(1,1,'Backend Developer'),(1,2,'UI Designer'),(1,3,'Frontend Developer'),
(2,4,'ML Developer'),(2,5,'Database Developer');

-- Stored procedure: students whose skill levels meet the selected project's requirements.
DELIMITER //
CREATE PROCEDURE FindMatchingStudents(IN p_project_id INT)
BEGIN
    SELECT s.student_id, s.name, s.email, s.course, s.semester,
           COUNT(ps.skill_id) AS matched_skills,
           GROUP_CONCAT(CONCAT(sk.skill_name, ' (', ss.skill_level, '/', ps.required_level, ')')
                        ORDER BY sk.skill_name SEPARATOR ', ') AS matching_skills
    FROM student s
    JOIN student_skill ss ON s.student_id = ss.student_id
    JOIN project_skill ps ON ps.skill_id = ss.skill_id
    JOIN skill sk ON sk.skill_id = ps.skill_id
    WHERE ps.project_id = p_project_id
      AND ss.skill_level >= ps.required_level
    GROUP BY s.student_id, s.name, s.email, s.course, s.semester
    HAVING COUNT(DISTINCT ps.skill_id) > 0
    ORDER BY matched_skills DESC, s.name;
END//

-- Function: total number of members in a team.
CREATE FUNCTION GetTeamMemberCount(p_team_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE member_total INT DEFAULT 0;
    SELECT COUNT(*) INTO member_total FROM team_member WHERE team_id = p_team_id;
    RETURN member_total;
END//

-- Trigger: only move a project from Planning to In Progress when its first team is created.
CREATE TRIGGER trg_team_created
AFTER INSERT ON team
FOR EACH ROW
BEGIN
    UPDATE project
    SET status = 'In Progress'
    WHERE project_id = NEW.project_id AND status = 'Planning';
END//

-- Cursor: process each team member and return a summary report.
CREATE PROCEDURE GenerateTeamMemberSummary(IN p_team_id INT)
BEGIN
    DECLARE finished INT DEFAULT 0;
    DECLARE v_student_id INT;
    DECLARE v_name VARCHAR(100);
    DECLARE v_role VARCHAR(80);
    DECLARE member_cursor CURSOR FOR
        SELECT s.student_id, s.name, tm.role
        FROM team_member tm JOIN student s ON tm.student_id=s.student_id
        WHERE tm.team_id=p_team_id ORDER BY s.name;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET finished=1;

    DROP TEMPORARY TABLE IF EXISTS team_member_report;
    CREATE TEMPORARY TABLE team_member_report (
        student_id INT, student_name VARCHAR(100), member_role VARCHAR(80)
    );

    OPEN member_cursor;
    read_loop: LOOP
        FETCH member_cursor INTO v_student_id, v_name, v_role;
        IF finished = 1 THEN
            LEAVE read_loop;
        END IF;
        INSERT INTO team_member_report VALUES(v_student_id, v_name, v_role);
    END LOOP;
    CLOSE member_cursor;

    SELECT student_id, student_name, member_role FROM team_member_report;
END//
DELIMITER ;

-- Useful demonstration queries from the synopsis:
-- SELECT with WHERE / ORDER BY
SELECT * FROM project WHERE status <> 'On Hold' ORDER BY project_name;
-- Aggregate and GROUP BY
SELECT category, COUNT(*) AS total_projects FROM project GROUP BY category HAVING COUNT(*) >= 1;
-- Joins
SELECT s.name, sk.skill_name, ss.skill_level
FROM student s JOIN student_skill ss ON s.student_id=ss.student_id
JOIN skill sk ON ss.skill_id=sk.skill_id;
-- Subquery: students who have not joined any team
SELECT * FROM student s WHERE NOT EXISTS
(SELECT 1 FROM team_member tm WHERE tm.student_id=s.student_id);
-- EXISTS: projects that use MySQL
SELECT p.project_name FROM project p WHERE EXISTS (
    SELECT 1 FROM project_technology pt JOIN technology t ON pt.technology_id=t.technology_id
    WHERE pt.project_id=p.project_id AND t.technology_name='MySQL'
);
-- UNION: students with Python or Java skills
SELECT s.student_id,s.name FROM student s JOIN student_skill ss ON s.student_id=ss.student_id
JOIN skill sk ON ss.skill_id=sk.skill_id WHERE sk.skill_name='Python'
UNION
SELECT s.student_id,s.name FROM student s JOIN student_skill ss ON s.student_id=ss.student_id
JOIN skill sk ON ss.skill_id=sk.skill_id WHERE sk.skill_name='Java';
-- Function call
SELECT GetTeamMemberCount(1) AS team_member_count;
-- Procedure call
CALL FindMatchingStudents(1);
