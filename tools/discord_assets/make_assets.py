#!/usr/bin/env python3
"""Gera as 4 imagens do Rich Presence (1024x1024 PNG) para enviar em
Discord Developer Portal > Rich Presence > Art Assets, com as chaves que o jogo usa.

Uso: python3 tools/discord_assets/make_assets.py FONTE_TTF CAPTURA_MAPA CAPTURA_MENU PASTA_SAIDA
(FONTE_TTF: Titan One em .ttf; as capturas saem de --review e --menushot.)
"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 1024
BLUE, RED, GREEN = (52, 120, 246), (217, 45, 58), (151, 222, 61)
INK, PAPER, YELLOW, ASPHALT = (23, 22, 28), (244, 239, 228), (255, 210, 63), (21, 20, 26)


def splat(draw, cx, cy, r, color, seed):
    rnd = random.Random(seed)
    pts = []
    ph = rnd.random() * 6.28
    for i in range(72):
        a = i / 72 * math.tau
        w = 1 + 0.12 * math.sin(a * 5 + ph) + 0.07 * math.sin(a * 9 + ph * 2) + 0.04 * math.sin(a * 14)
        pts.append((cx + math.cos(a) * r * w, cy + math.sin(a) * r * w))
    draw.polygon(pts, fill=color)
    for _ in range(7):
        a = rnd.random() * math.tau
        d = r * rnd.uniform(1.2, 1.55)
        rr = r * rnd.uniform(0.05, 0.12)
        draw.ellipse([cx + math.cos(a) * d - rr, cy + math.sin(a) * d - rr, cx + math.cos(a) * d + rr, cy + math.sin(a) * d + rr], fill=color)
    for i in range(3):
        x = cx + r * (-0.5 + 0.45 * i)
        ln = r * rnd.uniform(0.5, 1.1)
        w = r * rnd.uniform(0.05, 0.08)
        draw.rounded_rectangle([x - w, cy + r * 0.5, x + w, cy + r * 0.5 + ln], radius=w, fill=color)
        draw.ellipse([x - w * 1.5, cy + r * 0.5 + ln - w * 1.5, x + w * 1.5, cy + r * 0.5 + ln + w * 1.5], fill=color)


def outlined_text(img, xy, text, font, fill, stroke=18, anchor="mm"):
    d = ImageDraw.Draw(img)
    d.text(xy, text, font=font, fill=fill, stroke_width=stroke, stroke_fill=INK, anchor=anchor)


def square_crop(path, focus_x=0.5):
    im = Image.open(path).convert("RGB")
    w, h = im.size
    side = min(w, h)
    x0 = int(max(0, min(w - side, w * focus_x - side / 2)))
    return im.crop((x0, 0, x0 + side, side)).resize((S, S), Image.LANCZOS)


def logo(img, cy, size, font_path):
    f = ImageFont.truetype(font_path, size)
    d = ImageDraw.Draw(img)
    wi = d.textlength("Ink", font=f)
    ww = d.textlength("War", font=f)
    x0 = S / 2 - (wi + ww) / 2
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.text((x0, cy), "Ink", font=f, fill=PAPER, stroke_width=size // 7, stroke_fill=INK, anchor="lm")
    ld.text((x0 + wi, cy), "War", font=f, fill=YELLOW, stroke_width=size // 7, stroke_fill=INK, anchor="lm")
    layer = layer.rotate(4, resample=Image.BICUBIC, center=(S / 2, cy))
    img.alpha_composite(layer)


def main():
    font, shot_map, shot_menu, out = sys.argv[1:5]

    # inkwar_icon: as três tintas e o logotipo, legível até bem pequeno
    ic = Image.new("RGBA", (S, S), ASPHALT + (255,))
    d = ImageDraw.Draw(ic)
    splat(d, 330, 360, 250, BLUE, 1)
    splat(d, 700, 380, 240, RED, 2)
    splat(d, 520, 690, 260, GREEN, 3)
    logo(ic, 520, 250, font)
    ic.convert("RGB").save(f"{out}/inkwar_icon.png")

    # inkwar_banner: o mapa visto de cima com o logotipo
    bn = square_crop(shot_map).convert("RGBA")
    shade = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shade)
    for y in range(S):
        a = int(150 * max(0.0, (y - 560) / 464))
        sd.line([(0, y), (S, y)], fill=(10, 9, 14, a))
    bn.alpha_composite(shade)
    logo(bn, 830, 210, font)
    bn.convert("RGB").save(f"{out}/inkwar_banner.png")

    # main_menu: a tela inicial (personagem na tinta)
    # recorte só do personagem na mancha (sem os botões e o logotipo da tela)
    mm = Image.open(shot_menu).convert("RGB")
    k = mm.size[1] / 720.0
    mm = mm.crop((int(40 * k), int(80 * k), int(560 * k), int(600 * k))).resize((S, S), Image.LANCZOS).convert("RGBA")
    logo(mm, 900, 170, font)
    mm.convert("RGB").save(f"{out}/main_menu.png")

    # ranked: selo de partida online (escudo com as três cores e uma estrela)
    rk = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(rk)
    shield = [(512, 70), (900, 210), (860, 620), (512, 950), (164, 620), (124, 210)]
    d.polygon(shield, fill=INK)
    inner = [(512, 130), (840, 250), (806, 600), (512, 880), (218, 600), (184, 250)]
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).polygon(inner, fill=255)
    stripes = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(stripes)
    sd.rectangle([0, 0, 403, S], fill=BLUE + (255,))
    sd.rectangle([403, 0, 621, S], fill=RED + (255,))
    sd.rectangle([621, 0, S, S], fill=GREEN + (255,))
    rk.paste(stripes, (0, 0), mask)
    star = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 230 if i % 2 == 0 else 100
        star.append((512 + math.cos(a) * r, 480 + math.sin(a) * r))
    d.polygon(star, fill=YELLOW, outline=INK, width=22)
    rk.save(f"{out}/ranked.png")
    print("ok")


if __name__ == "__main__":
    main()
