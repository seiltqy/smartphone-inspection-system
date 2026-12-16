# backend（Python / FastAPI サーバー）

検査PC上で動作し、DB・端末通信（iPhone/Android）・FeliCa・外観検査AI・フロントエンドをつなぐバックエンドサーバーです。

## セットアップ（例）

```bash
cd backend
python -m venv .venv
# Windows PowerShell の場合
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

## 起動（開発時）

```bash
uvicorn app.main:app --reload
```

## XAMPPのデータベースを使用する場合

XAMPP Control Panelから「MySQL」（実体はMariaDB 10.4）を起動してから、リポジトリルートでデータベースとテーブルを作成します。

```powershell
Copy-Item ..\.env.example ..\.env
Set-Location ..
C:\xampp\mysql\bin\mysql.exe -u root -e "CREATE DATABASE IF NOT EXISTS smartphone_inspection CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
C:\xampp\mysql\bin\mysql.exe -u root --abort-source-on-error --default-character-set=utf8mb4 smartphone_inspection -e "source db/mysql/schema.sql"
$env:DATABASE_URL = 'mysql+pymysql://root@127.0.0.1:3306/smartphone_inspection?charset=utf8mb4'
Set-Location backend
uvicorn app.main:app --reload
```

XAMPPのrootユーザーにパスワードを設定している場合は、接続URLにもURLエンコードしたパスワードを指定してください。バックエンドは環境変数を優先し、未設定ならリポジトリ直下の `.env` を読み込みます。どちらにも `DATABASE_URL` がない場合は従来のSQLiteを使用します。DDLと制約の詳細は `db/mysql/README.md` を参照してください。

## サブフォルダと担当
- `app/models/`：DBモデル定義（後藤）
- `app/ios/`：iPhone連携 `pymobiledevice3`（諏訪）
- `app/android/`：Android連携 ADB・アプリ通信（田久保）
- `app/felica/`：FeliCaリーダー `pyscard` 連携
- `app/vision/`：外観検査AI画像解析
- `app/routers/`：各画面のAPIエンドポイント
