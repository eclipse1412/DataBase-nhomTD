DROP DATABASE IF EXISTS labtracker;
CREATE DATABASE labtracker CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE labtracker;

CREATE TABLE department (
    dept_id     INT AUTO_INCREMENT PRIMARY KEY,
    dept_name   VARCHAR(100) NOT NULL UNIQUE,
    building    VARCHAR(50)  NOT NULL
);

CREATE TABLE personnel (
    person_id   INT AUTO_INCREMENT PRIMARY KEY,
    first_name  VARCHAR(50)  NOT NULL,
    last_name   VARCHAR(50)  NOT NULL,
    email       VARCHAR(120) NOT NULL UNIQUE,
    role        VARCHAR(20)  NOT NULL,
    dept_id     INT,
    CONSTRAINT chk_personnel_role
        CHECK (role IN ('faculty', 'postdoc', 'grad_student', 'undergrad_student', 'staff')),
    CONSTRAINT fk_personnel_dept FOREIGN KEY (dept_id) REFERENCES department (dept_id)
);

CREATE TABLE research_grant (
    grant_id        INT AUTO_INCREMENT PRIMARY KEY,
    title           VARCHAR(200)  NOT NULL,
    funding_agency  VARCHAR(150)  NOT NULL,
    budget          DECIMAL(12,2) NOT NULL,
    start_date      DATE NOT NULL,
    end_date        DATE NOT NULL,
    pi_person_id    INT  NOT NULL,
    CONSTRAINT chk_grant_budget CHECK (budget > 0),
    CONSTRAINT chk_grant_dates  CHECK (end_date > start_date),
    CONSTRAINT fk_grant_pi FOREIGN KEY (pi_person_id) REFERENCES personnel (person_id)
);

CREATE TABLE lab (
    lab_id           INT AUTO_INCREMENT PRIMARY KEY,
    lab_name         VARCHAR(100) NOT NULL,
    dept_id          INT NOT NULL,
    room_number      VARCHAR(20)  NOT NULL,
    biosafety_level  SMALLINT,
    CONSTRAINT chk_lab_bsl CHECK (biosafety_level BETWEEN 1 AND 4),
    CONSTRAINT fk_lab_dept FOREIGN KEY (dept_id) REFERENCES department (dept_id)
);

CREATE TABLE certification (
    cert_id              INT AUTO_INCREMENT PRIMARY KEY,
    cert_name            VARCHAR(100) NOT NULL,
    hazard_class         VARCHAR(50)  NOT NULL,
    valid_period_months  SMALLINT NOT NULL,
    CONSTRAINT chk_cert_period CHECK (valid_period_months > 0)
);

CREATE TABLE personnel_certification (
    person_id    INT  NOT NULL,
    cert_id      INT  NOT NULL,
    issue_date   DATE NOT NULL,
    expiry_date  DATE NOT NULL,
    PRIMARY KEY (person_id, cert_id, issue_date),
    CONSTRAINT chk_pc_dates CHECK (expiry_date > issue_date),
    CONSTRAINT fk_pc_person FOREIGN KEY (person_id) REFERENCES personnel (person_id),
    CONSTRAINT fk_pc_cert   FOREIGN KEY (cert_id)   REFERENCES certification (cert_id)
);

CREATE TABLE equipment (
    equipment_id    INT AUTO_INCREMENT PRIMARY KEY,
    equipment_name  VARCHAR(150) NOT NULL,
    category        VARCHAR(80)  NOT NULL,
    lab_id          INT NOT NULL,
    grant_id        INT,
    purchase_date   DATE NOT NULL,
    value           DECIMAL(10,2) NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'available',
    CONSTRAINT chk_equipment_value  CHECK (value >= 0),
    CONSTRAINT chk_equipment_status CHECK (status IN ('available', 'in_use', 'maintenance', 'retired')),
    CONSTRAINT fk_equipment_lab   FOREIGN KEY (lab_id)   REFERENCES lab (lab_id),
    CONSTRAINT fk_equipment_grant FOREIGN KEY (grant_id) REFERENCES research_grant (grant_id)
);

CREATE TABLE chemical_inventory (
    chemical_id           INT AUTO_INCREMENT PRIMARY KEY,
    name                  VARCHAR(150) NOT NULL,
    cas_number            VARCHAR(20) UNIQUE,
    hazard_class          VARCHAR(50) NOT NULL DEFAULT 'none',
    quantity              DECIMAL(10,3) NOT NULL,
    unit                  VARCHAR(20) NOT NULL,
    lab_id                INT NOT NULL,
    grant_id              INT,
    storage_location      VARCHAR(100) NOT NULL,
    expiry_date           DATE NOT NULL,
    min_required_cert_id  INT,
    CONSTRAINT chk_chem_quantity CHECK (quantity >= 0),
    CONSTRAINT chk_chem_hazard_cert CHECK (
        (hazard_class = 'none' AND min_required_cert_id IS NULL)
        OR (hazard_class <> 'none' AND min_required_cert_id IS NOT NULL)
    ),
    CONSTRAINT fk_chem_lab   FOREIGN KEY (lab_id)   REFERENCES lab (lab_id),
    CONSTRAINT fk_chem_grant FOREIGN KEY (grant_id) REFERENCES research_grant (grant_id),
    CONSTRAINT fk_chem_cert  FOREIGN KEY (min_required_cert_id) REFERENCES certification (cert_id)
);

CREATE TABLE equipment_reservation (
    reservation_id  INT AUTO_INCREMENT PRIMARY KEY,
    equipment_id    INT NOT NULL,
    person_id       INT NOT NULL,
    start_time      DATETIME NOT NULL,
    end_time        DATETIME NOT NULL,
    purpose         VARCHAR(200),
    CONSTRAINT chk_reservation_time CHECK (end_time > start_time),
    CONSTRAINT fk_res_equipment FOREIGN KEY (equipment_id) REFERENCES equipment (equipment_id),
    CONSTRAINT fk_res_person    FOREIGN KEY (person_id)    REFERENCES personnel (person_id)
);

CREATE TABLE access_log (
    log_id         BIGINT AUTO_INCREMENT PRIMARY KEY,
    person_id      INT NOT NULL,
    lab_id         INT NOT NULL,
    resource_type  VARCHAR(20) NOT NULL,
    resource_id    INT,
    access_time    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    access_type    VARCHAR(20) NOT NULL,
    authorized     BOOLEAN NOT NULL,
    CONSTRAINT chk_log_resource CHECK (resource_type IN ('equipment', 'chemical', 'lab_entry')),
    CONSTRAINT chk_log_access   CHECK (access_type IN ('checkout', 'checkin', 'view', 'entry')),
    CONSTRAINT fk_log_person FOREIGN KEY (person_id) REFERENCES personnel (person_id),
    CONSTRAINT fk_log_lab    FOREIGN KEY (lab_id)    REFERENCES lab (lab_id)
);

-- ============================================================
-- 2. INDEXES
-- ============================================================

CREATE INDEX idx_equipment_lab      ON equipment (lab_id);
CREATE INDEX idx_equipment_grant    ON equipment (grant_id);
CREATE INDEX idx_chemical_lab       ON chemical_inventory (lab_id);
CREATE INDEX idx_chemical_expiry    ON chemical_inventory (expiry_date);
CREATE INDEX idx_personcert_expiry  ON personnel_certification (person_id, cert_id, expiry_date);
CREATE INDEX idx_accesslog_person   ON access_log (person_id, access_time);
CREATE INDEX idx_reservation_equip  ON equipment_reservation (equipment_id, start_time, end_time);

-- ============================================================
-- 3. VIEWS
-- ============================================================

CREATE VIEW v_active_certifications AS
SELECT pc.person_id, pc.cert_id, c.cert_name, c.hazard_class, pc.expiry_date
FROM personnel_certification pc
JOIN certification c ON c.cert_id = pc.cert_id
WHERE pc.expiry_date >= CURDATE();

CREATE VIEW v_chemicals_expiring_soon AS
SELECT chemical_id, name, lab_id, expiry_date
FROM chemical_inventory
WHERE expiry_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY);

CREATE VIEW v_grant_spend_summary AS
SELECT g.grant_id,
       g.title,
       g.budget,
       COALESCE(SUM(e.value), 0) AS equipment_spend,
       g.budget - COALESCE(SUM(e.value), 0) AS remaining_budget
FROM research_grant g
LEFT JOIN equipment e ON e.grant_id = g.grant_id
GROUP BY g.grant_id, g.title, g.budget;

-- ============================================================
-- 4. TRIGGERS
-- Trigger và procedure trong MySQL mặc định chạy với quyền của DEFINER,
-- nên role như student vẫn kiểm tra được chứng chỉ dù không có SELECT trực tiếp.
-- MySQL không cho gộp INSERT/UPDATE vào một trigger nên tách thành hai.
-- ============================================================

DELIMITER $$

-- (1) Tự tính expiry_date của chứng chỉ (BR-5)
CREATE TRIGGER trg_set_cert_expiry
BEFORE INSERT ON personnel_certification
FOR EACH ROW
BEGIN
    DECLARE v_months SMALLINT;

    SELECT valid_period_months INTO v_months
    FROM certification
    WHERE cert_id = NEW.cert_id;

    SET NEW.expiry_date = DATE_ADD(NEW.issue_date, INTERVAL v_months MONTH);
END$$

-- (2) TRIGGER AN TOÀN CỐT LÕI (BR-4)
-- Chặn dòng log tự khai authorized = 1 khi người dùng không đủ chứng chỉ.
-- Dòng log authorized = 0 vẫn được ghi để lưu vết các lần bị từ chối.
CREATE TRIGGER trg_enforce_hazmat_access
BEFORE INSERT ON access_log
FOR EACH ROW
BEGIN
    DECLARE v_hazard_class  VARCHAR(50);
    DECLARE v_required_cert INT;

    IF NEW.resource_type = 'chemical'
       AND NEW.access_type IN ('checkout', 'entry', 'view')
       AND NEW.authorized = 1 THEN

        SELECT hazard_class, min_required_cert_id
        INTO v_hazard_class, v_required_cert
        FROM chemical_inventory
        WHERE chemical_id = NEW.resource_id;

        IF v_hazard_class IS NOT NULL AND v_hazard_class <> 'none' THEN
            IF NOT EXISTS (
                SELECT 1
                FROM personnel_certification
                WHERE person_id = NEW.person_id
                  AND cert_id = v_required_cert
                  AND expiry_date >= CURDATE()
            ) THEN
                SIGNAL SQLSTATE '45000'
                    SET MESSAGE_TEXT = 'Access denied: person lacks a valid certification for this hazardous chemical';
            END IF;
        END IF;
    END IF;
END$$

-- (3) Chặn mượn hóa chất đã hết hạn (BR-8)
CREATE TRIGGER trg_block_expired_chemical
BEFORE INSERT ON access_log
FOR EACH ROW
BEGIN
    DECLARE v_expiry DATE;

    IF NEW.resource_type = 'chemical'
       AND NEW.access_type = 'checkout'
       AND NEW.authorized = 1 THEN

        SELECT expiry_date INTO v_expiry
        FROM chemical_inventory
        WHERE chemical_id = NEW.resource_id;

        IF v_expiry < CURDATE() THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Access denied: chemical has expired';
        END IF;
    END IF;
END$$

-- (4) Chặn đặt lịch thiết bị trùng giờ (BR-6)
CREATE TRIGGER trg_reservation_overlap_bi
BEFORE INSERT ON equipment_reservation
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM equipment_reservation
        WHERE equipment_id = NEW.equipment_id
          AND NEW.start_time < end_time
          AND NEW.end_time > start_time
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation overlap for this equipment';
    END IF;
END$$

CREATE TRIGGER trg_reservation_overlap_bu
BEFORE UPDATE ON equipment_reservation
FOR EACH ROW
BEGIN
    IF EXISTS (
        SELECT 1
        FROM equipment_reservation
        WHERE equipment_id = NEW.equipment_id
          AND reservation_id <> NEW.reservation_id
          AND NEW.start_time < end_time
          AND NEW.end_time > start_time
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reservation overlap for this equipment';
    END IF;
END$$

-- (5) access_log chỉ cho phép thêm mới (BR-10)
CREATE TRIGGER trg_block_access_log_update
BEFORE UPDATE ON access_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'access_log is append-only; UPDATE is not permitted';
END$$

CREATE TRIGGER trg_block_access_log_delete
BEFORE DELETE ON access_log
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'access_log is append-only; DELETE is not permitted';
END$$

-- (6) Chủ nhiệm đề tài phải là giảng viên (BR-2)
CREATE TRIGGER trg_validate_pi_bi
BEFORE INSERT ON research_grant
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);

    SELECT role INTO v_role FROM personnel WHERE person_id = NEW.pi_person_id;

    IF v_role IS NULL OR v_role <> 'faculty' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PI of a grant must have role faculty';
    END IF;
END$$

CREATE TRIGGER trg_validate_pi_bu
BEFORE UPDATE ON research_grant
FOR EACH ROW
BEGIN
    DECLARE v_role VARCHAR(20);

    SELECT role INTO v_role FROM personnel WHERE person_id = NEW.pi_person_id;

    IF v_role IS NULL OR v_role <> 'faculty' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'PI of a grant must have role faculty';
    END IF;
END$$

-- (7) Tổng giá trị thiết bị không vượt ngân sách đề tài (BR-7)
CREATE TRIGGER trg_grant_budget_bi
BEFORE INSERT ON equipment
FOR EACH ROW
BEGIN
    DECLARE v_budget DECIMAL(12,2);
    DECLARE v_spent  DECIMAL(12,2);

    IF NEW.grant_id IS NOT NULL THEN
        SELECT budget INTO v_budget FROM research_grant WHERE grant_id = NEW.grant_id;

        SELECT COALESCE(SUM(value), 0) INTO v_spent
        FROM equipment
        WHERE grant_id = NEW.grant_id;

        IF v_spent + NEW.value > v_budget THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Grant budget exceeded';
        END IF;
    END IF;
END$$

CREATE TRIGGER trg_grant_budget_bu
BEFORE UPDATE ON equipment
FOR EACH ROW
BEGIN
    DECLARE v_budget DECIMAL(12,2);
    DECLARE v_spent  DECIMAL(12,2);

    IF NEW.grant_id IS NOT NULL THEN
        SELECT budget INTO v_budget FROM research_grant WHERE grant_id = NEW.grant_id;

        SELECT COALESCE(SUM(value), 0) INTO v_spent
        FROM equipment
        WHERE grant_id = NEW.grant_id
          AND equipment_id <> NEW.equipment_id;

        IF v_spent + NEW.value > v_budget THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Grant budget exceeded';
        END IF;
    END IF;
END$$

CREATE PROCEDURE sp_request_chemical_access(
    IN  p_person_id    INT,
    IN  p_chemical_id  INT,
    IN  p_access_type  VARCHAR(20),
    OUT p_allowed      TINYINT
)
BEGIN
    DECLARE v_hazard  VARCHAR(50);
    DECLARE v_cert    INT;
    DECLARE v_expiry  DATE;
    DECLARE v_lab     INT;

    SELECT hazard_class, min_required_cert_id, expiry_date, lab_id
    INTO v_hazard, v_cert, v_expiry, v_lab
    FROM chemical_inventory
    WHERE chemical_id = p_chemical_id;

    IF v_hazard IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'chemical_id does not exist';
    END IF;

    SET p_allowed = 1;

    IF v_hazard <> 'none'
       AND p_access_type <> 'checkin'
       AND NOT EXISTS (
            SELECT 1
            FROM personnel_certification
            WHERE person_id = p_person_id
              AND cert_id = v_cert
              AND expiry_date >= CURDATE()
       ) THEN
        SET p_allowed = 0;
    END IF;

    IF p_access_type = 'checkout' AND v_expiry < CURDATE() THEN
        SET p_allowed = 0;
    END IF;

    INSERT INTO access_log (person_id, lab_id, resource_type, resource_id, access_type, authorized)
    VALUES (p_person_id, v_lab, 'chemical', p_chemical_id, p_access_type, p_allowed);
END$$

DELIMITER ;


CREATE ROLE IF NOT EXISTS 'role_admin', 'role_lab_manager', 'role_faculty',
                          'role_student', 'role_safety_officer';
                          
GRANT ALL ON labtracker.department              TO 'role_admin';
GRANT ALL ON labtracker.personnel               TO 'role_admin';
GRANT ALL ON labtracker.lab                     TO 'role_admin';
GRANT ALL ON labtracker.research_grant          TO 'role_admin';
GRANT ALL ON labtracker.certification           TO 'role_admin';
GRANT ALL ON labtracker.personnel_certification TO 'role_admin';
GRANT ALL ON labtracker.equipment               TO 'role_admin';
GRANT ALL ON labtracker.chemical_inventory      TO 'role_admin';
GRANT ALL ON labtracker.equipment_reservation   TO 'role_admin';
GRANT ALL ON labtracker.access_log              TO 'role_admin';
GRANT SELECT ON labtracker.v_active_certifications  TO 'role_admin';
GRANT SELECT ON labtracker.v_chemicals_expiring_soon TO 'role_admin';
GRANT SELECT ON labtracker.v_grant_spend_summary    TO 'role_admin';
REVOKE UPDATE, DELETE ON labtracker.access_log FROM 'role_admin';

-- LAB MANAGER
GRANT SELECT ON labtracker.department            TO 'role_lab_manager';
GRANT SELECT ON labtracker.personnel             TO 'role_lab_manager';
GRANT SELECT ON labtracker.lab                   TO 'role_lab_manager';
GRANT SELECT ON labtracker.research_grant        TO 'role_lab_manager';
GRANT SELECT ON labtracker.equipment_reservation TO 'role_lab_manager';
GRANT SELECT, INSERT, UPDATE, DELETE ON labtracker.equipment               TO 'role_lab_manager';
GRANT SELECT, INSERT, UPDATE, DELETE ON labtracker.chemical_inventory      TO 'role_lab_manager';
GRANT SELECT, INSERT, UPDATE, DELETE ON labtracker.certification           TO 'role_lab_manager';
GRANT SELECT, INSERT, UPDATE, DELETE ON labtracker.personnel_certification TO 'role_lab_manager';
GRANT INSERT ON labtracker.access_log TO 'role_lab_manager';
GRANT SELECT ON labtracker.v_chemicals_expiring_soon TO 'role_lab_manager';
GRANT SELECT ON labtracker.v_active_certifications   TO 'role_lab_manager';

-- FACULTY
GRANT SELECT ON labtracker.department          TO 'role_faculty';
GRANT SELECT ON labtracker.lab                 TO 'role_faculty';
GRANT SELECT ON labtracker.equipment           TO 'role_faculty';
GRANT SELECT ON labtracker.chemical_inventory  TO 'role_faculty';
GRANT SELECT ON labtracker.research_grant      TO 'role_faculty';
GRANT SELECT ON labtracker.certification       TO 'role_faculty';
GRANT SELECT, INSERT, UPDATE ON labtracker.equipment_reservation TO 'role_faculty';
GRANT SELECT, INSERT ON labtracker.access_log  TO 'role_faculty';
GRANT SELECT ON labtracker.v_grant_spend_summary     TO 'role_faculty';
GRANT SELECT ON labtracker.v_chemicals_expiring_soon TO 'role_faculty';
GRANT SELECT ON labtracker.v_active_certifications   TO 'role_faculty';

-- STUDENT
GRANT SELECT (equipment_id, equipment_name, category, lab_id, status)
    ON labtracker.equipment TO 'role_student';
GRANT SELECT (chemical_id, name, hazard_class, lab_id, storage_location, expiry_date)
    ON labtracker.chemical_inventory TO 'role_student';
GRANT SELECT, INSERT ON labtracker.equipment_reservation TO 'role_student';
GRANT INSERT ON labtracker.access_log TO 'role_student';
GRANT SELECT ON labtracker.v_active_certifications TO 'role_student';

-- SAFETY OFFICER
GRANT SELECT ON labtracker.access_log              TO 'role_safety_officer';
GRANT SELECT ON labtracker.personnel_certification TO 'role_safety_officer';
GRANT SELECT ON labtracker.chemical_inventory      TO 'role_safety_officer';
GRANT SELECT ON labtracker.certification           TO 'role_safety_officer';
GRANT SELECT ON labtracker.v_chemicals_expiring_soon TO 'role_safety_officer';
GRANT SELECT ON labtracker.v_active_certifications   TO 'role_safety_officer';

-- Quyền gọi procedure yêu cầu truy cập hóa chất
GRANT EXECUTE ON PROCEDURE labtracker.sp_request_chemical_access TO 'role_admin';
GRANT EXECUTE ON PROCEDURE labtracker.sp_request_chemical_access TO 'role_lab_manager';
GRANT EXECUTE ON PROCEDURE labtracker.sp_request_chemical_access TO 'role_faculty';
GRANT EXECUTE ON PROCEDURE labtracker.sp_request_chemical_access TO 'role_student';


CREATE USER IF NOT EXISTS 'app_admin'@'%'          IDENTIFIED BY 'LabPass123!';
CREATE USER IF NOT EXISTS 'app_lab_manager'@'%'    IDENTIFIED BY 'LabPass123!';
CREATE USER IF NOT EXISTS 'app_faculty'@'%'        IDENTIFIED BY 'LabPass123!';
CREATE USER IF NOT EXISTS 'app_student'@'%'        IDENTIFIED BY 'LabPass123!';
CREATE USER IF NOT EXISTS 'app_safety_officer'@'%' IDENTIFIED BY 'LabPass123!';

GRANT 'role_admin'          TO 'app_admin'@'%';
GRANT 'role_lab_manager'    TO 'app_lab_manager'@'%';
GRANT 'role_faculty'        TO 'app_faculty'@'%';
GRANT 'role_student'        TO 'app_student'@'%';
GRANT 'role_safety_officer' TO 'app_safety_officer'@'%';

SET DEFAULT ROLE 'role_admin'          TO 'app_admin'@'%';
SET DEFAULT ROLE 'role_lab_manager'    TO 'app_lab_manager'@'%';
SET DEFAULT ROLE 'role_faculty'        TO 'app_faculty'@'%';
SET DEFAULT ROLE 'role_student'        TO 'app_student'@'%';
SET DEFAULT ROLE 'role_safety_officer' TO 'app_safety_officer'@'%';
