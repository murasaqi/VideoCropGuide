# VideoCropGuide

16:9（1920×1080）ソースをマルチアスペクトに展開するときの **センタークロップ・ガイド**。  
Penpot ワイヤーフレーム、透過 PNG レイヤー、レイヤー別 PSD の三形態を同梱しています。

## クロップ一覧

| # | フォーマット | アスペクト比 | クロップ寸法 | 残存面積 | 主な用途 | カラー |
|---|---|---|---|---|---|---|
| 1 | Cinemascope       | 2.39:1  | 1920×803  | 74.4% | Theatrical / Netflix scope          | `#E8B547` |
| 2 | 9:16 Vertical     | 9:16    | 608×1080  | 31.7% | TikTok / YouTube Shorts / IG Reels  | `#FF3B5C` |
| 3 | IG Feed Square    | 1:1     | 1080×1080 | 56.3% | Instagram Feed (square)             | `#9B59B6` |
| 4 | IG Feed Portrait  | 4:5     | 864×1080  | 45.0% | Instagram Feed (portrait)           | `#E91E63` |
| 5 | IG Feed Landscape | 1.91:1  | 1920×1005 | 93.1% | Instagram Feed (landscape)          | `#3897F0` |

すべて中央寄せ（center-anchored）が前提。実書き出し時は素材に応じて位置調整可。

## ファイル構成

```
VideoCropGuide/
├── generate_guide.ps1            # Penpot v2.11 用 .pen を生成する PowerShell
├── export_layers.ps1             # 各クロップを 1920x1080 透過 PNG に書き出す
├── build_psd.py                  # 各クロップを独立レイヤーにした PSD を生成
├── video_crop_guide.pen          # Penpot にインポート可能なワイヤーフレーム
├── video_crop_guide.pdf          # 上記の PDF プレビュー
├── video_crop_guide_layers.psd   # 6 レイヤー PSD（各クロップを On/Off 切替可）
└── layers/
    ├── 01_cinemascope_2.39x1.png
    ├── 02_vertical_9x16.png
    ├── 03_ig_square_1x1.png
    ├── 04_ig_portrait_4x5.png
    ├── 05_ig_landscape_1.91x1.png
    └── all_overlays.png          # 全クロップ枠を重ねた 1 枚（マスクなし）
```

## 用途別の使い方

### A) Penpot で確認・編集する

1. Penpot を開き、`video_crop_guide.pen` をインポート
2. マスター（全クロップ重ね）、凡例、各クロップの詳細フレームが配置されている

### B) 動画編集ソフトで素材の上にオーバーレイする

`layers/*.png` は 1920×1080 の透過 PNG。

- **個別 PNG**（`01_…` ～ `05_…`）: クロップ範囲の外側を約 60% 黒でマスクし、枠とラベルを描画。**カットされる領域が一目で分かる**ため、構図のチェック用に最適。
- **`all_overlays.png`**: マスクなしで枠とラベルのみ重ねた 1 枚。**安全圏を同時確認**したい時にどうぞ。

DaVinci Resolve / Premiere / After Effects 等で、素材映像の上のレイヤー（V2 など）に配置するだけ。

### C) Photoshop でレイヤーをトグル

`video_crop_guide_layers.psd` を Photoshop で開くと、以下 6 レイヤー（下から）が含まれます:

1. `background_16x9_source_placeholder` — 参照用グレー背景
2. `cinemascope_2.39x1`
3. `vertical_9x16`
4. `ig_square_1x1`
5. `ig_portrait_4x5`
6. `ig_landscape_1.91x1`

クロップレイヤーは枠＋ラベルのみで構成（マスク無し）。複数 ON にしても画面が暗くならず、必要なクロップだけ表示できます。

## 再生成

数値や色を変更したい場合は各スクリプトを編集して再実行してください。

### Penpot ファイル

```powershell
pwsh -File .\generate_guide.ps1
```

### 透過 PNG レイヤー

```powershell
pwsh -File .\export_layers.ps1
```

### レイヤー別 PSD

依存導入（初回のみ）:

```powershell
python -m pip install --user pytoshop Pillow numpy
```

生成:

```powershell
python .\build_psd.py
```

> Windows / Python 3.13 では `pytoshop` の Cython PackBits がビルドされない場合があり、`build_psd.py` は pure-Python の PackBits 実装を起動時に差し込みます（追加作業不要）。

## ライセンス

未指定（リクエストがあれば追加します）。
