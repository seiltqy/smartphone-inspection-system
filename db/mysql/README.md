# XAMPP MariaDB 10.4 用データベース定義

DB設計書（18テーブル `E001`〜`E020`、制約ルール `R01`〜`R14`）に対応した MariaDB 10.4 用DDLです。

## セットアップ手順
1. XAMPP Control Panel で **MySQL** を起動する
2. データベース作成＆スキーマ投入：
   ```powershell
   Copy-Item .env.example .env
   C:\xampp\mysql\bin\mysql.exe -u root -e "CREATE DATABASE IF NOT EXISTS smartphone_inspection CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
   Get-Content -Raw db\mysql\schema.sql | C:\xampp\mysql\bin\mysql.exe -u root smartphone_inspection
   ```
3. `.env` ファイルの `DATABASE_URL` の先頭 `#` を外して有効化する：
   ```env
   DATABASE_URL=mysql+pymysql://root@127.0.0.1:3306/smartphone_inspection?charset=utf8mb4
   ```
4. `pip install pymysql` を実行してバックエンドを起動すると、自動で XAMPP MariaDB に接続します。
   （`DATABASE_URL` が未設定の場合は従来の開発用 SQLite に自動フォールバックします）
