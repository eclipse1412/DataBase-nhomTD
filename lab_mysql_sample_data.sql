USE labtracker;
SET NAMES utf8mb4;

-- department
INSERT INTO department (dept_id, dept_name, building) VALUES
(1, 'Khoa Hóa học', 'Tòa A1'),
(2, 'Khoa Công nghệ Sinh học', 'Tòa B2'),
(3, 'Khoa Vật lý', 'Tòa C3');

-- personnel
INSERT INTO personnel (person_id, first_name, last_name, email, role, dept_id) VALUES
(1,  'An',    'Nguyễn Văn',  'an.nv@univ.edu.vn',    'faculty',           1),
(2,  'Bình',  'Trần Thị',    'binh.tt@univ.edu.vn',  'faculty',           2),
(3,  'Cường', 'Lê Hoàng',    'cuong.lh@univ.edu.vn', 'faculty',           3),
(4,  'Đức',   'Phạm Minh',   'duc.pm@univ.edu.vn',   'postdoc',           1),
(5,  'Em',    'Võ Thị',      'em.vt@univ.edu.vn',    'grad_student',      1),
(6,  'Huy',   'Đỗ Quang',    'huy.dq@univ.edu.vn',   'grad_student',      2),
(7,  'Lâm',   'Bùi Thanh',   'lam.bt@univ.edu.vn',   'undergrad_student', 1),
(8,  'Linh',  'Hoàng Gia',   'linh.hg@univ.edu.vn',  'undergrad_student', 2),
(9,  'Phúc',  'Ngô Văn',     'phuc.nv@univ.edu.vn',  'staff',             1),
(10, 'Trang', 'Đặng Thu',    'trang.dt@univ.edu.vn', 'staff',             2);

-- certification
INSERT INTO certification (cert_id, cert_name, hazard_class, valid_period_months) VALUES
(1, 'Hazardous Chemical Handling',    'toxic',       12),
(2, 'Flammable Materials Safety',     'flammable',   24),
(3, 'Radioactive Materials Handling', 'radioactive', 12),
(4, 'Biosafety Level 2 Training',     'biohazard',   36);

-- lab
INSERT INTO lab (lab_id, lab_name, dept_id, room_number, biosafety_level) VALUES
(1, 'Phòng thí nghiệm Hóa hữu cơ',      1, 'A1-101', 1),
(2, 'Phòng thí nghiệm Hóa phân tích',   1, 'A1-205', 1),
(3, 'Phòng thí nghiệm Hóa phóng xạ',    3, 'C3-010', 2),
(4, 'Phòng thí nghiệm Sinh học phân tử', 2, 'B2-302', 2);

-- research_grant
INSERT INTO research_grant (grant_id, title, funding_agency, budget, start_date, end_date, pi_person_id) VALUES
(1, 'Tổng hợp dung môi xanh',       'NAFOSTED',                  500000.00, '2025-01-01', '2027-12-31', 1),
(2, 'Phương pháp đồng vị phóng xạ', 'Bộ Khoa học và Công nghệ', 800000.00, '2025-06-01', '2028-05-31', 3),
(3, 'Nền tảng sàng lọc CRISPR',     'NAFOSTED',                  650000.00, '2025-09-01', '2028-08-31', 2);

-- personnel_certification (expiry_date được trigger ghi đè = issue_date + valid_period_months)
INSERT INTO personnel_certification (person_id, cert_id, issue_date, expiry_date) VALUES
(1,  1, CURDATE() - INTERVAL 90  DAY, CURDATE() - INTERVAL 89  DAY),
(1,  2, CURDATE() - INTERVAL 200 DAY, CURDATE() - INTERVAL 199 DAY),
(3,  3, CURDATE() - INTERVAL 120 DAY, CURDATE() - INTERVAL 119 DAY),
(4,  1, CURDATE() - INTERVAL 60  DAY, CURDATE() - INTERVAL 59  DAY),
(5,  1, CURDATE() - INTERVAL 400 DAY, CURDATE() - INTERVAL 399 DAY),   -- ĐÃ HẾT HẠN (12 tháng)
(5,  2, CURDATE() - INTERVAL 100 DAY, CURDATE() - INTERVAL 99  DAY),
(6,  4, CURDATE() - INTERVAL 300 DAY, CURDATE() - INTERVAL 299 DAY),
(2,  4, CURDATE() - INTERVAL 150 DAY, CURDATE() - INTERVAL 149 DAY),
(9,  1, CURDATE() - INTERVAL 80  DAY, CURDATE() - INTERVAL 79  DAY),
(9,  2, CURDATE() - INTERVAL 80  DAY, CURDATE() - INTERVAL 79  DAY),
(10, 1, CURDATE() - INTERVAL 50  DAY, CURDATE() - INTERVAL 49  DAY),
(10, 3, CURDATE() - INTERVAL 50  DAY, CURDATE() - INTERVAL 49  DAY);
-- Lưu ý: person_id 7 và 8 cố ý KHÔNG có chứng chỉ nào (dùng cho test bị chặn)

-- equipment
INSERT INTO equipment (equipment_id, equipment_name, category, lab_id, grant_id, purchase_date, value, status) VALUES
(1, 'Rotary Evaporator',            'Evaporator',     1, 1,    '2025-03-15', 12500.00, 'available'),
(2, 'HPLC System',                  'Chromatography', 2, 1,    '2025-04-02', 45000.00, 'in_use'),
(3, 'Gamma Spectrometer',           'Spectrometer',   3, 2,    '2025-08-20', 78000.00, 'available'),
(4, 'Liquid Scintillation Counter', 'Counter',        3, 2,    '2025-09-10', 52000.00, 'maintenance'),
(5, 'PCR Thermal Cycler',           'Thermal Cycler', 4, 3,    '2025-10-05',  9800.00, 'available'),
(6, 'Benchtop Centrifuge',          'Centrifuge',     4, NULL, '2024-11-11',  3200.00, 'available'),
(7, 'Fume Hood Unit',               'Fume Hood',      1, NULL, '2023-05-30', 15000.00, 'retired');

-- chemical_inventory
INSERT INTO chemical_inventory
(chemical_id, name, cas_number, hazard_class, quantity, unit, lab_id, grant_id, storage_location, expiry_date, min_required_cert_id) VALUES
(1, 'Acetone',           '67-64-1',    'flammable',   20.000, 'L',   1, 1,    'Tủ F1',  CURDATE() + INTERVAL 400 DAY, 2),
(2, 'Benzene',           '71-43-2',    'toxic',        5.000, 'L',   1, 1,    'Tủ T1',  CURDATE() + INTERVAL 300 DAY, 1),
(3, 'Cesium-137 source', '10045-97-3', 'radioactive', 10.000, 'mCi', 3, 2,    'Hầm R1', CURDATE() + INTERVAL 900 DAY, 3),
(4, 'Sodium chloride',   '7647-14-5',  'none',        25.000, 'kg',  2, NULL, 'Kệ S2',  CURDATE() + INTERVAL 700 DAY, NULL),
(5, 'Formaldehyde 37%',  '50-00-0',    'toxic',        2.000, 'L',   4, 3,    'Tủ T3',  CURDATE() - INTERVAL 30  DAY, 1),   -- ĐÃ HẾT HẠN
(6, 'Ethidium bromide',  '1239-45-8',  'toxic',        0.500, 'L',   4, 3,    'Tủ T4',  CURDATE() + INTERVAL 200 DAY, 1),
(7, 'Ethanol 96%',       '64-17-5',    'flammable',   40.000, 'L',   2, 1,    'Tủ F2',  CURDATE() + INTERVAL 500 DAY, 2);

-- equipment_reservation
INSERT INTO equipment_reservation (equipment_id, person_id, start_time, end_time, purpose) VALUES
(1, 5, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '09:00:00'), TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '11:00:00'), 'Cô quay dung môi'),
(3, 3, TIMESTAMP(CURDATE() + INTERVAL 2 DAY, '13:00:00'), TIMESTAMP(CURDATE() + INTERVAL 2 DAY, '16:00:00'), 'Đo phổ gamma'),
(5, 6, TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '14:00:00'), TIMESTAMP(CURDATE() + INTERVAL 1 DAY, '17:00:00'), 'Chạy PCR');

-- access_log (lịch sử hợp lệ)
INSERT INTO access_log (person_id, lab_id, resource_type, resource_id, access_type, authorized) VALUES
(7, 1, 'lab_entry', NULL, 'entry',    1),
(5, 1, 'equipment', 1,    'checkout', 1),
(5, 1, 'equipment', 1,    'checkin',  1),
(4, 1, 'chemical',  2,    'checkout', 1),
(1, 1, 'chemical',  1,    'checkout', 1),
(3, 3, 'chemical',  3,    'checkout', 1);


SET SESSION cte_max_recursion_depth = 100000;

-- 1.600 chứng chỉ cũ (đã hết hạn) cho nhóm người không dùng trong test bị chặn
INSERT INTO personnel_certification (person_id, cert_id, issue_date, expiry_date)
WITH RECURSIVE d AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM d WHERE n < 50
)
SELECT p.person_id,
       c.cert_id,
       CURDATE() - INTERVAL (1300 + d.n) DAY,
       CURDATE() - INTERVAL (1299 + d.n) DAY
FROM personnel p
CROSS JOIN certification c
CROSS JOIN d
WHERE p.person_id IN (1, 2, 3, 4, 5, 6, 9, 10);

-- 30.000 dòng nhật ký truy cập vào phòng
INSERT INTO access_log (person_id, lab_id, resource_type, resource_id, access_time, access_type, authorized)
WITH RECURSIVE s AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM s WHERE n < 30000
)
SELECT (n % 10) + 1,
       (n % 4) + 1,
       'lab_entry',
       NULL,
       NOW() - INTERVAL n MINUTE,
       'entry',
       1
FROM s;

ANALYZE TABLE personnel_certification, access_log;
