#!/usr/bin/env python3
"""Generates every texture in yamanoze-line (ads, fabrics, floor, facades, ground...).

Usage:  python3 tools/gen_textures.py   (needs Pillow; uses the project's OFL fonts)
All brands on the ads are fictional. Output is original work released with the project.
"""
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "assets", "textures")
FONT_BOLD = os.path.join(ROOT, "assets", "fonts", "MPLUSRounded1c-ExtraBold.ttf")
FONT_MED = os.path.join(ROOT, "assets", "fonts", "MPLUSRounded1c-Medium.ttf")
os.makedirs(OUT, exist_ok=True)
rnd = random.Random(42)


def font(size, bold=True):
    return ImageFont.truetype(FONT_BOLD if bold else FONT_MED, size)


def save(img, name):
    img.save(os.path.join(OUT, name), optimize=True)


def noise_overlay(img, amount=10, seed=1):
    r = random.Random(seed)
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            d = r.randint(-amount, amount)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in p[:3]) + p[3:]
    return img


def centered(draw, xy_box, text, f, fill):
    x0, y0, x1, y1 = xy_box
    bb = draw.textbbox((0, 0), text, font=f)
    w, h = bb[2] - bb[0], bb[3] - bb[1]
    draw.text((x0 + (x1 - x0 - w) / 2 - bb[0], y0 + (y1 - y0 - h) / 2 - bb[1]), text, font=f, fill=fill)


# ------------------------------------------------------------------ ads (fictional)

ADS = [
    # (file, bg, fg, accent, big text, small text)
    ("ad_homes.png", (236, 246, 238), (20, 90, 50), (242, 194, 48), "やまのぜ不動産", "Yamanoze Homes  駅チカ 新築"),
    ("ad_coffee.png", (60, 38, 28), (250, 236, 210), (214, 140, 60), "YAMA COFFEE", "朝の一杯 ¥180"),
    ("ad_english.png", (32, 92, 180), (255, 255, 255), (255, 214, 0), "英会話 えいかいわ", "ENGLISH in 3 months!"),
    ("ad_onsen.png", (250, 240, 228), (150, 40, 40), (90, 140, 200), "週末は温泉へ", "ONSEN  1泊2日 ¥9,800"),
    ("ad_ramen.png", (200, 30, 30), (255, 248, 230), (255, 214, 0), "ラーメン 山手", "こってり とんこつ"),
    ("ad_anime.png", (30, 30, 50), (255, 255, 255), (255, 90, 160), "新作アニメ", "毎週金曜 24:00"),
]


def ad(file, bg, fg, accent, big, small, size=(512, 256)):
    img = Image.new("RGB", size, bg)
    d = ImageDraw.Draw(img)
    w, h = size
    d.rectangle([0, 0, w, 22], fill=accent)
    d.rectangle([0, h - 16, w, h], fill=accent)
    # simple illustration block
    d.ellipse([w - 150, 50, w - 30, 170], fill=accent)
    d.ellipse([w - 128, 72, w - 52, 148], fill=bg)
    centered(d, (20, 40, w - 160, 150), big, font(54 if len(big) < 7 else 38), fg)
    centered(d, (20, 150, w - 160, 220), small, font(28, False), fg)
    save(img, file)


def above_window_ad(i):
    file, bg, fg, accent, big, small = ADS[i]
    img = Image.new("RGB", (512, 160), bg)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 18, 160], fill=accent)
    centered(d, (30, 10, 512, 100), big, font(50), fg)
    centered(d, (30, 100, 512, 150), small, font(26, False), fg)
    save(img, file.replace("ad_", "adw_"))


# ------------------------------------------------------------------ materials

def fabric(name, base, dot, size=128):
    img = Image.new("RGB", (size, size), base)
    d = ImageDraw.Draw(img)
    step = 16
    for y in range(0, size, step):
        for x in range(0, size, step):
            ox = step // 2 if (y // step) % 2 else 0
            cx, cy = x + ox, y + step // 2
            d.polygon([(cx, cy - 4), (cx + 4, cy), (cx, cy + 4), (cx - 4, cy)], fill=dot)
    img = noise_overlay(img, 8, 3)
    save(img, name)


def floor():
    img = Image.new("RGB", (256, 256), (122, 132, 142))
    img = noise_overlay(img, 14, 5)
    d = ImageDraw.Draw(img)
    for _ in range(140):
        x, y = rnd.randint(0, 255), rnd.randint(0, 255)
        c = rnd.choice([(150, 158, 166), (96, 104, 112), (170, 176, 182)])
        d.ellipse([x, y, x + 2, y + 2], fill=c)
    save(img.filter(ImageFilter.SMOOTH), "floor.png")


def wall():
    img = Image.new("RGB", (256, 256), (230, 233, 236))
    img = noise_overlay(img, 4, 7)
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (0, 255)], fill=(200, 205, 210), width=3)
    d.line([(0, 128), (255, 128)], fill=(215, 219, 223), width=1)
    save(img, "wall.png")


def facade(name, wall_c, win_c, cols=4, rows=4, size=128):
    img = Image.new("RGB", (size, size), wall_c)
    d = ImageDraw.Draw(img)
    cw, rh = size // cols, size // rows
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * cw + cw * 0.18, r * rh + rh * 0.22
            x1, y1 = (c + 1) * cw - cw * 0.18, (r + 1) * rh - rh * 0.25
            shade = rnd.randint(-25, 25)
            col = tuple(max(0, min(255, v + shade)) for v in win_c)
            d.rectangle([x0, y0, x1, y1], fill=col)
            d.line([(x0, y0), (x1, y0)], fill=(255, 255, 255), width=1)
        d.line([(0, r * rh), (size, r * rh)], fill=tuple(v - 18 for v in wall_c), width=2)
    save(img, name)


def grass():
    img = Image.new("RGB", (256, 256), (112, 150, 86))
    img = noise_overlay(img, 22, 11)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    save(img, "grass.png")


def ballast():
    img = Image.new("RGB", (128, 128), (128, 120, 110))
    d = ImageDraw.Draw(img)
    for _ in range(500):
        x, y = rnd.randint(0, 127), rnd.randint(0, 127)
        g = rnd.randint(85, 175)
        r = rnd.randint(1, 3)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(g, g - 6, g - 14))
    save(img, "ballast.png")


def asphalt():
    img = Image.new("RGB", (128, 128), (88, 90, 94))
    img = noise_overlay(img, 12, 13)
    save(img, "asphalt.png")


# ------------------------------------------------------------------ station (Kakekomi!)

def station_tiles():
    """terrazzo floor tiles: 4x4 tiles of 0.6 m in one 2.4 m texture."""
    img = Image.new("RGB", (256, 256), (206, 204, 198))
    img = noise_overlay(img, 8, 21)
    d = ImageDraw.Draw(img)
    for _ in range(900):
        x, y = rnd.randint(0, 255), rnd.randint(0, 255)
        c = rnd.choice([(170, 166, 160), (226, 224, 220), (150, 148, 146), (190, 180, 170)])
        d.ellipse([x, y, x + 1, y + 1], fill=c)
    for i in range(5):
        d.line([(i * 64, 0), (i * 64, 255)], fill=(176, 174, 170), width=2)
        d.line([(0, i * 64), (255, i * 64)], fill=(176, 174, 170), width=2)
    save(img, "station_tiles.png")


def concrete():
    img = Image.new("RGB", (256, 256), (176, 176, 172))
    img = noise_overlay(img, 12, 23)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (255, 0)], fill=(150, 150, 146), width=2)
    save(img, "concrete.png")


def tactile():
    """yellow tactile paving: guiding bars (lengthwise)."""
    img = Image.new("RGB", (128, 128), (236, 190, 40))
    d = ImageDraw.Draw(img)
    for i in range(4):
        x = 10 + i * 30
        d.rounded_rectangle([x, 6, x + 16, 122], radius=7, fill=(250, 208, 60), outline=(200, 156, 24))
    d.line([(0, 0), (0, 127)], fill=(190, 150, 30), width=2)
    save(img, "tactile.png")


def escalator_steps():
    img = Image.new("RGB", (128, 128), (70, 72, 76))
    d = ImageDraw.Draw(img)
    for x in range(0, 128, 6):
        d.line([(x, 0), (x, 127)], fill=(52, 54, 58), width=2)
    d.rectangle([0, 0, 127, 7], fill=(240, 196, 40))  # yellow step edge
    d.rectangle([0, 0, 9, 127], fill=(240, 196, 40))
    d.rectangle([118, 0, 127, 127], fill=(240, 196, 40))
    save(img, "escalator_steps.png")


def manners_poster():
    """fictional manners poster: please don't rush onto trains."""
    img = Image.new("RGB", (256, 384), (255, 250, 236))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 255, 70], fill=(30, 140, 90))
    centered(d, (0, 0, 256, 70), "マナー", font(40), (255, 255, 255))
    # running figure + closing doors
    d.rectangle([40, 110, 110, 260], fill=(200, 206, 212), outline=(90, 96, 104), width=4)
    d.rectangle([146, 110, 216, 260], fill=(200, 206, 212), outline=(90, 96, 104), width=4)
    d.ellipse([112, 112, 142, 142], fill=(40, 48, 60))
    d.line([(127, 142), (122, 200)], fill=(40, 48, 60), width=10)
    d.line([(122, 200), (100, 240)], fill=(40, 48, 60), width=9)
    d.line([(122, 200), (146, 236)], fill=(40, 48, 60), width=9)
    d.line([(125, 160), (98, 178)], fill=(40, 48, 60), width=8)
    d.line([(125, 160), (152, 150)], fill=(40, 48, 60), width=8)
    d.ellipse([70, 100, 190, 220], outline=(217, 74, 74), width=10)
    d.line([(88, 202), (172, 118)], fill=(217, 74, 74), width=10)
    centered(d, (0, 275, 256, 325), "かけこみ乗車は", font(30), (40, 48, 60))
    centered(d, (0, 322, 256, 372), "おやめください", font(30), (217, 74, 74))
    save(img, "poster_manners.png")


def travel_poster(name, bg, fg, big, small):
    img = Image.new("RGB", (256, 384), bg)
    d = ImageDraw.Draw(img)
    for i in range(6):
        y = 150 + i * 18
        d.ellipse([20 - i * 6, y, 236 + i * 6, y + 140], outline=tuple(min(255, c + 30) for c in bg), width=3)
    centered(d, (0, 30, 256, 110), big, font(44), fg)
    centered(d, (0, 300, 256, 350), small, font(22, False), fg)
    save(img, name)


# ================================================================== shared station kit
# Used by every game through shared/art/StationProps.gd. See docs/ASSET_GUIDE.md §5.

def lerp_c(a, b, k):
    return tuple(int(a[i] + (b[i] - a[i]) * k) for i in range(3))


def gradient(size, top, bottom, horizontal=False):
    w, h = size
    img = Image.new("RGB", size, top)
    d = ImageDraw.Draw(img)
    n = w if horizontal else h
    for i in range(n):
        c = lerp_c(top, bottom, i / max(1, n - 1))
        if horizontal:
            d.line([(i, 0), (i, h)], fill=c)
        else:
            d.line([(0, i), (w, i)], fill=c)
    return img


def logo_mark(d, cx, cy, r, bg, fg, letter):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=bg)
    centered(d, (cx - r, cy - r, cx + r, cy + r), letter, font(int(r * 1.2)), fg)


def fake_qr(d, x, y, cell, seed):
    r = random.Random(seed)
    n = 9
    d.rectangle([x - cell, y - cell, x + (n + 1) * cell, y + (n + 1) * cell], fill=(255, 255, 255))
    for i in range(n):
        for j in range(n):
            if r.random() < 0.45:
                d.rectangle([x + i * cell, y + j * cell, x + (i + 1) * cell - 1, y + (j + 1) * cell - 1], fill=(20, 20, 20))
    for (ox, oy) in [(0, 0), (n - 3, 0), (0, n - 3)]:
        d.rectangle([x + ox * cell, y + oy * cell, x + (ox + 3) * cell - 1, y + (oy + 3) * cell - 1], fill=(20, 20, 20))
        d.rectangle([x + (ox + 1) * cell, y + (oy + 1) * cell, x + (ox + 2) * cell - 1, y + (oy + 2) * cell - 1], fill=(255, 255, 255))


def price_burst(d, cx, cy, r, fill, text, fg):
    import math
    pts = []
    for i in range(24):
        a = math.pi * 2 * i / 24
        rr = r if i % 2 == 0 else r * 0.8
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    d.polygon(pts, fill=fill)
    centered(d, (cx - r, cy - r, cx + r, cy + r), text, font(int(r * 0.5)), fg)


def lightbox_ads():
    """Big backlit ads (1.6 x 0.8 m on the wall). 512x256. Fictional brands only."""
    W, H = 512, 256
    # 1. smartphone
    img = gradient((W, H), (18, 24, 48), (70, 40, 120), horizontal=True)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([330, 30, 420, 226], radius=16, fill=(30, 30, 36), outline=(200, 200, 210), width=3)
    d.rounded_rectangle([338, 44, 412, 212], radius=10, fill=(90, 160, 255))
    for i in range(5):
        d.ellipse([350 + i * 3, 70 + i * 22, 400 - i * 3, 110 + i * 22], outline=(200, 230, 255), width=2)
    centered(d, (24, 40, 320, 120), "NAMI 9", font(64), (255, 255, 255))
    centered(d, (24, 120, 320, 165), "夜景が、主役になる。", font(26, False), (220, 220, 255))
    centered(d, (24, 175, 320, 215), "Night mode, reinvented.", font(20, False), (170, 170, 210))
    logo_mark(d, 470, 216, 22, (255, 255, 255), (40, 30, 90), "N")
    save(img, "adl_phone.png")

    # 2. soda
    img = gradient((W, H), (120, 210, 245), (230, 250, 255))
    d = ImageDraw.Draw(img)
    for k in range(40):
        x, y, r = rnd.randint(0, W), rnd.randint(0, H), rnd.randint(3, 10)
        d.ellipse([x - r, y - r, x + r, y + r], outline=(255, 255, 255), width=2)
    # bottle
    d.rounded_rectangle([60, 70, 130, 236], radius=22, fill=(40, 170, 120))
    d.rectangle([82, 40, 108, 74], fill=(40, 170, 120))
    d.rectangle([80, 30, 110, 44], fill=(250, 250, 250))
    d.rectangle([60, 130, 130, 180], fill=(255, 255, 255))
    centered(d, (60, 130, 130, 180), "KUMO", font(20), (30, 120, 90))
    centered(d, (160, 40, 500, 130), "くもソーダ", font(60), (20, 80, 140))
    centered(d, (160, 130, 500, 175), "しゅわっと、雲の上。", font(26, False), (30, 90, 150))
    price_burst(d, 450, 205, 40, (255, 90, 90), "¥140", (255, 255, 255))
    save(img, "adl_soda.png")

    # 3. museum
    img = Image.new("RGB", (W, H), (238, 226, 200))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 40], fill=(60, 50, 40))
    centered(d, (0, 0, W, 40), "TAMA NATURAL HISTORY MUSEUM", font(18, False), (238, 226, 200))
    # dinosaur silhouette
    dino = [(40, 220), (70, 150), (120, 120), (190, 125), (240, 90), (262, 60), (290, 58), (300, 72), (280, 84),
            (262, 110), (250, 150), (270, 220), (245, 220), (228, 170), (160, 175), (150, 220), (126, 220), (120, 175), (80, 190)]
    d.polygon(dino, fill=(90, 70, 50))
    centered(d, (300, 60, 506, 140), "恐竜展", font(64), (140, 40, 30))
    centered(d, (300, 140, 506, 180), "DINOSAUR EXPO", font(22), (90, 70, 50))
    centered(d, (300, 180, 506, 220), "7.20 → 9.1", font(26, False), (60, 50, 40))
    save(img, "adl_museum.png")

    # 4. island trip
    img = gradient((W, H), (255, 200, 120), (255, 120, 90))
    d = ImageDraw.Draw(img)
    d.ellipse([340, 50, 460, 170], fill=(255, 240, 200))
    d.rectangle([0, 160, W, H], fill=(40, 120, 180))
    for i in range(8):
        d.line([(0, 172 + i * 11), (W, 172 + i * 11)], fill=(70, 150, 205), width=2)
    d.polygon([(250, 160), (330, 110), (420, 160)], fill=(50, 90, 70))
    d.polygon([(380, 160), (450, 125), (512, 160)], fill=(40, 80, 60))
    centered(d, (16, 30, 330, 110), "瀬戸の島へ", font(56), (255, 255, 255))
    centered(d, (16, 106, 330, 146), "ISLAND HOPPING  2泊3日", font(22), (255, 250, 235))
    centered(d, (16, 190, 300, 236), "¥29,800〜", font(34), (255, 255, 255))
    save(img, "adl_island.png")

    # 5. cram school
    img = Image.new("RGB", (W, H), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, 170, H], fill=(230, 60, 60))
    centered(d, (0, 30, 170, 130), "合格", font(64), (255, 255, 255))
    centered(d, (0, 140, 170, 200), "PASS!", font(30), (255, 230, 120))
    # pencil
    d.polygon([(200, 200), (430, 60), (450, 92), (220, 232)], fill=(245, 196, 40))
    d.polygon([(200, 200), (220, 232), (186, 236)], fill=(240, 210, 170))
    centered(d, (200, 110, 500, 170), "ひかり塾", font(52), (30, 40, 60))
    centered(d, (240, 190, 500, 230), "春期講習 受付中", font(24, False), (230, 60, 60))
    fake_qr(d, 440, 24, 4, 5)
    save(img, "adl_juku.png")

    # 6. bakery
    img = Image.new("RGB", (W, H), (250, 238, 216))
    d = ImageDraw.Draw(img)
    for i in range(0, W, 32):
        d.rectangle([i, 0, i + 15, 26], fill=(196, 90, 60))
    for k, (x, y) in enumerate([(70, 150), (150, 170), (110, 110)]):
        d.ellipse([x - 52, y - 34, x + 52, y + 34], fill=(196, 130, 60))
        for j in range(3):
            d.arc([x - 40 + j * 22, y - 22, x - 10 + j * 22, y + 18], 200, 340, fill=(240, 200, 140), width=4)
    centered(d, (220, 50, 500, 130), "朝やきパン", font(52), (120, 60, 30))
    centered(d, (220, 130, 500, 170), "BAKERY ASAYAKI  駅ナカ 7:00〜", font(18, False), (120, 60, 30))
    price_burst(d, 440, 205, 36, (196, 90, 60), "NEW", (255, 255, 255))
    save(img, "adl_bakery.png")

    # 7. mobile game
    img = gradient((W, H), (30, 20, 60), (10, 10, 20))
    d = ImageDraw.Draw(img)
    for k in range(70):
        x, y = rnd.randint(0, W), rnd.randint(0, H)
        d.point((x, y), fill=(255, 255, 255))
    for i in range(6):
        for j in range(6):
            if (i + j) % 2 == 0:
                d.rectangle([340 + i * 20, 60 + j * 20, 358 + i * 20, 78 + j * 20], fill=(255, 90, 160))
            else:
                d.rectangle([340 + i * 20, 60 + j * 20, 358 + i * 20, 78 + j * 20], fill=(90, 220, 255))
    centered(d, (20, 40, 330, 120), "PIXEL TRAIN", font(48), (255, 230, 90))
    centered(d, (20, 120, 330, 160), "ドット鉄道 配信中！", font(26, False), (255, 255, 255))
    centered(d, (20, 175, 330, 215), "★ 4.8  100万DL", font(22, False), (200, 200, 255))
    save(img, "adl_game.png")

    # 8. real estate (wide, photographic look)
    img = gradient((W, H), (150, 200, 240), (230, 240, 250))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 190, W, H], fill=(120, 170, 100))
    for k, x in enumerate([40, 120, 200]):
        hh = 90 + k * 25
        d.rectangle([x, 190 - hh, x + 70, 190], fill=(236, 232, 224))
        for r_ in range(0, hh - 20, 18):
            for c_ in range(3):
                d.rectangle([x + 8 + c_ * 21, 190 - hh + 10 + r_, x + 22 + c_ * 21, 190 - hh + 20 + r_], fill=(110, 150, 190))
    centered(d, (280, 40, 506, 110), "グリーン丘", font(48), (20, 90, 50))
    centered(d, (280, 110, 506, 150), "駅徒歩5分 3LDK", font(24, False), (30, 60, 40))
    centered(d, (280, 160, 506, 200), "モデルルーム公開中", font(20, False), (30, 60, 40))
    logo_mark(d, 480, 226, 18, (20, 90, 50), (255, 255, 255), "G")
    save(img, "adl_homes.png")


def wall_tile():
    """Glazed wall tiles, 0.30 x 0.15 m in a running bond. 256 px = 1.2 m."""
    W = 256
    img = Image.new("RGB", (W, W), (196, 196, 190))
    d = ImageDraw.Draw(img)
    r = random.Random(31)
    tw, th = 64, 32
    for row in range(W // th):
        off = (tw // 2) if row % 2 else 0
        for col in range(-1, W // tw + 1):
            x0 = col * tw + off
            y0 = row * th
            base = 236 + r.randint(-6, 4)
            c = (base, base - 1, base - 6)
            d.rectangle([x0 + 1, y0 + 1, x0 + tw - 2, y0 + th - 2], fill=c)
            d.line([(x0 + 3, y0 + 3), (x0 + tw - 8, y0 + 3)], fill=(250, 250, 246))  # glaze highlight
    img = noise_overlay(img, 3, 32)
    save(img, "wall_tile.png")


def wall_panel():
    """Enamel steel panels on the lower wall: seams every 0.6 m, screws. 256 px = 1.2 m."""
    W = 256
    img = Image.new("RGB", (W, W), (226, 226, 222))
    img = noise_overlay(img, 4, 33)
    d = ImageDraw.Draw(img)
    for x in [0, 128]:
        d.line([(x, 0), (x, W)], fill=(150, 152, 154), width=3)
        d.line([(x + 3, 0), (x + 3, W)], fill=(246, 246, 244), width=1)
        for y in [16, 112, 144, 240]:
            for sx in [x + 10, x + 118]:
                d.ellipse([sx - 3, y - 3, sx + 3, y + 3], fill=(170, 172, 174))
    # a faint scuff band near the floor (shoes and bags)
    for k in range(120):
        x, y = rnd.randint(0, W), rnd.randint(200, 250)
        d.line([(x, y), (x + rnd.randint(4, 18), y + rnd.randint(-2, 2))], fill=(204, 204, 200))
    save(img, "wall_panel.png")


def ceiling_panel():
    """Perforated acoustic ceiling panels 0.6 m with T-bar grid. 128 px = 1.2 m."""
    W = 128
    img = Image.new("RGB", (W, W), (232, 233, 234))
    d = ImageDraw.Draw(img)
    for y in range(4, W, 6):
        for x in range(4, W, 6):
            if (x % 64) > 4 and (y % 64) > 4:
                d.point((x, y), fill=(196, 198, 200))
    for i in [0, 64]:
        d.line([(i, 0), (i, W)], fill=(208, 210, 212), width=2)
        d.line([(0, i), (W, i)], fill=(208, 210, 212), width=2)
    save(img, "ceiling_panel.png")


ROUTE = [("品川", "Shinagawa"), ("高輪ゲートウェイ", "Takanawa GW"), ("田町", "Tamachi"), ("浜松町", "Hamamatsucho"),
         ("新橋", "Shimbashi"), ("有楽町", "Yurakucho"), ("東京", "Tokyo"), ("神田", "Kanda"), ("秋葉原", "Akihabara"),
         ("御徒町", "Okachimachi"), ("上野", "Ueno"), ("鶯谷", "Uguisudani"), ("日暮里", "Nippori"),
         ("西日暮里", "Nishi-Nippori"), ("田端", "Tabata"), ("駒込", "Komagome"), ("巣鴨", "Sugamo"), ("大塚", "Otsuka"),
         ("池袋", "Ikebukuro"), ("目白", "Mejiro"), ("高田馬場", "Takadanobaba"), ("新大久保", "Shin-Okubo"),
         ("新宿", "Shinjuku"), ("代々木", "Yoyogi"), ("原宿", "Harajuku"), ("渋谷", "Shibuya"), ("恵比寿", "Ebisu"),
         ("目黒", "Meguro"), ("五反田", "Gotanda"), ("大崎", "Osaki")]


def route_map():
    """Loop line map for the wall (2.0 x 1.0 m). Our own fictional loop line: lime green ring, numbered dots."""
    import math
    W, H = 1024, 512
    lime = (124, 194, 66)
    dark = (60, 110, 30)
    img = Image.new("RGB", (W, H), (250, 250, 246))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 56], fill=lime)
    centered(d, (0, 0, W, 56), "やまのぜ線 路線図  Yamanoze Loop Line Route Map", font(32), (31, 41, 51))
    cx, cy, rx, ry = W / 2, 292, 372, 150
    # the ring
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=lime, width=16)
    n = len(ROUTE)
    for i, (ja, en) in enumerate(ROUTE):
        # clockwise from the bottom-left (Shinagawa), like the real map's feel
        a = math.radians(125 + i * 360 / n)
        x, y = cx + rx * math.cos(a), cy + ry * math.sin(a)
        d.ellipse([x - 13, y - 13, x + 13, y + 13], fill=(255, 255, 255), outline=dark, width=4)
        centered(d, (x - 13, y - 13, x + 13, y + 13), str(i + 1), font(13), dark)
        ox, oy = math.cos(a), math.sin(a)
        lx, ly = x + ox * 62, y + oy * 34
        centered(d, (lx - 62, ly - 17, lx + 62, ly + 2), ja, font(15), (31, 41, 51))
        centered(d, (lx - 62, ly + 2, lx + 62, ly + 16), en, font(10, False), (95, 107, 118))
    centered(d, (cx - 200, cy - 44, cx + 200, cy - 4), "山手  ぐるっと一周", font(30), dark)
    centered(d, (cx - 200, cy - 4, cx + 200, cy + 26), "Around the city in 1 hour", font(16, False), (95, 107, 118))
    d.text((cx - 150, cy + 36), "外回り Outer Loop", font=font(16, False), fill=(235, 130, 20))
    d.text((cx + 10, cy + 36), "内回り Inner Loop", font=font(16, False), fill=(40, 150, 90))
    save(img, "route_map.png")


def timetable():
    """Departure timetable (0.6 x 0.9 m on a pillar)."""
    W, H = 256, 384
    img = Image.new("RGB", (W, H), (255, 255, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 44], fill=(124, 194, 66))
    centered(d, (0, 0, W, 44), "時刻表  Timetable", font(22), (255, 255, 255))
    r = random.Random(7)
    y = 52
    for hour in range(6, 23):
        if y > H - 20:
            break
        d.rectangle([0, y, 34, y + 18], fill=(230, 236, 232))
        centered(d, (0, y, 34, y + 18), str(hour), font(14), (31, 41, 51))
        x = 40
        m = r.randint(0, 5)
        while m < 60 and x < W - 20:
            exp = r.random() < 0.3
            d.text((x, y + 1), "%02d" % m, font=font(13, exp), fill=(217, 74, 74) if exp else (31, 41, 51))
            x += 24
            m += r.randint(4, 9)
        d.line([(0, y + 19), (W, y + 19)], fill=(220, 224, 222))
        y += 20
    save(img, "timetable.png")


def ticket_machine():
    """Front of a ticket machine (0.7 x 1.4 m)."""
    W, H = 128, 256
    img = Image.new("RGB", (W, H), (214, 220, 226))
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, W, 30], fill=(124, 194, 66))
    centered(d, (0, 0, W, 30), "きっぷ IC", font(14), (255, 255, 255))
    d.rounded_rectangle([14, 44, 114, 140], radius=6, fill=(30, 40, 50))
    d.rounded_rectangle([20, 50, 108, 134], radius=4, fill=(90, 170, 230))
    for i in range(3):
        for j in range(2):
            d.rounded_rectangle([26 + j * 42, 58 + i * 25, 62 + j * 42, 78 + i * 25], radius=3, fill=(240, 248, 255))
    d.rectangle([18, 156, 54, 166], fill=(40, 44, 50))      # coin slot
    d.rectangle([70, 156, 110, 166], fill=(40, 44, 50))     # note slot
    d.rectangle([18, 180, 110, 192], fill=(40, 44, 50))     # card slot
    d.rounded_rectangle([30, 206, 98, 240], radius=4, fill=(60, 66, 74))  # tray
    d.rectangle([0, H - 6, W, H], fill=(120, 126, 132))
    save(img, "ticket_machine.png")


def fare_chart():
    """Fare chart above the ticket machines (2.4 x 0.8 m)."""
    W, H = 512, 170
    img = Image.new("RGB", (W, H), (250, 250, 246))
    d = ImageDraw.Draw(img)
    d.text((10, 6), "運賃表  Fares (IC)", font=font(16), fill=(31, 41, 51))
    y = 92
    d.line([(20, y), (W - 20, y)], fill=(124, 194, 66), width=6)
    n = len(ROUTE)
    for i, (ja, en) in enumerate(ROUTE):
        x = 20 + i * (W - 40) / (n - 1)
        d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 255, 255), outline=(124, 194, 66), width=3)
        ny = y - 40 if i % 2 == 0 else y - 62
        centered(d, (x - 34, ny, x + 34, ny + 20), ja, font(12), (31, 41, 51))
        if i % 2:
            d.line([(x, ny + 20), (x, y - 8)], fill=(190, 196, 200), width=1)
        centered(d, (x - 30, y + 12, x + 30, y + 30), "%d" % (140 + abs(i - 4) * 30), font(12), (217, 74, 74))
    save(img, "fare_chart.png")


def lockers():
    """Coin lockers (1.8 x 1.8 m block): 4 columns x 4 rows of doors with numbers and keys."""
    W = 256
    img = Image.new("RGB", (W, W), (90, 120, 160))
    d = ImageDraw.Draw(img)
    n = 1
    for row in range(4):
        for col in range(4):
            x0, y0 = col * 64, row * 64
            d.rectangle([x0 + 2, y0 + 2, x0 + 61, y0 + 61], fill=(120, 156, 200), outline=(70, 96, 130), width=2)
            d.text((x0 + 8, y0 + 6), "%d" % n, font=font(12), fill=(255, 255, 255))
            d.rectangle([x0 + 44, y0 + 26, x0 + 54, y0 + 40], fill=(220, 220, 220))
            d.rectangle([x0 + 47, y0 + 29, x0 + 51, y0 + 37], fill=(250, 140, 40) if n % 5 else (90, 90, 90))
            n += 1
    save(img, "lockers.png")


def vending_front():
    """Drinks vending machine front (0.9 x 1.8 m): three rows of fictional drinks + coin panel."""
    W, H = 128, 256
    img = Image.new("RGB", (W, H), (240, 244, 248))
    d = ImageDraw.Draw(img)
    colors = [(217, 74, 74), (40, 120, 200), (40, 170, 120), (242, 194, 48), (120, 70, 40), (250, 250, 250)]
    for row in range(3):
        y0 = 12 + row * 44
        d.rectangle([6, y0, W - 6, y0 + 40], fill=(220, 232, 244))
        for k in range(5):
            x = 12 + k * 22
            c = colors[(row * 5 + k) % len(colors)]
            d.rounded_rectangle([x, y0 + 4, x + 14, y0 + 28], radius=4, fill=c)
            d.rectangle([x, y0 + 30, x + 14, y0 + 36], fill=(40, 40, 40))
            d.text((x - 1, y0 + 29), "120", font=font(7, False), fill=(255, 255, 255))
            d.ellipse([x + 4, y0 + 37, x + 10, y0 + 40], fill=(90, 220, 120))
    d.rectangle([6, 150, W - 6, 170], fill=(124, 194, 66))
    centered(d, (6, 150, W - 6, 170), "つめた〜い COLD", font(10), (255, 255, 255))
    d.rectangle([84, 180, 116, 230], fill=(60, 64, 70))
    d.rectangle([90, 186, 110, 194], fill=(20, 20, 20))
    d.rectangle([16, 214, 76, 244], fill=(40, 44, 50))
    save(img, "vending_front.png")


def shop_front():
    """Ground floor shop front (6 x 3 m): fictional convenience store and a cafe, side by side."""
    W, H = 512, 256
    img = Image.new("RGB", (W, H), (230, 230, 226))
    d = ImageDraw.Draw(img)
    # convenience store
    d.rectangle([0, 0, 255, 50], fill=(255, 255, 255))
    d.rectangle([0, 50, 255, 62], fill=(124, 194, 66))
    d.rectangle([0, 62, 255, 70], fill=(242, 194, 48))
    centered(d, (0, 0, 255, 50), "YAMA MART", font(34), (124, 194, 66))
    d.rectangle([10, 80, 245, 250], fill=(200, 226, 240))
    for k in range(4):
        d.rectangle([18, 96 + k * 36, 237, 100 + k * 36], fill=(150, 160, 170))
        for j in range(12):
            d.rectangle([20 + j * 18, 80 + k * 36, 32 + j * 18, 95 + k * 36], fill=rnd.choice([(217, 74, 74), (40, 120, 200), (242, 194, 48), (250, 250, 250)]))
    d.rectangle([100, 120, 160, 250], fill=(170, 200, 220), outline=(120, 130, 140), width=3)
    # cafe
    for i in range(256, W, 24):
        d.rectangle([i, 40, i + 11, 70], fill=(140, 60, 40))
    d.rectangle([256, 0, W, 40], fill=(60, 40, 30))
    centered(d, (256, 0, W, 40), "Cafe Komorebi", font(26), (250, 236, 210))
    d.rectangle([266, 80, 502, 250], fill=(255, 220, 160))
    for k in range(3):
        d.rectangle([276 + k * 76, 150, 330 + k * 76, 156], fill=(120, 80, 50))
        d.ellipse([288 + k * 76, 120, 318 + k * 76, 150], fill=(60, 40, 30))
    d.line([(256, 0), (256, H)], fill=(120, 120, 120), width=4)
    save(img, "shop_front.png")


def main():
    for a in ADS:
        ad(*a)
    for i in range(len(ADS)):
        above_window_ad(i)
    fabric("seat_fabric.png", (46, 122, 84), (34, 98, 66))
    fabric("priority_fabric.png", (70, 92, 140), (230, 160, 60))
    floor()
    wall()
    facade("facade_office.png", (200, 204, 210), (70, 96, 124), 4, 4)
    facade("facade_apartment.png", (232, 226, 212), (96, 110, 120), 3, 3)
    grass()
    ballast()
    asphalt()
    station_tiles()
    concrete()
    tactile()
    escalator_steps()
    manners_poster()
    travel_poster("poster_mountain.png", (60, 120, 170), (255, 255, 255), "夏の高原", "Highlands  特急で2時間")
    travel_poster("poster_festival.png", (230, 120, 40), (255, 250, 230), "花火大会", "Fireworks  8/24  隅田川")
    # shared station kit (docs/ASSET_GUIDE.md)
    lightbox_ads()
    wall_tile()
    wall_panel()
    ceiling_panel()
    route_map()
    timetable()
    ticket_machine()
    fare_chart()
    lockers()
    vending_front()
    shop_front()
    print("textures written to", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
