# 던전 경로 지도 B안 (메달) 그림: python3 make_medals.py  → ../media/*.tga
import cairocffi as cairo, math, os
from PIL import Image
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "media")
def surf(w, h): s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); return s, cairo.Context(s)
def save(s, name):
    w, h = s.get_width(), s.get_height()
    im = Image.frombuffer("RGBA", (w, h), bytes(s.get_data()), "raw", "BGRA", 0, 1)
    # cairo 는 미리 곱한 알파 → 풀기
    px = im.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if 0 < a < 255: px[x, y] = (min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), a)
    im.save(os.path.join(OUT, name + ".tga"))
def gold(c, y0, y1):
    g = cairo.LinearGradient(0, y0, 0, y1)
    g.add_color_stop_rgb(0, 1, 0.906, 0.64); g.add_color_stop_rgb(0.5, 0.79, 0.59, 0.24); g.add_color_stop_rgb(1, 0.48, 0.33, 0.09)
    return g
# 1) 금테 고리 (가운데 비움)
s, c = surf(64, 64)
c.arc(32, 32, 31, 0, 2 * math.pi); c.arc_negative(32, 32, 24, 2 * math.pi, 0); c.set_source_rgba(0.1, 0.07, 0.04, 0.9); c.fill()
c.arc(32, 32, 30, 0, 2 * math.pi); c.arc_negative(32, 32, 24.5, 2 * math.pi, 0); c.set_source(gold(c, 2, 62)); c.fill()
c.arc(32, 32, 24.5, 0, 2 * math.pi); c.set_line_width(1.2); c.set_source_rgba(0.1, 0.07, 0.04, 0.85); c.stroke()
c.arc(32, 32, 28.6, math.pi * 1.1, math.pi * 1.9); c.set_line_width(1.2); c.set_source_rgba(1, 1, 0.9, 0.55); c.stroke()
save(s, "med_rim")
# 2) 해골 (흰색 · 눈 · 코 뚫림)
s, c = surf(64, 64)
c.move_to(32, 8); c.curve_to(15, 8, 10, 20, 10, 29); c.curve_to(10, 37, 15, 41, 19, 43); c.line_to(19, 53)
c.curve_to(19, 55, 21, 56, 23, 56); c.line_to(41, 56); c.curve_to(43, 56, 45, 55, 45, 53); c.line_to(45, 43)
c.curve_to(49, 41, 54, 37, 54, 29); c.curve_to(54, 20, 49, 8, 32, 8); c.close_path()
c.set_source_rgb(1, 1, 1); c.fill()
c.set_operator(cairo.OPERATOR_CLEAR)
c.save(); c.translate(23, 31); c.scale(6.2, 6.8); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.fill()
c.save(); c.translate(41, 31); c.scale(6.2, 6.8); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.fill()
c.move_to(32, 38); c.line_to(29, 44); c.line_to(35, 44); c.close_path(); c.fill()
for x in (26, 32, 38): c.rectangle(x - 1, 49, 2, 7); c.fill()
save(s, "med_skull")
# 3) 번호 리본 (어두운 판 + 금테)
s, c = surf(64, 32)
def rr(c, x, y, w, h, r):
    c.new_sub_path(); c.arc(x + w - r, y + r, r, -math.pi / 2, 0); c.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    c.arc(x + r, y + h - r, r, math.pi / 2, math.pi); c.arc(x + r, y + r, r, math.pi, 1.5 * math.pi); c.close_path()
rr(c, 1, 1, 62, 30, 9); c.set_source(gold(c, 1, 31)); c.fill()
rr(c, 4, 4, 56, 24, 7); c.set_source_rgb(0.165, 0.11, 0.07); c.fill()
save(s, "med_ribbon")
# 4) 깃발 끝 (오른쪽 홈) 32x64 : 몸통은 색 판 + 금 선으로
s, c = surf(32, 64)
c.move_to(0, 4); c.line_to(30, 4); c.line_to(18, 32); c.line_to(30, 60); c.line_to(0, 60); c.close_path()
c.set_source_rgba(0.165, 0.11, 0.07, 0.94); c.fill_preserve(); c.set_line_width(3); c.set_source(gold(c, 4, 60)); c.stroke()
c.set_source_rgba(0.165, 0.11, 0.07, 0.94); c.rectangle(0, 5.6, 3, 52.8); c.fill()
save(s, "med_flag")
# 5) 별 (흰색)
s, c = surf(32, 32)
for i in range(10):
    r = 14 if i % 2 == 0 else 6
    a = -math.pi / 2 + i * math.pi / 5
    (c.move_to if i == 0 else c.line_to)(16 + r * math.cos(a), 17 + r * math.sin(a))
c.close_path(); c.set_source_rgb(1, 1, 1); c.fill()
save(s, "med_star")
# 6) 쪽지 (메모)
s, c = surf(32, 32)
rr(c, 5, 2, 22, 28, 3); c.set_source_rgb(0.48, 0.33, 0.09); c.fill()
rr(c, 7, 4, 18, 24, 2); c.set_source_rgb(0.96, 0.906, 0.776); c.fill()
c.set_source_rgb(0.48, 0.33, 0.09); c.set_line_width(1.6)
for y in (10, 15, 20): c.move_to(10, y); c.line_to(22, y); c.stroke()
save(s, "med_note")
# 7) 문 (입구)
s, c = surf(32, 32)
c.move_to(8, 28); c.line_to(8, 15); c.arc(16, 15, 8, math.pi, 2 * math.pi); c.line_to(24, 28); c.close_path()
c.set_source_rgb(1, 1, 1); c.fill()
save(s, "med_door")
# 8) 발자국 (흰색 · 위쪽이 앞)
s, c = surf(16, 32)
c.save(); c.translate(8, 12); c.scale(5.2, 9); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.set_source_rgb(1, 1, 1); c.fill()
c.save(); c.translate(8, 26); c.scale(4, 4.5); c.arc(0, 0, 1, 0, 2 * math.pi); c.restore(); c.fill()
save(s, "med_step")
print("ok")
