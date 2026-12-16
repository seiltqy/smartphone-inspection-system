-- 中古スマートフォン査定検査システム XAMPP MariaDB 10.4 用 DDL
-- DB設計書（E001〜E020・18テーブル、制約R01〜R14）準拠
-- ※ backend/app/android/db.py の _split_sql_script() からも直接実行できるよう単純な ; 区切りで構成

SET FOREIGN_KEY_CHECKS = 1;

-- E001: アカウント (accounts)
CREATE TABLE IF NOT EXISTS accounts (
    id INT AUTO_INCREMENT PRIMARY KEY,
    role VARCHAR(16) NOT NULL,
    display_name VARCHAR(100) NOT NULL,
    email_normalized VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME(6) NOT NULL,
    last_login_at DATETIME(6) NULL,
    UNIQUE KEY uq_accounts_email (email_normalized),
    CONSTRAINT chk_accounts_role CHECK (role IN ('INSPECTOR', 'ADMIN'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E002: 仮査定 (pre_appraisals)
CREATE TABLE IF NOT EXISTS pre_appraisals (
    id INT AUTO_INCREMENT PRIMARY KEY,
    model_name VARCHAR(100) NOT NULL,
    capacity_gb SMALLINT NOT NULL,
    color VARCHAR(100) NOT NULL,
    grade CHAR(1) NULL,
    amount_yen INT NULL,
    assessed_at DATETIME(6) NULL,
    CONSTRAINT chk_pre_appraisals_amount CHECK (amount_yen IS NULL OR amount_yen >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E003: 買取申込 (applications)
CREATE TABLE IF NOT EXISTS applications (
    id INT AUTO_INCREMENT PRIMARY KEY,
    application_no VARCHAR(32) NOT NULL,
    appraisal_id INT NOT NULL,
    applicant_name VARCHAR(100) NOT NULL,
    applicant_email VARCHAR(254) NOT NULL,
    declared_imei VARCHAR(15) NULL,
    submitted_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_applications_no (application_no),
    UNIQUE KEY uq_applications_appraisal (appraisal_id),
    CONSTRAINT fk_applications_appraisal FOREIGN KEY (appraisal_id) REFERENCES pre_appraisals(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E004: 受付端末 (received_devices)
CREATE TABLE IF NOT EXISTS received_devices (
    id INT AUTO_INCREMENT PRIMARY KEY,
    application_id INT NULL,
    received_by INT NOT NULL,
    received_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_received_devices_application (application_id),
    CONSTRAINT fk_received_devices_application FOREIGN KEY (application_id) REFERENCES applications(id),
    CONSTRAINT fk_received_devices_account FOREIGN KEY (received_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E005: 検査 (inspections)  R03: UNIQUE(device_id, id)
CREATE TABLE IF NOT EXISTS inspections (
    id INT AUTO_INCREMENT PRIMARY KEY,
    device_id INT NOT NULL,
    inspector_id INT NOT NULL,
    model_name VARCHAR(100) NULL,
    capacity_gb SMALLINT NULL,
    imei VARCHAR(15) NULL,
    serial_number VARCHAR(80) NULL,
    os_version VARCHAR(100) NULL,
    battery_pct SMALLINT NULL,
    cycle_count INT NULL,
    ai_grade CHAR(1) NULL,
    verified_grade CHAR(1) NULL,
    grade_reason VARCHAR(500) NULL,
    lock_route VARCHAR(24) NULL,
    started_at DATETIME(6) NOT NULL,
    completed_at DATETIME(6) NULL,
    UNIQUE KEY uq_inspections_device_id (device_id, id),
    CONSTRAINT fk_inspections_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_inspections_inspector FOREIGN KEY (inspector_id) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E006: 検査項目結果 (inspection_results)  R07
CREATE TABLE IF NOT EXISTS inspection_results (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inspection_id INT NOT NULL,
    item_code VARCHAR(24) NOT NULL,
    source VARCHAR(12) NOT NULL,
    result VARCHAR(16) NOT NULL,
    value_text VARCHAR(500) NULL,
    note VARCHAR(500) NULL,
    recorded_by INT NULL,
    recorded_at DATETIME(6) NOT NULL,
    KEY idx_inspection_results_lookup (inspection_id, item_code, recorded_at, id),
    CONSTRAINT chk_ir_source CHECK (source IN ('AUTO', 'WEB', 'MANUAL')),
    CONSTRAINT chk_ir_result CHECK (result IN ('PASS', 'FAIL', 'UNKNOWN', 'NA')),
    CONSTRAINT fk_ir_inspection FOREIGN KEY (inspection_id) REFERENCES inspections(id),
    CONSTRAINT fk_ir_recorded_by FOREIGN KEY (recorded_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E007: 撮影画像 (photos)  R06
CREATE TABLE IF NOT EXISTS photos (
    id INT AUTO_INCREMENT PRIMARY KEY,
    appraisal_id INT NULL,
    inspection_id INT NULL,
    slot_no SMALLINT NOT NULL,
    attempt_no SMALLINT NOT NULL,
    object_key VARCHAR(512) NOT NULL,
    quality_status VARCHAR(16) NOT NULL,
    analysis_status VARCHAR(16) NOT NULL,
    captured_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_photos_object_key (object_key),
    CONSTRAINT chk_photos_slot CHECK (slot_no BETWEEN 1 AND 12),
    CONSTRAINT chk_photos_attempt CHECK (attempt_no >= 1),
    CONSTRAINT chk_photos_owner_xor CHECK (
        (appraisal_id IS NOT NULL AND inspection_id IS NULL) OR
        (appraisal_id IS NULL AND inspection_id IS NOT NULL)
    ),
    CONSTRAINT fk_photos_appraisal FOREIGN KEY (appraisal_id) REFERENCES pre_appraisals(id),
    CONSTRAINT fk_photos_inspection FOREIGN KEY (inspection_id) REFERENCES inspections(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E008: 傷検出 (defects)
CREATE TABLE IF NOT EXISTS defects (
    id INT AUTO_INCREMENT PRIMARY KEY,
    photo_id INT NOT NULL,
    defect_type VARCHAR(16) NOT NULL,
    x DECIMAL(8,7) NOT NULL,
    y DECIMAL(8,7) NOT NULL,
    width DECIMAL(8,7) NOT NULL,
    height DECIMAL(8,7) NOT NULL,
    confidence DECIMAL(5,4) NOT NULL,
    detected_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_defects_photo FOREIGN KEY (photo_id) REFERENCES photos(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E009: 利用制限照会 (restriction_checks)  R04: UNIQUE(inspection_id, id)
CREATE TABLE IF NOT EXISTS restriction_checks (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inspection_id INT NOT NULL,
    carrier VARCHAR(50) NOT NULL,
    source VARCHAR(12) NOT NULL,
    result VARCHAR(16) NOT NULL,
    carrier_result VARCHAR(40) NULL,
    checked_by INT NULL,
    checked_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_rc_inspection_id (inspection_id, id),
    CONSTRAINT fk_rc_inspection FOREIGN KEY (inspection_id) REFERENCES inspections(id),
    CONSTRAINT fk_rc_checked_by FOREIGN KEY (checked_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E011: 在庫・最終判定 (inventory)  R03, R04, R08, R09
CREATE TABLE IF NOT EXISTS inventory (
    id INT AUTO_INCREMENT PRIMARY KEY,
    device_id INT NOT NULL,
    inspection_id INT NOT NULL,
    restriction_check_id INT NOT NULL,
    inventory_code VARCHAR(32) NOT NULL,
    buy_amount_yen INT NOT NULL,
    sell_amount_yen INT NOT NULL,
    sale_grade CHAR(1) NOT NULL,
    three_star_status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    status VARCHAR(16) NOT NULL,
    decided_by INT NOT NULL,
    decided_at DATETIME(6) NOT NULL,
    registered_at DATETIME(6) NOT NULL,
    UNIQUE KEY uq_inventory_device (device_id),
    UNIQUE KEY uq_inventory_code (inventory_code),
    CONSTRAINT chk_inv_buy CHECK (buy_amount_yen >= 0),
    CONSTRAINT chk_inv_sell CHECK (sell_amount_yen >= 0),
    CONSTRAINT chk_inv_grade CHECK (sale_grade IN ('A', 'B', 'C')),
    CONSTRAINT fk_inv_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_inv_device_insp FOREIGN KEY (device_id, inspection_id) REFERENCES inspections(device_id, id),
    CONSTRAINT fk_inv_insp_rc FOREIGN KEY (inspection_id, restriction_check_id) REFERENCES restriction_checks(inspection_id, id),
    CONSTRAINT fk_inv_decided_by FOREIGN KEY (decided_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E012: 工程別作業時間 (stage_runs)  R05, R13
CREATE TABLE IF NOT EXISTS stage_runs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inspection_id INT NULL,
    device_id INT NOT NULL,
    staff_id INT NOT NULL,
    stage_code VARCHAR(24) NOT NULL,
    started_at DATETIME(6) NOT NULL,
    finished_at DATETIME(6) NULL,
    CONSTRAINT chk_stage_runs_time CHECK (finished_at IS NULL OR finished_at >= started_at),
    CONSTRAINT fk_sr_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_sr_device_insp FOREIGN KEY (device_id, inspection_id) REFERENCES inspections(device_id, id),
    CONSTRAINT fk_sr_staff FOREIGN KEY (staff_id) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E013: 消去記録 (wipe_events)  R10: UNIQUE(device_id, id)
CREATE TABLE IF NOT EXISTS wipe_events (
    id INT AUTO_INCREMENT PRIMARY KEY,
    device_id INT NOT NULL,
    target VARCHAR(16) NOT NULL,
    result VARCHAR(16) NOT NULL,
    performed_by INT NOT NULL,
    performed_at DATETIME(6) NOT NULL,
    note VARCHAR(500) NULL,
    UNIQUE KEY uq_wipe_events_device_id (device_id, id),
    CONSTRAINT chk_we_target CHECK (target IN ('DEVICE', 'FELICA')),
    CONSTRAINT chk_we_result CHECK (result IN ('SUCCESS', 'FAIL', 'UNKNOWN')),
    CONSTRAINT fk_we_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_we_performed_by FOREIGN KEY (performed_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E014: 操作履歴 (audit_logs)  R13
CREATE TABLE IF NOT EXISTS audit_logs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    actor_id INT NULL,
    actor_type VARCHAR(16) NOT NULL,
    action_code VARCHAR(40) NOT NULL,
    target_type VARCHAR(32) NOT NULL,
    target_id INT NULL,
    outcome VARCHAR(16) NOT NULL,
    occurred_at DATETIME(6) NOT NULL,
    detail VARCHAR(500) NULL,
    CONSTRAINT fk_audit_actor FOREIGN KEY (actor_id) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E015: 検査台接続 (station_connections)  R05, R13
CREATE TABLE IF NOT EXISTS station_connections (
    id INT AUTO_INCREMENT PRIMARY KEY,
    station_code VARCHAR(32) NOT NULL,
    slot_no SMALLINT NOT NULL,
    model_name VARCHAR(100) NULL,
    capacity_gb SMALLINT NULL,
    imei VARCHAR(15) NULL,
    serial_number VARCHAR(80) NULL,
    device_id INT NULL,
    inspection_id INT NULL,
    state VARCHAR(20) NOT NULL,
    current_stage VARCHAR(24) NULL,
    connected_at DATETIME(6) NOT NULL,
    disconnected_at DATETIME(6) NULL,
    active_slot_guard SMALLINT AS (IF(disconnected_at IS NULL, slot_no, NULL)) STORED,
    UNIQUE KEY uq_station_active_slot (station_code, active_slot_guard),
    CONSTRAINT chk_sc_insp_device CHECK (inspection_id IS NULL OR device_id IS NOT NULL),
    CONSTRAINT chk_sc_time CHECK (disconnected_at IS NULL OR disconnected_at >= connected_at),
    CONSTRAINT fk_sc_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_sc_device_insp FOREIGN KEY (device_id, inspection_id) REFERENCES inspections(device_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E016: Web検査セッション (web_sessions)  R12
CREATE TABLE IF NOT EXISTS web_sessions (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inspection_id INT NOT NULL,
    token_hash VARCHAR(128) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    completed_at DATETIME(6) NULL,
    purpose VARCHAR(12) NOT NULL,
    submission_key VARCHAR(64) NULL,
    payload_hash VARCHAR(128) NULL,
    received_at DATETIME(6) NULL,
    UNIQUE KEY uq_ws_token_hash (token_hash),
    UNIQUE KEY uq_ws_submission_key (submission_key),
    CONSTRAINT chk_ws_purpose CHECK (purpose IN ('DEVICE_TEST', 'NFC')),
    CONSTRAINT chk_ws_commit_all_or_none CHECK (
        (completed_at IS NULL AND submission_key IS NULL AND payload_hash IS NULL AND received_at IS NULL) OR
        (completed_at IS NOT NULL AND submission_key IS NOT NULL AND payload_hash IS NOT NULL AND received_at IS NOT NULL)
    ),
    CONSTRAINT fk_ws_inspection FOREIGN KEY (inspection_id) REFERENCES inspections(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E017: 在庫状態変更履歴 (inventory_events)  R09
CREATE TABLE IF NOT EXISTS inventory_events (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inventory_id INT NOT NULL,
    old_status VARCHAR(16) NULL,
    new_status VARCHAR(16) NOT NULL,
    actor_id INT NOT NULL,
    occurred_at DATETIME(6) NOT NULL,
    CONSTRAINT fk_ie_inventory FOREIGN KEY (inventory_id) REFERENCES inventory(id),
    CONSTRAINT fk_ie_actor FOREIGN KEY (actor_id) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E019: 解除依頼 (unlock_requests)  R11
CREATE TABLE IF NOT EXISTS unlock_requests (
    id INT AUTO_INCREMENT PRIMARY KEY,
    inspection_id INT NOT NULL,
    request_text TEXT NOT NULL,
    note VARCHAR(1000) NULL,
    status VARCHAR(16) NOT NULL,
    channel VARCHAR(20) NULL,
    sent_at DATETIME(6) NULL,
    created_by INT NOT NULL,
    created_at DATETIME(6) NOT NULL,
    CONSTRAINT chk_ur_status CHECK (status IN ('DRAFT', 'SENT', 'RESOLVED')),
    CONSTRAINT chk_ur_sent_fields CHECK (
        (status = 'DRAFT') OR
        (status IN ('SENT', 'RESOLVED') AND channel IS NOT NULL AND sent_at IS NOT NULL)
    ),
    CONSTRAINT fk_ur_inspection FOREIGN KEY (inspection_id) REFERENCES inspections(id),
    CONSTRAINT fk_ur_created_by FOREIGN KEY (created_by) REFERENCES accounts(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E020: 初期化ジョブ (reset_jobs)  R05, R10
CREATE TABLE IF NOT EXISTS reset_jobs (
    id INT AUTO_INCREMENT PRIMARY KEY,
    device_id INT NOT NULL,
    inspection_id INT NOT NULL,
    attempt_no INT NOT NULL,
    status VARCHAR(16) NOT NULL,
    requested_by INT NOT NULL,
    started_at DATETIME(6) NULL,
    finished_at DATETIME(6) NULL,
    error_code VARCHAR(80) NULL,
    wipe_event_id INT NULL,
    active_job_guard TINYINT AS (IF(status IN ('QUEUED', 'RUNNING'), 1, NULL)) STORED,
    UNIQUE KEY uq_rj_device_attempt (device_id, attempt_no),
    UNIQUE KEY uq_rj_active_device (device_id, active_job_guard),
    CONSTRAINT chk_rj_attempt CHECK (attempt_no >= 1),
    CONSTRAINT chk_rj_status CHECK (status IN ('QUEUED', 'RUNNING', 'SUCCEEDED', 'FAILED', 'UNKNOWN')),
    CONSTRAINT chk_rj_time CHECK (finished_at IS NULL OR started_at IS NULL OR finished_at >= started_at),
    CONSTRAINT fk_rj_device FOREIGN KEY (device_id) REFERENCES received_devices(id),
    CONSTRAINT fk_rj_device_insp FOREIGN KEY (device_id, inspection_id) REFERENCES inspections(device_id, id),
    CONSTRAINT fk_rj_requested_by FOREIGN KEY (requested_by) REFERENCES accounts(id),
    CONSTRAINT fk_rj_device_wipe FOREIGN KEY (device_id, wipe_event_id) REFERENCES wipe_events(device_id, id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
