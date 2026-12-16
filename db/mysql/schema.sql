-- 11-table design for XAMPP MariaDB 10.4. Import into an empty database.
SET NAMES utf8mb4;
SET time_zone = '+00:00';

-- E001 アカウント
CREATE TABLE accounts (
    id INT NOT NULL AUTO_INCREMENT,
    role VARCHAR(16) NOT NULL DEFAULT 'ADMIN',
    display_name VARCHAR(100) NOT NULL,
    email_normalized VARCHAR(254) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    is_active BOOLEAN NOT NULL,
    created_at DATETIME(6) NOT NULL,
    last_login_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    UNIQUE (email_normalized),
    CHECK (BINARY role = 'ADMIN')
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E002 査定・申込・受付
CREATE TABLE device_cases (
    id INT NOT NULL AUTO_INCREMENT,
    received_by INT NULL,
    case_status VARCHAR(16) NOT NULL,
    appraisal_model_name VARCHAR(100) NULL,
    appraisal_capacity_gb SMALLINT NULL,
    appraisal_color VARCHAR(100) NULL,
    appraisal_grade CHAR(1) NULL,
    appraisal_amount_yen INTEGER NULL,
    appraisal_assessed_at DATETIME(6) NULL,
    application_no VARCHAR(32) NULL,
    applicant_name VARCHAR(100) NULL,
    applicant_email VARCHAR(254) NULL,
    declared_imei VARCHAR(15) NULL,
    submitted_at DATETIME(6) NULL,
    received_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (received_by) REFERENCES accounts (id),
    UNIQUE (application_no),
    CHECK (case_status IN ('DRAFT','APPLIED','RECEIVED')),
    CHECK (case_status <> 'DRAFT' OR (appraisal_model_name IS NOT NULL AND appraisal_capacity_gb IS NOT NULL AND appraisal_color IS NOT NULL)),
    CHECK ((application_no IS NULL AND applicant_name IS NULL AND applicant_email IS NULL AND submitted_at IS NULL AND case_status <> 'APPLIED') OR (application_no IS NOT NULL AND applicant_name IS NOT NULL AND applicant_email IS NOT NULL AND submitted_at IS NOT NULL)),
    CHECK (case_status <> 'RECEIVED' OR (received_by IS NOT NULL AND received_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E003 検査
CREATE TABLE inspections (
    id INT NOT NULL AUTO_INCREMENT,
    case_id INT NOT NULL,
    model_name VARCHAR(100) NULL,
    capacity_gb SMALLINT NULL,
    imei VARCHAR(15) NULL,
    serial_number VARCHAR(80) NULL,
    os_version VARCHAR(100) NULL,
    battery_pct SMALLINT NULL,
    cycle_count INTEGER NULL,
    ai_grade CHAR(1) NULL,
    verified_grade CHAR(1) NULL,
    grade_reason VARCHAR(500) NULL,
    lock_route VARCHAR(24) NULL,
    started_at DATETIME(6) NOT NULL,
    completed_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (case_id) REFERENCES device_cases (id),
    CHECK (verified_grade IS NULL OR ai_grade IS NULL OR verified_grade = ai_grade OR NULLIF(TRIM(grade_reason),'') IS NOT NULL)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E004 検査結果・利用制限照会
CREATE TABLE inspection_results (
    id INT NOT NULL AUTO_INCREMENT,
    inspection_id INT NOT NULL,
    record_kind VARCHAR(16) NOT NULL,
    item_code VARCHAR(24) NULL,
    source VARCHAR(12) NOT NULL,
    result VARCHAR(16) NOT NULL,
    value_text VARCHAR(500) NULL,
    note VARCHAR(500) NULL,
    recorded_at DATETIME(6) NOT NULL,
    carrier VARCHAR(50) NULL,
    carrier_result VARCHAR(40) NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (inspection_id) REFERENCES inspections (id),
    CHECK ((record_kind='ITEM' AND item_code IS NOT NULL AND source IN ('AUTO','WEB','MANUAL') AND result IN ('PASS','FAIL','UNKNOWN','NA')) OR (record_kind='RESTRICTION' AND item_code IS NULL AND carrier IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E005 撮影画像・傷検出
CREATE TABLE photos (
    id INT NOT NULL AUTO_INCREMENT,
    case_id INT NOT NULL,
    purpose VARCHAR(16) NOT NULL,
    inspection_id INT NULL,
    slot_no SMALLINT NOT NULL,
    attempt_no SMALLINT NOT NULL,
    object_key VARCHAR(512) NOT NULL,
    quality_status VARCHAR(16) NOT NULL,
    analysis_status VARCHAR(16) NOT NULL,
    captured_at DATETIME(6) NOT NULL,
    defects JSON NOT NULL DEFAULT '[]',
    _accepted_inspection INT AS (IF(quality_status='ACCEPTED',IFNULL(inspection_id,0),NULL)) PERSISTENT INVISIBLE,
    PRIMARY KEY (id),
    FOREIGN KEY (case_id) REFERENCES device_cases (id),
    UNIQUE (object_key),
    CHECK ((purpose='APPRAISAL' AND inspection_id IS NULL) OR (purpose='INSPECTION' AND inspection_id IS NOT NULL)),
    CHECK (slot_no BETWEEN 1 AND 12 AND attempt_no >= 1),
    CHECK (JSON_VALID(defects) AND JSON_TYPE(defects)='ARRAY'),
    UNIQUE (purpose,case_id,slot_no,_accepted_inspection)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E006 在庫・最終判定
CREATE TABLE inventory (
    id INT NOT NULL AUTO_INCREMENT,
    case_id INT NOT NULL,
    restriction_check_id INT NOT NULL,
    inventory_code VARCHAR(32) NOT NULL,
    buy_amount_yen INTEGER NOT NULL,
    sell_amount_yen INTEGER NOT NULL,
    sale_grade CHAR(1) NOT NULL,
    three_star_status VARCHAR(16) NOT NULL DEFAULT 'PENDING',
    status VARCHAR(16) NOT NULL,
    decided_at DATETIME(6) NOT NULL,
    registered_at DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (case_id) REFERENCES device_cases (id),
    UNIQUE (case_id),
    UNIQUE (inventory_code),
    CHECK (buy_amount_yen >= 0 AND sell_amount_yen >= 0 AND sale_grade IN ('A','B','C'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E007 工程・初期化・消去記録
CREATE TABLE work_events (
    id INT NOT NULL AUTO_INCREMENT,
    case_id INT NOT NULL,
    event_type VARCHAR(16) NOT NULL,
    inspection_id INT NULL,
    stage_code VARCHAR(32) NULL,
    started_at DATETIME(6) NULL,
    finished_at DATETIME(6) NULL,
    attempt_no INT NULL,
    reset_status VARCHAR(16) NULL,
    wipe_target VARCHAR(16) NULL,
    wipe_result VARCHAR(16) NULL,
    performed_at DATETIME(6) NULL,
    error_code VARCHAR(32) NULL,
    note TEXT NULL,
    _active_reset INT AS (IF(event_type='RESET' AND reset_status IN ('QUEUED','RUNNING'),1,NULL)) PERSISTENT INVISIBLE,
    _reset_attempt INT AS (IF(event_type='RESET',attempt_no,NULL)) PERSISTENT INVISIBLE,
    PRIMARY KEY (id),
    FOREIGN KEY (case_id) REFERENCES device_cases (id),
    UNIQUE (case_id,_active_reset),
    UNIQUE (case_id,_reset_attempt),
    CHECK (finished_at IS NULL OR started_at IS NULL OR finished_at >= started_at),
    CHECK ((event_type='STAGE' AND stage_code IS NOT NULL AND started_at IS NOT NULL) OR (event_type='RESET' AND inspection_id IS NOT NULL AND attempt_no IS NOT NULL AND attempt_no >= 1 AND reset_status IS NOT NULL AND reset_status IN ('QUEUED','RUNNING','SUCCEEDED','FAILED','UNKNOWN') AND wipe_target IS NOT NULL AND wipe_target='DEVICE') OR (event_type='WIPE' AND wipe_target IS NOT NULL AND wipe_target IN ('DEVICE','FELICA') AND wipe_result IS NOT NULL AND wipe_result IN ('SUCCESS','FAIL','UNKNOWN') AND performed_at IS NOT NULL)),
    CHECK (event_type <> 'RESET' OR reset_status IN ('QUEUED','RUNNING') OR (performed_at IS NOT NULL AND wipe_result IS NOT NULL AND wipe_result=CASE reset_status WHEN 'SUCCEEDED' THEN 'SUCCESS' WHEN 'FAILED' THEN 'FAIL' ELSE 'UNKNOWN' END))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E008 操作・在庫変更履歴
CREATE TABLE audit_logs (
    id INT NOT NULL AUTO_INCREMENT,
    actor_id INT NULL,
    actor_type VARCHAR(16) NOT NULL,
    action_code VARCHAR(40) NOT NULL,
    target_type VARCHAR(32) NOT NULL,
    target_id INT NULL,
    outcome VARCHAR(16) NOT NULL,
    occurred_at DATETIME(6) NOT NULL,
    detail VARCHAR(500) NULL,
    old_status VARCHAR(16) NULL,
    new_status VARCHAR(16) NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (actor_id) REFERENCES accounts (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E009 検査台接続
CREATE TABLE station_connections (
    id INT NOT NULL AUTO_INCREMENT,
    case_id INT NULL,
    station_code VARCHAR(32) NOT NULL,
    slot_no SMALLINT NOT NULL,
    model_name VARCHAR(100) NULL,
    capacity_gb SMALLINT NULL,
    imei VARCHAR(15) NULL,
    serial_number VARCHAR(80) NULL,
    inspection_id INT NULL,
    state VARCHAR(20) NOT NULL,
    current_stage VARCHAR(24) NULL,
    connected_at DATETIME(6) NOT NULL,
    disconnected_at DATETIME(6) NULL,
    _active_slot INT AS (IF(disconnected_at IS NULL,1,NULL)) PERSISTENT INVISIBLE,
    PRIMARY KEY (id),
    FOREIGN KEY (case_id) REFERENCES device_cases (id),
    UNIQUE (station_code,slot_no,_active_slot)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E010 Web検査セッション
CREATE TABLE web_sessions (
    id INT NOT NULL AUTO_INCREMENT,
    inspection_id INT NOT NULL,
    token_hash VARCHAR(128) NOT NULL,
    expires_at DATETIME(6) NOT NULL,
    completed_at DATETIME(6) NULL,
    purpose VARCHAR(12) NOT NULL,
    submission_key VARCHAR(64) NULL,
    payload_hash VARCHAR(128) NULL,
    received_at DATETIME(6) NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (inspection_id) REFERENCES inspections (id),
    UNIQUE (token_hash),
    UNIQUE (submission_key),
    CHECK (purpose IN ('DEVICE_TEST','NFC')),
    CHECK ((completed_at IS NULL AND submission_key IS NULL AND payload_hash IS NULL AND received_at IS NULL) OR (completed_at IS NOT NULL AND submission_key IS NOT NULL AND payload_hash IS NOT NULL AND received_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- E011 解除依頼
CREATE TABLE unlock_requests (
    id INT NOT NULL AUTO_INCREMENT,
    inspection_id INT NOT NULL,
    request_text TEXT NOT NULL,
    note VARCHAR(1000) NULL,
    status VARCHAR(16) NOT NULL,
    channel VARCHAR(20) NULL,
    sent_at DATETIME(6) NULL,
    created_at DATETIME(6) NOT NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (inspection_id) REFERENCES inspections (id),
    CHECK (status IN ('DRAFT','SENT','RESOLVED')),
    CHECK (status='DRAFT' OR (channel IS NOT NULL AND sent_at IS NOT NULL))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
