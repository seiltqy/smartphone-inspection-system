"""Validate the XAMPP schema against the 11-entity design."""
import re
from pathlib import Path

SCHEMA = Path(__file__).resolve().parents[1] / "db/mysql/schema.sql"
EXPECTED = {
    "accounts": "id role display_name email_normalized password_hash is_active created_at last_login_at",
    "device_cases": "id received_by case_status appraisal_model_name appraisal_capacity_gb appraisal_color appraisal_grade appraisal_amount_yen appraisal_assessed_at application_no applicant_name applicant_email declared_imei submitted_at received_at",
    "inspections": "id case_id model_name capacity_gb imei serial_number os_version battery_pct cycle_count ai_grade verified_grade grade_reason lock_route started_at completed_at",
    "inspection_results": "id inspection_id record_kind item_code source result value_text note recorded_at carrier carrier_result",
    "photos": "id case_id purpose inspection_id slot_no attempt_no object_key quality_status analysis_status captured_at defects",
    "inventory": "id case_id restriction_check_id inventory_code buy_amount_yen sell_amount_yen sale_grade three_star_status status decided_at registered_at",
    "work_events": "id case_id event_type inspection_id stage_code started_at finished_at attempt_no reset_status wipe_target wipe_result performed_at error_code note",
    "audit_logs": "id actor_id actor_type action_code target_type target_id outcome occurred_at detail old_status new_status",
    "station_connections": "id case_id station_code slot_no model_name capacity_gb imei serial_number inspection_id state current_stage connected_at disconnected_at",
    "web_sessions": "id inspection_id token_hash expires_at completed_at purpose submission_key payload_hash received_at",
    "unlock_requests": "id inspection_id request_text note status channel sent_at created_at",
}


def main():
    sql = SCHEMA.read_text(encoding="utf-8")
    actual = {}
    for name, body in re.findall(r"CREATE TABLE (\w+) \((.*?)\n\) ENGINE", sql, re.S):
        actual[name] = re.findall(r"^    ([a-z]\w*) ", body, re.M)
        expected_fk_count = int(name != "accounts")
        if body.count("FOREIGN KEY (") != expected_fk_count or body.count("PRIMARY KEY (id)") != 1:
            raise SystemExit(f"Unexpected keys: {name}")
    if actual != {name: columns.split() for name, columns in EXPECTED.items()}:
        raise SystemExit("Schema columns differ from the 11-table design")
    print("OK: 11 tables, 126 logical columns, 10 foreign keys")


if __name__ == "__main__":
    main()
