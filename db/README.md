# データベース定義

**担当：後藤**

XAMPP MariaDB 用のDDLは [mysql/schema.sql](mysql/schema.sql)、導入手順は [mysql/README.md](mysql/README.md) を参照。

| ID | テーブル | 用途 |
|---|---|---|
| E001 | `accounts` | アカウント |
| E002 | `device_cases` | 査定・申込・受付 |
| E003 | `inspections` | 検査 |
| E004 | `inspection_results` | 検査結果・利用制限照会 |
| E005 | `photos` | 撮影画像・傷検出 |
| E006 | `inventory` | 在庫・最終判定 |
| E007 | `work_events` | 工程・初期化・消去記録 |
| E008 | `audit_logs` | 操作・在庫変更履歴 |
| E009 | `station_connections` | 検査台接続 |
| E010 | `web_sessions` | Web検査セッション |
| E011 | `unlock_requests` | 解除依頼 |
