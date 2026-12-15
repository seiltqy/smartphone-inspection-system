"""外観写真の品質チェック（暗さ・ブレ）・傷強調前処理・オフライン検出・デモ画像生成。

- `opencv-python` (`cv2` + `numpy`) がインストールされている場合は OpenCV（CLAHE + Top-Hat / Black-Hat + Laplacian分散）を使用。
- 未インストール環境でも標準搭載の `Pillow` で同等の処理が動作するデュアル実装。
"""

from __future__ import annotations

import io
import math
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFilter, ImageOps, ImageStat

try:
    import cv2  # type: ignore
    import numpy as np  # type: ignore

    HAS_OPENCV = True
except ImportError:
    cv2 = None
    np = None
    HAS_OPENCV = False


def assess_image_quality(image_path: Path) -> dict[str, Any]:
    """スライド49「暗い・ぶれた写真がある？」を自動判定する。"""
    if HAS_OPENCV:
        data = np.fromfile(str(image_path), dtype=np.uint8)
        img = cv2.imdecode(data, cv2.IMREAD_COLOR)
        if img is None:
            return {
                "quality_status": "RETAKE_NEEDED",
                "mean_brightness": 0.0,
                "sharpness": 0.0,
                "reason": "画像を読み込めませんでした",
                "engine": "opencv",
            }
        gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
        mean_b = float(np.mean(gray))
        sharpness = float(cv2.Laplacian(gray, cv2.CV_64F).var())
        engine = "opencv"
        blur_threshold = 22.0
    else:
        with Image.open(image_path) as pil_img:
            gray = pil_img.convert("L")
            # 大きすぎる画像は高速化のためリサイズして評価
            gray_eval = gray.copy()
            gray_eval.thumbnail((640, 640))
            mean_b = float(ImageStat.Stat(gray_eval).mean[0])
            lap = gray_eval.filter(
                ImageFilter.Kernel((3, 3), [0, -1, 0, -1, 4, -1, 0, -1, 0], scale=1, offset=128)
            )
            lap_std = float(ImageStat.Stat(lap).stddev[0])
            sharpness = lap_std * lap_std
            engine = "pillow"
            blur_threshold = 18.0

    reasons: list[str] = []
    if mean_b < 28.0:
        reasons.append(f"写真が暗すぎます（輝度 {mean_b:.1f}）")
    elif mean_b > 246.0:
        reasons.append(f"白飛びしています（輝度 {mean_b:.1f}）")
    if sharpness < blur_threshold:
        reasons.append(f"ぶれているかピントが合っていません（鮮鋭度 {sharpness:.1f}）")

    ok = len(reasons) == 0
    return {
        "quality_status": "ACCEPTED" if ok else "RETAKE_NEEDED",
        "mean_brightness": round(mean_b, 1),
        "sharpness": round(sharpness, 1),
        "reason": "／".join(reasons) if reasons else "品質OK",
        "engine": engine,
    }


def create_enhanced_image_bytes(image_path: Path, max_side: int = 1024) -> bytes:
    """細かい線傷（0.1mmクラス）を浮き立たせる傷強調画像（JPEG）を生成する。"""
    if HAS_OPENCV:
        data = np.fromfile(str(image_path), dtype=np.uint8)
        img = cv2.imdecode(data, cv2.IMREAD_COLOR)
        if img is not None:
            h, w = img.shape[:2]
            scale = min(1.0, max_side / max(h, w))
            if scale < 1.0:
                img = cv2.resize(img, (int(w * scale), int(h * scale)), interpolation=cv2.INTER_AREA)
            gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
            clahe = cv2.createCLAHE(clipLimit=3.0, tileGridSize=(8, 8))
            cl = clahe.apply(gray)
            kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (11, 11))
            tophat = cv2.morphologyEx(cl, cv2.MORPH_TOPHAT, kernel)
            blackhat = cv2.morphologyEx(cl, cv2.MORPH_BLACKHAT, kernel)
            combined = cv2.addWeighted(cl, 0.55, cv2.add(tophat, blackhat), 1.8, 0)
            ok, buf = cv2.imencode(".jpg", combined, [int(cv2.IMWRITE_JPEG_QUALITY), 88])
            if ok:
                return buf.tobytes()

    with Image.open(image_path) as pil_img:
        rgb = pil_img.convert("RGB")
        rgb.thumbnail((max_side, max_side))
        gray = ImageOps.autocontrast(rgb.convert("L"), cutoff=1)
        edges = gray.filter(ImageFilter.FIND_EDGES)
        enhanced = Image.blend(gray, ImageOps.autocontrast(edges), alpha=0.45).convert("RGB")
        out = io.BytesIO()
        enhanced.save(out, format="JPEG", quality=88)
        return out.getvalue()


def prepare_jpeg_bytes(image_path: Path, max_side: int = 1280) -> bytes:
    """Gemini送信・サムネイル用に適切な解像度のJPEGバイト列へ整える。"""
    with Image.open(image_path) as pil_img:
        rgb = pil_img.convert("RGB")
        rgb.thumbnail((max_side, max_side))
        out = io.BytesIO()
        rgb.save(out, format="JPEG", quality=88)
        return out.getvalue()


def detect_defects_local(image_path: Path) -> list[dict[str, Any]]:
    """APIキー未設定／オフライン時のフォールバック用ローカル傷・へこみ検出エンジン。

    スマホ本体領域（中央 15%〜85% x 10%〜90%）内で、周囲から突出した高コントラスト線分／打痕候補を
    OpenCV（またはPillow）で検出し、正規化座標（E008 defects形式）で返す。
    """
    if HAS_OPENCV:
        return _detect_defects_opencv(image_path)
    return _detect_defects_pillow(image_path)


def _detect_defects_opencv(image_path: Path) -> list[dict[str, Any]]:
    data = np.fromfile(str(image_path), dtype=np.uint8)
    img = cv2.imdecode(data, cv2.IMREAD_COLOR)
    if img is None:
        return []
    h, w = img.shape[:2]
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    blur = cv2.GaussianBlur(gray, (5, 5), 0)
    kernel = cv2.getStructuringElement(cv2.MORPH_RECT, (13, 13))
    tophat = cv2.morphologyEx(blur, cv2.MORPH_TOPHAT, kernel)
    blackhat = cv2.morphologyEx(blur, cv2.MORPH_BLACKHAT, kernel)
    diff = cv2.max(tophat, blackhat)

    # 端末中央の内側領域にマスクして背景・外枠の誤検出を抑制
    mask = np.zeros_like(diff)
    x0, x1 = int(w * 0.22), int(w * 0.78)
    y0, y1 = int(h * 0.14), int(h * 0.86)
    mask[y0:y1, x0:x1] = 255
    diff = cv2.bitwise_and(diff, mask)

    thresh_val = max(34, int(np.mean(diff[y0:y1, x0:x1]) + 3.2 * np.std(diff[y0:y1, x0:x1])))
    _, bw = cv2.threshold(diff, thresh_val, 255, cv2.THRESH_BINARY)
    bw = cv2.dilate(bw, np.ones((5, 5), np.uint8), iterations=1)
    contours, _ = cv2.findContours(bw, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)

    candidates: list[dict[str, Any]] = []
    img_area = float(w * h)
    for cnt in contours:
        bx, by, bw_px, bh_px = cv2.boundingRect(cnt)
        area = bw_px * bh_px
        if area < img_area * 0.0004 or area > img_area * 0.22:
            continue
        aspect = max(bw_px / max(bh_px, 1), bh_px / max(bw_px, 1))
        peak = float(np.max(diff[by : by + bh_px, bx : bx + bw_px]))
        conf = min(0.95, max(0.55, peak / 140.0))
        if area > img_area * 0.045 and aspect >= 2.2:
            dtype = "CRACK"
        elif aspect < 1.8 and area >= img_area * 0.0015:
            dtype = "DENT"
        else:
            dtype = "SCRATCH"
        candidates.append(
            {
                "defect_type": dtype,
                "x": round(bx / w, 7),
                "y": round(by / h, 7),
                "width": round(bw_px / w, 7),
                "height": round(bh_px / h, 7),
                "confidence": round(conf, 4),
                "note": "OpenCVローカル検出",
            }
        )
    candidates.sort(key=lambda d: d["confidence"], reverse=True)
    return candidates[:6]


def _detect_defects_pillow(image_path: Path) -> list[dict[str, Any]]:
    with Image.open(image_path) as pil_img:
        gray = pil_img.convert("L")
        work_w, work_h = 240, 320
        resized = gray.resize((work_w, work_h), Image.Resampling.BILINEAR)
        # ぼかし画像との差分で局所的な傷・打痕を抽出
        smooth = resized.filter(ImageFilter.GaussianBlur(radius=4))
        px_a = resized.load()
        px_b = smooth.load()

        # スマホ内側 ROI（外枠を避ける）
        rx0, rx1 = int(work_w * 0.26), int(work_w * 0.74)
        ry0, ry1 = int(work_h * 0.14), int(work_h * 0.86)

        diffs: list[int] = []
        diff_map = [[0] * work_w for _ in range(work_h)]
        for y in range(ry0, ry1):
            for x in range(rx0, rx1):
                d = abs(px_a[x, y] - px_b[x, y])
                diff_map[y][x] = d
                diffs.append(d)

        if not diffs:
            return []
        mean_d = sum(diffs) / len(diffs)
        var_d = sum((d - mean_d) ** 2 for d in diffs) / len(diffs)
        std_d = math.sqrt(var_d)
        threshold = max(24.0, mean_d + 3.4 * std_d)

        # 12x16 グリッド単位で異常セルを検出し連結クラスタ化
        cell_w, cell_h = 12, 12
        gx_max = work_w // cell_w
        gy_max = work_h // cell_h
        hot: dict[tuple[int, int], float] = {}
        for gy in range(gy_max):
            for gx in range(gx_max):
                cx0, cx1 = gx * cell_w, (gx + 1) * cell_w
                cy0, cy1 = gy * cell_h, (gy + 1) * cell_h
                if cx1 <= rx0 or cx0 >= rx1 or cy1 <= ry0 or cy0 >= ry1:
                    continue
                peak = 0
                hits = 0
                for y in range(max(cy0, ry0), min(cy1, ry1)):
                    for x in range(max(cx0, rx0), min(cx1, rx1)):
                        v = diff_map[y][x]
                        if v >= threshold:
                            hits += 1
                            if v > peak:
                                peak = v
                if hits >= 4:
                    hot[(gx, gy)] = float(peak)

        visited: set[tuple[int, int]] = set()
        candidates: list[dict[str, Any]] = []
        for cell in list(hot.keys()):
            if cell in visited:
                continue
            stack = [cell]
            cluster: list[tuple[int, int]] = []
            max_peak = 0.0
            while stack:
                cur = stack.pop()
                if cur in visited or cur not in hot:
                    continue
                visited.add(cur)
                cluster.append(cur)
                max_peak = max(max_peak, hot[cur])
                cx, cy = cur
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        nb = (cx + dx, cy + dy)
                        if nb in hot and nb not in visited:
                            stack.append(nb)

            min_gx = min(c[0] for c in cluster)
            max_gx = max(c[0] for c in cluster)
            min_gy = min(c[1] for c in cluster)
            max_gy = max(c[1] for c in cluster)
            bx = (min_gx * cell_w) / work_w
            by = (min_gy * cell_h) / work_h
            bw = ((max_gx - min_gx + 1) * cell_w) / work_w
            bh = ((max_gy - min_gy + 1) * cell_h) / work_h

            aspect = max(bw / max(bh, 1e-6), bh / max(bw, 1e-6))
            area = bw * bh
            if area > 0.08:
                dtype = "CRACK"
            elif aspect < 1.65 and len(cluster) >= 2:
                dtype = "DENT"
            else:
                dtype = "SCRATCH"
            conf = min(0.94, max(0.60, max_peak / 115.0))
            candidates.append(
                {
                    "defect_type": dtype,
                    "x": round(bx, 7),
                    "y": round(by, 7),
                    "width": round(bw, 7),
                    "height": round(bh, 7),
                    "confidence": round(conf, 4),
                    "note": "Pillowローカル検出",
                }
            )
        candidates.sort(key=lambda d: d["confidence"], reverse=True)
        return candidates[:5]


def generate_demo_phone_image(
    output_path: Path,
    slot_no: int,
    scenario: str = "grade_b",
) -> None:
    """撮影ボックスなしでも PC-10 / PC-21 の傷枠・撮り直し・拡大表示を確認できる見本画像を生成する。

    scenario:
      - "grade_a": 目立つ傷なしの美品
      - "grade_b": スライドPC-10見本準拠（前面横光に傷2・へこみ1、スロット7「下・上からの光」に暗くぶれた撮り直し要写真）
      - "grade_c": 画面割れ＋複数傷・へこみあり
    """
    output_path.parent.mkdir(parents=True, exist_ok=True)
    w, h = 480, 640
    is_side_light = slot_no % 2 == 0
    bg_color = (232, 236, 242) if not is_side_light else (218, 224, 234)
    img = Image.new("RGB", (w, h), bg_color)
    draw = ImageDraw.Draw(img)

    # スライドPC-10の見本通り、スロット7（下・上からの光）を暗くぶれた「撮り直し要」にする
    if scenario == "grade_b" and slot_no == 7:
        dark = Image.new("RGB", (w, h), (16, 18, 22))
        d_draw = ImageDraw.Draw(dark)
        d_draw.rounded_rectangle((110, 60, 370, 580), radius=34, fill=(22, 24, 28), outline=(30, 32, 36), width=2)
        dark = dark.filter(ImageFilter.GaussianBlur(radius=6))
        dark.save(output_path, format="JPEG", quality=85)
        return

    # スマホ筐体描画（前面/背面 vs 側面で形を変える）
    if slot_no <= 4:
        # 前面・背面
        body_fill = (32, 38, 48) if slot_no <= 2 else (56, 66, 82)
        draw.rounded_rectangle((100, 50, 380, 590), radius=38, fill=body_fill, outline=(120, 132, 150), width=4)
        # 画面の微細な枠
        draw.rounded_rectangle((112, 64, 368, 576), radius=28, fill=(24, 29, 38))
    else:
        # 上下左右の側面
        draw.rounded_rectangle((175, 60, 305, 580), radius=22, fill=(72, 82, 98), outline=(140, 152, 168), width=3)

    # シナリオ別の傷・へこみ・割れを描画
    if scenario == "grade_b" and slot_no == 2:
        # スライドPC-10見本（前面・横からの光）：傷2・へこみ1
        draw.line((150, 165, 255, 190), fill=(240, 245, 255), width=4)  # 上部の線傷
        draw.ellipse((235, 315, 295, 375), fill=(190, 200, 215), outline=(250, 250, 255), width=3)  # 中央右のへこみ
        draw.line((170, 465, 285, 482), fill=(235, 240, 250), width=4)  # 下部の線傷
    elif scenario == "grade_c" and slot_no in (1, 2, 4):
        # 割れ（大きな斜めクラック）＋傷＋へこみ
        draw.line((135, 110, 330, 420), fill=(250, 252, 255), width=5)
        draw.line((220, 240, 340, 180), fill=(245, 248, 255), width=4)
        draw.ellipse((150, 430, 220, 500), fill=(200, 210, 225), outline=(255, 255, 255), width=3)

    img.save(output_path, format="JPEG", quality=90)
