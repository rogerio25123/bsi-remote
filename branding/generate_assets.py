"""Gera os ícones e logos do BSI Remote a partir da paleta da BSI Tecnologia.

Paleta (site bsitecnologia.com.br, site.css):
  navy #0B1730 · blue #2563EB · cyan #06B6D4 · graphite #1E293B

Uso:  python branding/generate_assets.py
Saída: branding/out/  (versionada; o build não precisa de fontes nem do Pillow)

Requer Pillow. Fonte: Segoe UI Bold (Windows) ou DejaVu Sans Bold (Linux).
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"

NAVY = (11, 23, 48)
BLUE = (37, 99, 235)
CYAN = (6, 182, 212)
WHITE = (255, 255, 255)

S = 1024  # resolução mestre do ícone


def _font(size: int) -> ImageFont.FreeTypeFont:
    candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    ]
    for c in candidates:
        if os.path.exists(c):
            return ImageFont.truetype(c, size)
    sys.exit("Nenhuma fonte encontrada (Segoe UI Bold / DejaVu Sans Bold).")


def _gradient(size: int) -> Image.Image:
    """Gradiente diagonal blue -> cyan (igual ao favicon do site)."""
    g = Image.new("RGB", (size, size))
    px = g.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * (size - 1))
            px[x, y] = tuple(round(BLUE[i] + (CYAN[i] - BLUE[i]) * t) for i in range(3))
    return g


def make_icon(size: int = S) -> Image.Image:
    k = size / 1024
    grad = _gradient(size)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size - 1, size - 1), radius=int(224 * k), fill=255)
    icon = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    icon.paste(grad, (0, 0), mask)

    d = ImageDraw.Draw(icon)
    w = int(52 * k)
    # Monitor
    d.rounded_rectangle((int(196 * k), int(236 * k), int(828 * k), int(672 * k)),
                        radius=int(64 * k), outline=WHITE, width=w)
    # Pé do monitor
    d.rounded_rectangle((int(470 * k), int(672 * k), int(554 * k), int(772 * k)), radius=int(8 * k), fill=WHITE)
    d.rounded_rectangle((int(344 * k), int(752 * k), int(680 * k), int(808 * k)), radius=int(28 * k), fill=WHITE)
    # Seta do mouse (acesso remoto) dentro da tela
    cx, cy = 420 * k, 330 * k
    arrow = [(0, 0), (0, 250), (62, 190), (110, 290), (152, 270), (104, 172), (190, 172)]
    d.polygon([(cx + x * k, cy + y * k) for x, y in arrow], fill=WHITE)
    return icon


def make_logo(text_color: tuple, scale: int = 2) -> Image.Image:
    """Logo horizontal (máx. 300x60 lógicos no app; geramos em 2x)."""
    h = 60 * scale
    icon = make_icon(256).resize((h, h), Image.LANCZOS)
    font_b = _font(int(34 * scale))
    font_r = _font(int(34 * scale))
    tmp = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    t1, t2 = "BSI", " Remote"
    w1 = tmp.textlength(t1, font=font_b)
    w2 = tmp.textlength(t2, font=font_r)
    gap = 14 * scale
    width = int(h + gap + w1 + w2 + 4 * scale)
    img = Image.new("RGBA", (width, h), (0, 0, 0, 0))
    img.paste(icon, (0, 0), icon)
    d = ImageDraw.Draw(img)
    y = h / 2
    d.text((h + gap, y), t1, font=font_b, fill=BLUE if text_color == NAVY else (96, 165, 250), anchor="lm")
    d.text((h + gap + w1, y), t2, font=font_r, fill=text_color, anchor="lm")
    return img


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icon = make_icon()
    icon.save(OUT / "icon-1024.png")
    icon.resize((256, 256), Image.LANCZOS).save(OUT / "icon.png")
    icon.resize((512, 512), Image.LANCZOS).save(OUT / "icon-512.png")
    icon.resize((180, 180), Image.LANCZOS).save(OUT / "apple-touch-icon.png")
    ico_sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    icon.save(OUT / "app_icon.ico", sizes=ico_sizes)
    icon.save(OUT / "tray-icon.ico", sizes=[(16, 16), (24, 24), (32, 32), (48, 48)])
    icon.save(OUT / "favicon.ico", sizes=[(16, 16), (32, 32), (48, 48)])

    make_logo(NAVY).save(OUT / "logo_light.png")   # para tema claro (texto escuro)
    make_logo(WHITE).save(OUT / "logo_dark.png")   # para tema escuro (texto claro)
    make_logo(NAVY).save(OUT / "logo.png")         # fallback

    # Rótulo da tela de extração do executável portátil (96x32, texto branco)
    label = Image.new("RGBA", (96, 32), (0, 0, 0, 0))
    ImageDraw.Draw(label).text((48, 16), "BSI Remote", font=_font(15), fill=WHITE, anchor="mm")
    label.save(OUT / "portable-label.png")
    print("Assets gerados em", OUT)


if __name__ == "__main__":
    main()
