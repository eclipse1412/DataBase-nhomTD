from flask import Flask, render_template, request, redirect, url_for, flash
import mysql.connector
from mysql.connector import Error

app = Flask(__name__)
app.secret_key = 'labtracker_secret_key'

# Cấu hình kết nối MySQL (Đổi mật khẩu của bạn ở đây)
DB_CONFIG = {
    'host': '127.0.0.1',
    'port': 3306,
    'user': 'app_admin',
    'password': 'LabPass123!',
    'database': 'labtracker'
}

def get_db_connection():
    return mysql.connector.connect(**DB_CONFIG)

@app.route('/')
def index():
    conn = get_db_connection()
    cursor = conn.cursor(dictionary=True)

    # 1. Danh sách thiết bị & hóa chất
    cursor.execute("""
        SELECT e.equipment_id, e.equipment_name, e.category, l.lab_name, e.status, e.value
        FROM equipment e JOIN lab l ON e.lab_id = l.lab_id
        ORDER BY e.equipment_id
    """)
    equipments = cursor.fetchall()

    cursor.execute("""
        SELECT chemical_id, name, hazard_class, quantity, unit, expiry_date
        FROM chemical_inventory ORDER BY chemical_id
    """)
    chemicals = cursor.fetchall()

    # Danh sách nhân sự để chọn trong form
    cursor.execute("SELECT person_id, CONCAT(last_name, ' ', first_name) AS full_name, role FROM personnel")
    personnel = cursor.fetchall()

    # 2. Lịch đặt thiết bị hiện tại
    cursor.execute("""
        SELECT r.reservation_id, e.equipment_name, CONCAT(p.last_name, ' ', p.first_name) AS person,
               r.start_time, r.end_time, r.purpose
        FROM equipment_reservation r
        JOIN equipment e ON r.equipment_id = e.equipment_id
        JOIN personnel p ON r.person_id = p.person_id
        ORDER BY r.start_time DESC LIMIT 10
    """)
    reservations = cursor.fetchall()

    # 3. Nhật ký truy cập hóa chất gần nhất (để thấy dòng authorized = 0 hoặc 1)
    cursor.execute("""
        SELECT a.log_id, a.access_time, CONCAT(p.last_name, ' ', p.first_name) AS person,
               c.name AS chemical_name, a.access_type, a.authorized
        FROM access_log a
        JOIN personnel p ON a.person_id = p.person_id
        JOIN chemical_inventory c ON a.resource_id = c.chemical_id
        WHERE a.resource_type = 'chemical'
        ORDER BY a.log_id DESC LIMIT 10
    """)
    logs = cursor.fetchall()

    # 4. Báo cáo từ View có sẵn trong DDL
    cursor.execute("SELECT * FROM v_grant_spend_summary")
    grants = cursor.fetchall()

    cursor.execute("SELECT * FROM v_chemicals_expiring_soon")
    expiring = cursor.fetchall()

    cursor.close()
    conn.close()

    return render_template('index.html',
                           equipments=equipments, chemicals=chemicals,
                           personnel=personnel, reservations=reservations,
                           logs=logs, grants=grants, expiring=expiring)

# Chức năng 2: Đặt lịch thiết bị (Test Trigger trg_reservation_overlap_bi)
@app.route('/reserve', methods=['POST'])
def reserve():
    equipment_id = request.form['equipment_id']
    person_id = request.form['person_id']
    start_time = request.form['start_time'].replace('T', ' ')
    end_time = request.form['end_time'].replace('T', ' ')
    purpose = request.form['purpose']

    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        cursor.execute("""
            INSERT INTO equipment_reservation (equipment_id, person_id, start_time, end_time, purpose)
            VALUES (%s, %s, %s, %s, %s)
        """, (equipment_id, person_id, start_time, end_time, purpose))
        conn.commit()
        flash('✅ Đặt lịch thiết bị thành công!', 'success')
    except Error as e:
        conn.rollback()
        # Hiển thị trực tiếp thông báo lỗi từ Trigger MySQL
        flash(f'❌ MySQL Trigger chặn lại: {e.msg}', 'danger')
    finally:
        cursor.close()
        conn.close()

    return redirect(url_for('index'))

# Chức năng 3: Yêu cầu truy cập hóa chất (Gọi Stored Procedure sp_request_chemical_access)
@app.route('/request_chemical', methods=['POST'])
def request_chemical():
    person_id = int(request.form['person_id'])
    chemical_id = int(request.form['chemical_id'])
    access_type = request.form['access_type']

    conn = get_db_connection()
    cursor = conn.cursor()
    try:
        # Tham số thứ 4 là OUT parameter (p_allowed)
        result_args = cursor.callproc('sp_request_chemical_access', [person_id, chemical_id, access_type, 0])
        conn.commit()
        p_allowed = result_args[3]

        if p_allowed == 1:
            flash('✅ ĐƯỢC PHÉP TRUY CẬP (authorized = 1). Đã ghi nhận vào access_log.', 'success')
        else:
            flash('🚫 BỊ TỪ CHỐI TRUY CẬP (authorized = 0) do thiếu chứng chỉ hoặc hóa chất hết hạn! Hệ thống vẫn đã ghi vết vào access_log.', 'warning')
    except Error as e:
        conn.rollback()
        flash(f'❌ Lỗi hệ thống: {e.msg}', 'danger')
    finally:
        cursor.close()
        conn.close()

    return redirect(url_for('index'))

if __name__ == '__main__':
    app.run(debug=True)