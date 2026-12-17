# 中古スマートフォン検品・査定システム（Smartphone Inspection System）

中古スマートフォンの買取受付から **内部検査（Android / iPhone）・動作テスト・NFC/FeliCa確認・外観AI検査・総合判定・在庫管理** までを一気通貫で支援する Web アプリケーションおよび端末連携システムです。

大学のチーム開発プロジェクト（3名）にて開発し、主に **検査工程のコア機能（Android内部検査・Web自動テスト・iPhone統合・OpenCV＋Gemini外観検査・総合判定／在庫登録）** および **Gitリポジトリ構成・統合管理** を担当しました。

<!--
▼ スクリーンショットを載せたい場合は、GitHub上でこのREADMEを編集しながら画像をドラッグ＆ドロップすると自動で貼り付けられます。
例:
## 画面イメージ
![検査台・外観検査画面](ここに画像URL)
-->

---

## システム概要

中古スマートフォン検品センターの業務フロー（売り手の事前スキャン → 買取受付 → ロック確認・初期化 → 内部検査 → 機能テスト → 外観検査 → 総合判定・在庫登録 → 在庫・作業時間管理）を想定して設計・実装しました。

```mermaid
flowchart LR
    S["売り手スマホ<br/>事前スキャン (SC-01〜16)<br/>6面撮影・仮査定・申込"] --> R["PC受付 (PC-03〜06)<br/>USB自動読取・申込紐付・ロック確認"]
    R --> I["初期化・内部検査 (PC-18, PC-07)<br/>ADB / Kotlinアプリ / pymobiledevice3"]
    I --> W["動作テスト・NFC (PC-08〜09)<br/>スマホWeb自動検査 (WP-01〜05) / PaSoRi"]
    W --> V["外観検査 (PC-10, PC-21)<br/>6面×2光(12枚) OpenCV前処理 + Gemini AI"]
    V --> D["総合判定・在庫登録 (PC-11〜12)<br/>価格・販売等級確定・管理番号発行"]
    D --> M["管理画面 (PC-01〜02, 13, 15〜20)<br/>ホーム・在庫一覧・作業時間・ユーザー管理"]
```

---

## チーム構成と担当範囲

3名でのチーム開発において、Gitのコンフリクトを抑えるための役割別フォルダ構成の整備から、検査工程のバックエンド・フロントエンド・端末連携・画像解析まで幅広く担当しました。

| メンバー | 主な担当領域 | 具体的な実装内容 |
| :--- | :--- | :--- |
| **本人** | **検査工程コア・外観AI・全体統合・Git整備** | ・役割別モノレポ構成・Git運用ひな形の作成<br>・Android 内部検査（ADB制御・情報パース・初期化ジョブ・Kotlinコンパニオンアプリ）<br>・iPhone 検査コード（`pymobiledevice3`）のバックエンド統合・Android/iPhone共通UI化<br>・スマホ Web 自動検査（カメラ輝度/ピント/QR・全画面タッチ・Web Audio FFT 音声ループバック）<br>・外観検査エンジン（OpenCV品質チェック＆傷強調前処理・Gemini Vision API連携・にこスマ基準A/B/C自動判定・PC-10/PC-21画面）<br>・総合判定・在庫登録（PC-11/PC-12・R06〜R09業務ルール実装）<br>・大学Wi-Fi等の環境向け HTTPS トンネル／公開URL自動切替対応 |
| メンバーA | DB設計・管理画面・認証 | ・XAMPP MariaDB 10.4 用11テーブルスキーマ設計・整合性検証スクリプト<br>・ログイン認証（Argon2）・ホーム・在庫一覧・作業時間集計・ユーザー管理（PC-01/02/13/15/16〜20）・デモDB分離 |
| メンバーB | iPhone接続検証・事前スキャン | ・`pymobiledevice3` を用いた iPhone 実機情報取得スクリプト（`v1_check.py`）<br>・売り手向け事前スキャン機能（SC-01〜SC-16・価格表照合・6面割れ検出） |

---

## 技術的な工夫・アピールポイント

### 1. 学習データ不要で高精度と説明性を両立した外観検査（OpenCV ＋ Gemini ＋ ルール判定）
短期間の開発では大量のスマホ傷データセットを集めて機械学習モデルを学習させることが難しいため、処理を **3段階に役割分担** しました（`backend/app/vision/`）。

1. **OpenCV による品質チェック ＆ 傷強調前処理**
   - グレースケール平均輝度と **Laplacian 分散** により、暗い写真・白飛び・ピンボケ写真を自動で「撮り直し」判定し、無駄な API 呼び出しを防止。
   - **CLAHE（局所コントラスト強調）＋ Top-Hat / Black-Hat モルフォロジー処理** により、元画像だけでは見逃しやすい微細な線傷を浮き立たせた強調画像を生成。
2. **Gemini Vision API（`gemini-2.5-flash`）への 2 枚同時入力**
   - 「元の写真」と「OpenCV 傷強調画像」の 2 枚をセットで渡し、ホコリ・指紋・反射・ロゴを除外して本物の `SCRATCH`（傷）・`DENT`（へこみ）・`CRACK`（割れ）のみを正規化座標（`0.0〜1.0`）付き JSON で抽出。
   - API キー未設定やオフライン環境では **OpenCV マルチスケール検出へ自動フォールバック** するため、どの環境でも止まらず動作。
3. **ルールベースの等級計算（A / B / C）**
   - AI に等級そのものを決めさせず、検出された不良の件数・面積・割れ有無をもとにプログラムで一貫して等級を算出。検査員が手動変更する場合は変更理由の入力を必須化。

### 2. Android / iPhone 共通の検査フローと自動判定 Web 検査
- PC に接続された端末を **ADB（Android）** と **pymobiledevice3（iPhone）** で同時スキャンし、OS を自動判別して同一の PC UI から検査可能にしました。
- Web 検査画面（`frontend/web-test/`）では、ブラウザ標準 API のみで **カメラ映像・ピント・ライト・QR読取**、**全画面エッジトゥエッジのタッチ網羅判定**、**Web Audio API（1000Hz / 1600Hz 発振＋マイク入力 FFT SNR解析）による音声ループバック自動判定** を実装しました。

### 3. 環境差を吸収する設計と自動テスト
- `.env` に `DATABASE_URL` を設定すれば **XAMPP MariaDB 10.4**、未設定なら **SQLite** へ自動切替し、ビルド不要の Vanilla JS と合わせて誰でも数分で起動可能にしました。
- PC-08 / PC-09 の QR コード発行は `PUBLIC_BASE_URL` および `X-Forwarded-Proto` / `X-Forwarded-Host` に対応し、大学 Wi-Fi 等で端末間通信が遮断される環境でも HTTPS トンネル経由で実機スマホからそのままカメラ・音声検査まで実行できます。
- `pytest` による **29本の統合自動テスト** で、全検査フロー・DB制約（R06〜R11）・事前スキャン・認証・作業時間集計の動作を継続的に検証しました。

---

## 使用技術スタック

| カテゴリ | 使用技術・ライブラリ |
| :--- | :--- |
| **バックエンド** | Python 3.12 / FastAPI / Uvicorn / Pydantic / httpx / argon2-cffi |
| **フロントエンド** | HTML5 / CSS3 / Vanilla JavaScript / MediaDevices API / BarcodeDetector / Web Audio API |
| **画像処理・AI** | OpenCV (`opencv-python`) / NumPy / Google Gemini Vision API (`gemini-2.5-flash`) |
| **端末連携** | ADB (Android Debug Bridge) / Kotlin (Android SDK) / `pymobiledevice3` (iPhone) / `pyscard` (FeliCa・PaSoRi) |
| **データベース** | MariaDB 10.4 (XAMPP・PyMySQL) / SQLite 3（開発・デモ用自動フォールバック） |
| **テスト・検証** | pytest / httpx (`ASGITransport`) / 自作スキーマ整合性チェッカー |

---

## ディレクトリ構成

```text
.
├── backend/
│   ├── app/
│   │   ├── main.py            # FastAPI エントリーポイント（通常系・デモ系・事前スキャン統合）
│   │   ├── android/           # 検査コアAPI・DB層・ADB制御・FeliCa連携・管理者認証
│   │   ├── ios/               # iPhone連携クライアント（pymobiledevice3）
│   │   ├── vision/            # 外観検査（OpenCV前処理・Gemini Vision・A/B/C等級判定）
│   │   └── prescan/           # 売り手向け事前スキャンAPI・価格表照合
│   ├── tests/                 # 自動テスト一式（計29件）
│   └── requirements.txt
├── android-app/               # Android 内部検査用 Kotlin コンパニオンアプリ
├── frontend/
│   ├── pc/                    # 検査員・管理者用 PC画面（PC-01〜PC-21）
│   ├── web-test/              # 検査端末側 Web自動検査画面（WP-01〜WP-05）
│   └── seller/                # 売り手側 事前スキャン画面（SC-01〜SC-16）
├── db/mysql/                  # XAMPP MariaDB 10.4 用 11テーブルDDL
├── scripts/                   # ADB検証・MySQLスキーマ整合性チェッカー
├── .env.example               # 環境変数設定サンプル（DB / Gemini / 公開URL）
└── start_server.bat           # Windows 起動用バッチ
```

---

## ローカル起動・動作確認手順

DB の事前構築やフロントエンドのビルドなしで、以下の手順だけですぐに動作確認できます（未設定時は SQLite ＋ OpenCV ローカルモードで自動起動します）。

### 1. 依存パッケージのインストール
```powershell
git clone https://github.com/seiltqy/smartphone-inspection-system.git
cd smartphone-inspection-system\backend
python -m pip install fastapi uvicorn opencv-python httpx argon2-cffi
```
> ※ XAMPP MariaDB を使う場合は `pymysql`、実機 iPhone 接続時は `pymobiledevice3`、PaSoRi 接続時は `pyscard` を追加してください。

### 2. サーバーの起動
```powershell
python -m uvicorn app.main:app --app-dir . --host 0.0.0.0 --port 8000 --proxy-headers --forwarded-allow-ips="*"
```

### 3. ブラウザで開く
- **PC 管理・検査画面（PC-01〜PC-21）**：`http://127.0.0.1:8000/pc/index.html`
  - **通常ログイン（SQLite 既定アカウント）**：メール `jiro@example.com` ／ パスワード `demo-admin-password`
  - **入力なしで試す場合**：ログイン画面の **「デモ版スキップ」** をクリック
- **売り手 事前スキャン画面（SC-01〜SC-16）**：`http://127.0.0.1:8000/seller/`

> **実機端末なしでの動作確認**：PC-03（検査台）の **「デモAndroid追加」「デモiPhone追加」** と、PC-10（外観検査）の **「デモ12枚一括撮影」** を使うことで、実機スマホがなくても受付から在庫登録・管理画面反映まで全工程を確認できます。

### Gemini Vision API / XAMPP MariaDB を使う場合（任意）
ルート直下の `.env.example` を `.env` にコピーし、必要な項目を設定してサーバーを再起動してください。
- `GEMINI_API_KEY`：外観検査（PC-10）で **OpenCV ＋ Gemini Vision** の高精度解析を有効化
- `DATABASE_URL`：XAMPP MariaDB（`db/mysql/schema.sql` 適用済み）へ接続
- `PUBLIC_BASE_URL`：Cloudflare Tunnel / VS Code ポート転送の HTTPS URL を設定し、スマホ用 QR コードへ自動反映

---

## 自動テストの実行

```powershell
python -m pip install pytest
pytest -v backend/tests
```
