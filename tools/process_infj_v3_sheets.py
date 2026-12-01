#!/usr/bin/env python3
"""
零第三方依赖（无需 Pillow/PIL）！
使用 macOS 自带 sips 解码 JPG，纯 Python 标准库完成：
- 仅从每个 2x2 单帧外边缘出发的 BFS 泛洪抠图（100% 保留 INFJ 内部纯白胡须与银发！）
- 边缘抗锯齿白边柔和降透明
- 自动按脚底基线与水平居中对齐输出 1024x1024 透明 PNG
"""

from collections import deque
from pathlib import Path
import struct
import subprocess
import tempfile
import zlib

BRAIN_DIR = Path("/Users/Admin/.gemini/antigravity/brain/147add37-9fe6-4364-b932-8fb5d3640540")
OUT_DIR = Path(__file__).resolve().parent.parent / "assets" / "fighters" / "infj" / "frames" / "v3"

JOBS = [
    (
        BRAIN_DIR / "infj_hit_sheet_v2_1796096759479.jpg",
        OUT_DIR / "hit_sheet.png",
        2,
        2,
        0.50,
    ),
    (
        BRAIN_DIR / "infj_skill_cast_sheet_1796096736771.jpg",
        OUT_DIR / "skill_cast_sheet.png",
        2,
        2,
        0.535, # 第 3 帧魔杖尖端略微越过 50% 中线，用 53.5% 分割线避免切进第 4 帧左侧
    ),
]


def load_image_rgba(src: Path) -> tuple[int, int, bytearray]:
    """用 macOS 自带 sips 将 JPG 转为未压缩 BMP，再纯 Python 读为 RGBA bytearray。"""
    with tempfile.NamedTemporaryFile(suffix=".bmp", delete=False) as tf:
        tmp_bmp = Path(tf.name)
    try:
        subprocess.run(
            ["sips", "-s", "format", "bmp", str(src), "--out", str(tmp_bmp)],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        data = tmp_bmp.read_bytes()
    finally:
        if tmp_bmp.exists():
            tmp_bmp.unlink()

    if data[:2] != b"BM":
        raise RuntimeError(f"无法解析 BMP 文件: {src}")
    pixel_offset = struct.unpack_from("<I", data, 10)[0]
    w, h_signed = struct.unpack_from("<ii", data, 18)
    bpp = struct.unpack_from("<H", data, 28)[0]
    top_down = h_signed < 0
    h = abs(h_signed)
    bytes_per_px = bpp // 8
    row_stride = ((w * bytes_per_px + 3) // 4) * 4

    rgba = bytearray(w * h * 4)
    for y in range(h):
        src_y = y if top_down else (h - 1 - y)
        row_start = pixel_offset + src_y * row_stride
        dst_row = y * w * 4
        for x in range(w):
            p = row_start + x * bytes_per_px
            b = data[p]
            g = data[p + 1]
            r = data[p + 2]
            a = data[p + 3] if bytes_per_px >= 4 else 255
            dp = dst_row + x * 4
            rgba[dp] = r
            rgba[dp + 1] = g
            rgba[dp + 2] = b
            rgba[dp + 3] = a
    return w, h, rgba


def save_png_rgba(dst: Path, w: int, h: int, rgba: bytearray) -> None:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    raw_rows = bytearray()
    stride = w * 4
    for y in range(h):
        raw_rows.append(0)  # Filter type 0 (None)
        start = y * stride
        raw_rows.extend(rgba[start : start + stride])

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw_rows), 6))
        + chunk(b"IEND", b"")
    )
    dst.parent.mkdir(parents=True, exist_ok=True)
    dst.write_bytes(png)


def is_bg_white(r: int, g: int, b: int, thresh: int = 240) -> bool:
    return r >= thresh and g >= thresh and b >= thresh and (max(r, g, b) - min(r, g, b)) <= 16


def extract_cell(src_rgba: bytearray, sw: int, x0: int, y0: int, cw: int, ch: int) -> bytearray:
    cell = bytearray(cw * ch * 4)
    for y in range(ch):
        s_off = ((y0 + y) * sw + x0) * 4
        d_off = y * cw * 4
        cell[d_off : d_off + cw * 4] = src_rgba[s_off : s_off + cw * 4]
    return cell


def flood_remove_cell_bg(cell: bytearray, w: int, h: int) -> None:
    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def try_push(x: int, y: int) -> None:
        if 0 <= x < w and 0 <= y < h:
            idx = y * w + x
            if not visited[idx]:
                p = idx * 4
                if is_bg_white(cell[p], cell[p + 1], cell[p + 2]):
                    visited[idx] = 1
                    q.append((x, y))

    for x in range(w):
        try_push(x, 0)
        try_push(x, h - 1)
    for y in range(h):
        try_push(0, y)
        try_push(w - 1, y)

    while q:
        x, y = q.popleft()
        p = (y * w + x) * 4
        cell[p] = 255
        cell[p + 1] = 255
        cell[p + 2] = 255
        cell[p + 3] = 0
        try_push(x + 1, y)
        try_push(x - 1, y)
        try_push(x, y + 1)
        try_push(x, y - 1)

    # 边缘抗锯齿白边柔和降透明
    edge = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            p = (y * w + x) * 4
            if cell[p + 3] == 0:
                continue
            r, g, b = cell[p], cell[p + 1], cell[p + 2]
            if r >= 224 and g >= 224 and b >= 224 and (max(r, g, b) - min(r, g, b)) <= 22:
                if (
                    cell[((y * w + (x - 1)) * 4) + 3] == 0
                    or cell[((y * w + (x + 1)) * 4) + 3] == 0
                    or cell[(((y - 1) * w + x) * 4) + 3] == 0
                    or cell[(((y + 1) * w + x) * 4) + 3] == 0
                ):
                    edge.append((p, r, g, b))
    for p, r, g, b in edge:
        lum = (r + g + b) / 3.0
        cell[p + 3] = int(max(0.0, min(255.0, (248.0 - lum) * 7.5)))


def get_bbox(cell: bytearray, w: int, h: int) -> tuple[int, int, int, int] | None:
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(h):
        row = y * w * 4
        for x in range(w):
            if cell[row + x * 4 + 3] > 16:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
    if max_x < min_x:
        return None
    return min_x, min_y, max_x + 1, max_y + 1


def resize_bilinear_into(
    src: bytearray,
    sw: int,
    bx0: int,
    by0: int,
    bw: int,
    bh: int,
    dst: bytearray,
    dw: int,
    px0: int,
    py0: int,
    nw: int,
    nh: int,
) -> None:
    for dy in range(nh):
        sy_f = (dy + 0.5) * bh / nh - 0.5
        sy0 = max(0, min(bh - 1, int(sy_f)))
        sy1 = min(bh - 1, sy0 + 1)
        fy = max(0.0, min(1.0, sy_f - sy0))
        iy0 = by0 + sy0
        iy1 = by0 + sy1
        for dx in range(nw):
            sx_f = (dx + 0.5) * bw / nw - 0.5
            sx0 = max(0, min(bw - 1, int(sx_f)))
            sx1 = min(bw - 1, sx0 + 1)
            fx = max(0.0, min(1.0, sx_f - sx0))
            ix0 = bx0 + sx0
            ix1 = bx0 + sx1

            p00 = (iy0 * sw + ix0) * 4
            p10 = (iy0 * sw + ix1) * 4
            p01 = (iy1 * sw + ix0) * 4
            p11 = (iy1 * sw + ix1) * 4

            w00 = (1.0 - fx) * (1.0 - fy)
            w10 = fx * (1.0 - fy)
            w01 = (1.0 - fx) * fy
            w11 = fx * fy

            a = src[p00 + 3] * w00 + src[p10 + 3] * w10 + src[p01 + 3] * w01 + src[p11 + 3] * w11
            dp = ((py0 + dy) * dw + (px0 + dx)) * 4
            if a < 1.0:
                dst[dp + 3] = 0
                continue
            r = (
                src[p00] * src[p00 + 3] * w00
                + src[p10] * src[p10 + 3] * w10
                + src[p01] * src[p01 + 3] * w01
                + src[p11] * src[p11 + 3] * w11
            ) / a
            g = (
                src[p00 + 1] * src[p00 + 3] * w00
                + src[p10 + 1] * src[p10 + 3] * w10
                + src[p01 + 1] * src[p01 + 3] * w01
                + src[p11 + 1] * src[p11 + 3] * w11
            ) / a
            b = (
                src[p00 + 2] * src[p00 + 3] * w00
                + src[p10 + 2] * src[p10 + 3] * w10
                + src[p01 + 2] * src[p01 + 3] * w01
                + src[p11 + 2] * src[p11 + 3] * w11
            ) / a
            dst[dp] = int(max(0, min(255, round(r))))
            dst[dp + 1] = int(max(0, min(255, round(g))))
            dst[dp + 2] = int(max(0, min(255, round(b))))
            dst[dp + 3] = int(max(0, min(255, round(a))))


def process_sheet(src: Path, dst: Path, cols: int, rows: int, split_x_ratio: float = 0.50, cell_size: int = 512) -> None:
    if not src.exists():
        print(f"[SKIP] 未找到源文件: {src}")
        return
    sw, sh, src_rgba = load_image_rgba(src)
    ch = sh // rows
    x_bounds = [0, int(round(sw * split_x_ratio)), sw] if cols == 2 else [int(round(sw * i / cols)) for i in range(cols + 1)]

    ow, oh = cols * cell_size, rows * cell_size
    out = bytearray(ow * oh * 4)
    baseline_y = int(cell_size * 0.94)
    max_content_h = int(cell_size * 0.86)
    max_content_w = int(cell_size * 0.90)

    for r in range(rows):
        for c in range(cols):
            x0, x1 = x_bounds[c], x_bounds[c + 1]
            cw = x1 - x0
            cell = extract_cell(src_rgba, sw, x0, r * ch, cw, ch)
            flood_remove_cell_bg(cell, cw, ch)
            bbox = get_bbox(cell, cw, ch)
            if not bbox:
                continue
            bx0, by0, bx1, by1 = bbox
            bw, bh = bx1 - bx0, by1 - by0
            scale = min(max_content_w / max(1, bw), max_content_h / max(1, bh))
            nw, nh = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
            paste_x = c * cell_size + (cell_size - nw) // 2
            paste_y = r * cell_size + baseline_y - nh
            resize_bilinear_into(cell, cw, bx0, by0, bw, bh, out, ow, paste_x, paste_y, nw, nh)

    save_png_rgba(dst, ow, oh, out)
    print(f"[OK] 已生成透明 v3 精灵表: {dst} ({ow}x{oh})")


if __name__ == "__main__":
    for src, dst, cols, rows, split_x in JOBS:
        process_sheet(src, dst, cols, rows, split_x)
