from __future__ import annotations

STORAGE_SIZES_GB = (16, 32, 64, 128, 256, 512, 1024, 2048)

STAGE_RECEPTION = "RECEPTION"
STAGE_LOCK_CHECK = "LOCK_CHECK"
STAGE_RESET = "RESET"
STAGE_INTERNAL = "INTERNAL"
STAGE_FUNCTION_TEST = "FUNCTION_TEST"
STAGE_NFC_FELICA = "NFC_FELICA"
STAGE_APPEARANCE = "APPEARANCE"
STAGE_DECISION = "DECISION"

STAGE_LABELS = {
    STAGE_RECEPTION: "受付",
    STAGE_LOCK_CHECK: "ロック",
    STAGE_RESET: "初期化",
    STAGE_INTERNAL: "内部検査",
    STAGE_FUNCTION_TEST: "動作テスト",
    STAGE_NFC_FELICA: "NFC",
    STAGE_APPEARANCE: "外観",
    STAGE_DECISION: "判定",
}

LOCK_ROUTE_RESET = "RESET_AND_INSPECT"
LOCK_ROUTE_UNLOCK_REQUEST = "UNLOCK_REQUEST"
LOCK_ROUTE_DEFECTIVE = "DEFECTIVE"

SOURCE_AUTO = "AUTO"
SOURCE_WEB = "WEB"
SOURCE_MANUAL = "MANUAL"

RESULT_PASS = "PASS"
RESULT_FAIL = "FAIL"
RESULT_UNKNOWN = "UNKNOWN"
RESULT_NA = "NA"

VALID_RESULTS = {RESULT_PASS, RESULT_FAIL, RESULT_UNKNOWN, RESULT_NA}
VALID_SOURCES = {SOURCE_AUTO, SOURCE_WEB, SOURCE_MANUAL}

ANDROID_INSPECTION_ITEMS: dict[str, dict[str, str]] = {
    "BATTERY": {"label": "バッテリー", "category": "AUTO", "group": "device"},
    "JAILBREAK_ROOT": {"label": "改造（root化）", "category": "AUTO", "group": "security"},
    "TECH_COMPLIANCE": {"label": "技術適格（技適）", "category": "AUTO", "group": "security"},
    "ACTIVATION_LOCK": {"label": "アクティベーションロック（Google）", "category": "AUTO", "group": "security"},
    "CELLULAR_4G_LTE": {"label": "4G/LTE", "category": "AUTO", "group": "auto_test"},
    "WIFI": {"label": "Wi-Fi", "category": "AUTO", "group": "auto_test"},
    "BLUETOOTH": {"label": "Bluetooth", "category": "AUTO", "group": "auto_test"},
    "SIM_RECOGNITION": {"label": "SIM認識", "category": "AUTO", "group": "auto_test"},
    "SPEAKER": {"label": "スピーカー", "category": "AUTO", "group": "auto_test"},
    "MICROPHONE": {"label": "マイク", "category": "AUTO", "group": "auto_test"},
    "CONNECTOR": {"label": "充電端子（コネクター）", "category": "AUTO", "group": "auto_test"},
    "MDM": {"label": "MDM（遠隔管理）", "category": "AUTO", "group": "security"},
    "SIM_LOCK": {"label": "SIMロック", "category": "AUTO", "group": "security"},
    "DISPLAY_UNIFORMITY": {"label": "画面の色むら（バックライト）", "category": "WEB", "group": "web_test"},
    "LCD_CRACK": {"label": "画面割れおよびLCD", "category": "WEB", "group": "web_test"},
    "TOUCHSCREEN": {"label": "タッチスクリーン", "category": "WEB", "group": "web_test"},
    "CAMERA_REAR": {"label": "カメラ（背面）", "category": "WEB", "group": "web_test"},
    "CAMERA_FRONT": {"label": "フロントカメラ", "category": "WEB", "group": "web_test"},
    "FLASH": {"label": "フラッシュ（ライト）", "category": "WEB", "group": "web_test"},
    "POWER_BUTTON": {"label": "電源ボタン", "category": "MANUAL", "group": "manual_test"},
    "VOLUME_BUTTON": {"label": "音量ボタン", "category": "MANUAL", "group": "manual_test"},
    "HOME_BUTTON": {"label": "ホームボタン※", "category": "MANUAL", "group": "manual_test"},
    "VIBRATION": {"label": "バイブレーション", "category": "MANUAL", "group": "manual_test"},
    "PROXIMITY_SENSOR": {"label": "近接センサー", "category": "MANUAL", "group": "manual_test"},
    "EARPHONE": {"label": "イヤホン※", "category": "MANUAL", "group": "manual_test"},
    "RECEIVER": {"label": "レシーバー", "category": "MANUAL", "group": "manual_test"},
    "SILENT_SWITCH": {"label": "サイレントスイッチ", "category": "NA", "group": "na"},
    "FORCE_TOUCH": {"label": "3Dタッチ", "category": "NA", "group": "na"},
    "NFC_TAG": {"label": "NFCタグ", "category": "WEB", "group": "nfc_felica"},
    "FELICA": {"label": "FeliCa（おサイフケータイ）", "category": "FELICA", "group": "nfc_felica"},
    "APPEARANCE": {"label": "外観", "category": "VISION", "group": "appearance"},
}

MANUAL_TEST_ITEM_CODES = [
    "POWER_BUTTON",
    "VOLUME_BUTTON",
    "HOME_BUTTON",
    "VIBRATION",
    "PROXIMITY_SENSOR",
    "EARPHONE",
    "RECEIVER",
    "BLUETOOTH",
]
