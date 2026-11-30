USE labtracker;

SELECT e.equipment_name,
       l.lab_name,
       d.dept_name,
       COALESCE(g.title, 'Ngân sách khoa') AS funding_source,
       e.status
FROM equipment e
JOIN lab l ON l.lab_id = e.lab_id
JOIN department d ON d.dept_id = l.dept_id
LEFT JOIN research_grant g ON g.grant_id = e.grant_id
ORDER BY d.dept_name, l.lab_name;


SELECT g.grant_id,
       g.title,
       g.budget,
       COALESCE(SUM(e.value), 0) AS equipment_spend,
       ROUND(100.0 * COALESCE(SUM(e.value), 0) / g.budget, 2) AS pct_used
FROM research_grant g
LEFT JOIN equipment e ON e.grant_id = g.grant_id
GROUP BY g.grant_id, g.title, g.budget
ORDER BY pct_used DESC;


SELECT ci.chemical_id, ci.name, ci.hazard_class
FROM chemical_inventory ci
WHERE ci.hazard_class <> 'none'
  AND NOT EXISTS (
      SELECT 1
      FROM personnel_certification pc
      WHERE pc.person_id = 5
        AND pc.cert_id = ci.min_required_cert_id
        AND pc.expiry_date >= CURDATE()
  );


SELECT p.person_id, CONCAT(p.last_name, ' ', p.first_name) AS full_name, p.role
FROM personnel p
WHERE p.person_id NOT IN (
    SELECT person_id
    FROM personnel_certification
    WHERE expiry_date >= CURDATE()
);


SELECT l.lab_name,
       e.equipment_name,
       e.value,
       RANK() OVER (PARTITION BY e.lab_id ORDER BY e.value DESC) AS rank_in_lab
FROM equipment e
JOIN lab l ON l.lab_id = e.lab_id
ORDER BY l.lab_name, rank_in_lab;


SELECT CONCAT(p.last_name, ' ', p.first_name) AS full_name,
       c.cert_name,
       pc.expiry_date,
       DATEDIFF(pc.expiry_date, CURDATE()) AS days_left
FROM personnel_certification pc
JOIN personnel p ON p.person_id = pc.person_id
JOIN certification c ON c.cert_id = pc.cert_id
WHERE pc.expiry_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 1 YEAR)
ORDER BY pc.expiry_date;


SELECT l.lab_name, COUNT(*) AS hazardous_count
FROM chemical_inventory ci
JOIN lab l ON l.lab_id = ci.lab_id
WHERE ci.hazard_class <> 'none'
GROUP BY l.lab_name
HAVING COUNT(*) >= 2
ORDER BY hazardous_count DESC;


SELECT al.access_time,
       CONCAT(p.last_name, ' ', p.first_name) AS person,
       ci.name AS chemical,
       ci.hazard_class,
       al.access_type,
       al.authorized
FROM access_log al
JOIN personnel p ON p.person_id = al.person_id
JOIN chemical_inventory ci ON ci.chemical_id = al.resource_id
WHERE al.resource_type = 'chemical'
ORDER BY al.access_time DESC;

SELECT equipment_name, value
FROM equipment
WHERE value > (SELECT AVG(value) FROM equipment)
ORDER BY value DESC;

SELECT p.person_id,
       CONCAT(p.last_name, ' ', p.first_name) AS full_name,
       (SELECT COUNT(*)
        FROM personnel_certification pc
        WHERE pc.person_id = p.person_id
          AND pc.expiry_date >= CURDATE()) AS valid_certs
FROM personnel p
ORDER BY valid_certs DESC, p.person_id;

SELECT e.equipment_id,
       e.equipment_name,
       COUNT(er.reservation_id) AS bookings,
       COALESCE(SUM(TIMESTAMPDIFF(SECOND, er.start_time, er.end_time)) / 3600, 0) AS total_hours
FROM equipment e
LEFT JOIN equipment_reservation er ON er.equipment_id = e.equipment_id
GROUP BY e.equipment_id, e.equipment_name
ORDER BY total_hours DESC;

SELECT chemical_id, name, expiry_date, 'EXPIRED' AS status
FROM chemical_inventory
WHERE expiry_date < CURDATE()
UNION ALL
SELECT chemical_id, name, expiry_date, 'EXPIRING SOON' AS status
FROM chemical_inventory
WHERE expiry_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY)
ORDER BY expiry_date;


SELECT CONCAT(p.last_name, ' ', p.first_name) AS principal_investigator,
       g.title,
       COUNT(e.equipment_id) AS equipment_count,
       COALESCE(SUM(e.value), 0) AS total_value
FROM research_grant g
JOIN personnel p ON p.person_id = g.pi_person_id
LEFT JOIN equipment e ON e.grant_id = g.grant_id
GROUP BY p.person_id, p.last_name, p.first_name, g.grant_id, g.title
ORDER BY total_value DESC;

-- Q14 [CTE]: Số người hiện đủ chứng chỉ để truy cập từng hóa chất nguy hiểm
WITH valid_certs AS (
    SELECT DISTINCT person_id, cert_id
    FROM personnel_certification
    WHERE expiry_date >= CURDATE()
)
SELECT ci.name,
       ci.hazard_class,
       COUNT(v.person_id) AS certified_people
FROM chemical_inventory ci
LEFT JOIN valid_certs v ON v.cert_id = ci.min_required_cert_id
WHERE ci.hazard_class <> 'none'
GROUP BY ci.chemical_id, ci.name, ci.hazard_class
ORDER BY certified_people;
