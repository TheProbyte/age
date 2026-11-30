# Painted icon set for Iron Frontier: each icon is a standalone 24x24 SVG
# with its own gradients (so Godot can import the files directly).
# Regenerate with:  python3 tools/paint_icons.py ui/painted  (then remove _all.json)
import os, sys
OUT = sys.argv[1] if len(sys.argv) > 1 else "svg"
os.makedirs(OUT, exist_ok=True)
OL = "#1d130c"  # outline ink

MAT = {
 "gold":   ["#fff3b0", "#f2c14e", "#a8701a"],
 "wheat":  ["#ffeeaa", "#e8b648", "#a06c1c"],
 "bark":   ["#a8784a", "#6e4627", "#3e2516"],
 "steel":  ["#ffffff", "#c9d2da", "#6f7a84"],
 "brass":  ["#ffe7a6", "#c9a04e", "#74521d"],
 "red":    ["#ff9a7c", "#c9412f", "#6e1a12"],
 "blue":   ["#a7c4f0", "#3f68b0", "#1b2d5c"],
 "coat":   ["#b08a60", "#6e4e33", "#3a2718"],
 "skin":   ["#f8d8b8", "#e0b48e", "#a9764f"],
 "felt":   ["#5a524c", "#2a2622", "#121010"],
 "iron":   ["#b4bbc2", "#646c74", "#2c3136"],
 "plaster":["#fffdf6", "#eadfc8", "#b5a481"],
 "roof":   ["#d0705a", "#8a3a2a", "#4a1a12"],
 "sail":   ["#ffffff", "#f0e8d2", "#bfb08a"],
 "wood":   ["#c08a55", "#7a5233", "#43291a"],
 "stone":  ["#d9d3c6", "#9c9483", "#5e584d"],
 "leaf":   ["#a3b45a", "#5f7a2e", "#2e3f16"],
 "cream":  ["#ffffff", "#f1e9d6", "#c8b996"],
}

class Icon:
    def __init__(self, name):
        self.name = name
        self.defs = []
        self.body = []
        self.n = 0
    def grad(self, mat, x1=0, y1=0, x2=0, y2=1):
        self.n += 1
        gid = f"{self.name}-g{self.n}"
        a, b, c = MAT[mat] if isinstance(mat, str) else mat
        self.defs.append(f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
                         f'<stop offset="0" stop-color="{a}"/><stop offset=".5" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></linearGradient>')
        return f"url(#{gid})"
    def rgrad(self, stops, cx=.4, cy=.35, r=.75):
        self.n += 1
        gid = f"{self.name}-r{self.n}"
        st = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
        self.defs.append(f'<radialGradient id="{gid}" cx="{cx}" cy="{cy}" r="{r}">{st}</radialGradient>')
        return f"url(#{gid})"
    def add(self, s):
        self.body.append(s)
    def shape(self, tag, attrs, fill, ow=.8):
        self.add(f'<{tag} {attrs} fill="{fill}" stroke="{OL}" stroke-width="{ow}" stroke-linejoin="round"/>')
    def line(self, d, color, w, ow=None):
        # A painted line: dark underlay then color.
        if ow is None:
            ow = w + .9
        self.add(f'<path d="{d}" fill="none" stroke="{OL}" stroke-width="{ow}" stroke-linecap="round" stroke-linejoin="round"/>')
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
    def hi(self, d, w=.7, a=.55):
        self.add(f'<path d="{d}" fill="none" stroke="#fff" stroke-opacity="{a}" stroke-width="{w}" stroke-linecap="round"/>')
    def detail(self, d, color, w=.5, a=1):
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-opacity="{a}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>')
    def shadow(self, cx=12, cy=21.6, rx=7.5, ry=1.4):
        self.add(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#000" fill-opacity=".32"/>')
    def svg(self):
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="128" height="128">'
                f'<defs>{"".join(self.defs)}</defs>{"".join(self.body)}</svg>')

ICONS = []
def icon(label):
    def deco(fn):
        ICONS.append((fn.__name__, label, fn))
        return fn
    return deco

@icon("Food")
def food(i):
    i.shadow(12, 21.8, 5, 1.1)
    for d in ["M12 21.2V10.5", "M12 21.2 8.3 11.8", "M12 21.2l3.7-9.4"]:
        i.line(d, "#d6a63c", 1.15)
    g = i.grad("wheat")
    for cx, cy, rot in [(7.4, 8.4, -24), (16.6, 8.4, 24), (12, 6.2, 0)]:
        i.add(f'<g transform="rotate({rot} {cx} {cy})">')
        i.detail(f"M{cx} {cy-3.6}v-2", "#f3d27a", .35)
        i.detail(f"M{cx-.6} {cy-3.3}l-.7-1.7M{cx+.6} {cy-3.3}l.7-1.7", "#f3d27a", .3)
        i.shape("ellipse", f'cx="{cx}" cy="{cy}" rx="2.05" ry="3.7"', g)
        for k in range(3):
            y = cy - 1.8 + k * 1.5
            i.detail(f"M{cx-1.5} {y}q1.5 1 3 0", "#9a6418", .4)
        i.detail(f"M{cx} {cy-3.2}V{cy+3.2}", "#9a6418", .3, .7)
        i.hi(f"M{cx-1.1} {cy-1.8}q-.2 1.4 .1 2.8", .55, .6)
        i.add('</g>')
    i.shape("path", 'd="M9.3 14.7h5.4l.4 2.6H8.9z"', i.grad("red"))
    i.hi("M9.7 15.3h4.4", .45, .5)

@icon("Wood")
def wood(i):
    i.shadow(12, 21.4, 9, 1.3)
    end = i.rgrad([(0, "#f7e2b6"), (.6, "#d6aa6c"), (1, "#a8783f")], .42, .38, .7)
    bark = i.grad("bark")
    for cx, cy in [(7.3, 16.2), (16.7, 16.2), (12, 8.4)]:
        i.shape("circle", f'cx="{cx}" cy="{cy}" r="4.4"', bark)
        i.shape("circle", f'cx="{cx}" cy="{cy}" r="3.2"', end, .5)
        i.add(f'<circle cx="{cx}" cy="{cy}" r="2.1" fill="none" stroke="#a6743a" stroke-width=".45"/>')
        i.add(f'<circle cx="{cx}" cy="{cy}" r="1.05" fill="none" stroke="#a6743a" stroke-width=".4"/>')
        i.add(f'<circle cx="{cx+.15}" cy="{cy+.1}" r=".3" fill="#7a4f24"/>')
        i.detail(f"M{cx+.4} {cy-.3}l2.3-1.6", "#8a5a2a", .35, .8)
        i.hi(f"M{cx-3.3} {cy-1.6}a3.9 3.9 0 0 1 2.3-2.4", .6, .45)

@icon("Gold")
def gold(i):
    i.shadow(11.5, 21.3, 8.5, 1.3)
    side = i.grad(["#d9a338", "#a8701a", "#6e4610"])
    top = i.grad("gold")
    for k, y in enumerate([17.8, 15.4, 13.0]):
        i.shape("path", f'd="M2.6 {y}v1.2c0 1.3 2.7 2.4 6 2.4s6-1.1 6-2.4V{y}"', side, .6)
        i.shape("ellipse", f'cx="8.6" cy="{y}" rx="6" ry="2.4"', top, .6)
        i.detail(f"M4.4 {y-.2}a4.3 1.6 0 0 1 8.4 0", "#fff6c8", .35, .6)
    face = i.rgrad([(0, "#fff8c8"), (.45, "#f6c84f"), (1, "#a8701a")], .38, .32, .78)
    i.shape("circle", 'cx="16.2" cy="13.4" r="5.6"', face)
    i.add('<circle cx="16.2" cy="13.4" r="4.1" fill="none" stroke="#9a6614" stroke-width=".5"/>')
    i.add('<circle cx="16.2" cy="13.4" r="3.6" fill="none" stroke="#fff0b0" stroke-width=".3" stroke-opacity=".7"/>')
    i.shape("path", 'd="M16.2 10.9l.8 1.6 1.7.2-1.3 1.2.4 1.7-1.6-.9-1.6.9.4-1.7-1.3-1.2 1.7-.2z"', "#c99227", .4)
    i.hi("M12.4 11.2a4.6 4.6 0 0 1 3-2.6", .8, .7)

def _settler(i, ox=0.0, s=1.0):
    def T(x, y):
        return f"{ox + x*s:.2f} {y*s + (1-s)*21:.2f}"
    i.shape("path", f'd="M{T(4.4,21.4)}C{T(4.4,16.6)} {T(7.9,13.8)} {T(12,13.8)}S{T(19.6,16.6)} {T(19.6,21.4)}z"', i.grad("coat"))
    i.shape("path", f'd="M{T(10,14.1)}L{T(12,17.6)}L{T(14,14.1)}z"', i.grad("cream"), .5)
    i.detail(f"M{T(8.2,15.2)}L{T(10.4,20.6)}M{T(15.8,15.2)}L{T(13.6,20.6)}", "#a07a52", .45)
    i.add(f'<circle cx="{ox+12.9*s:.2f}" cy="{19.2*s+(1-s)*21:.2f}" r="{.35*s:.2f}" fill="#d9b25a"/>')
    i.shape("circle", f'cx="{ox+12*s:.2f}" cy="{9.6*s+(1-s)*21:.2f}" r="{3.5*s:.2f}"', i.rgrad([(0, "#fbe0c4"), (.6, "#e0b48e"), (1, "#a9764f")], .4, .35, .8))
    i.shape("path", f'd="M{T(6.3,7.9)}L{T(12,4.1)}L{T(17.7,7.9)}C{T(16.2,8.9)} {T(14.2,9.4)} {T(12,9.4)}S{T(7.8,8.9)} {T(6.3,7.9)}z"', i.grad("felt"))
    i.detail(f"M{T(7.2,8.1)}C{T(8.6,8.8)} {T(10.3,9.1)} {T(12,9.1)}S{T(15.4,8.8)} {T(16.8,8.1)}", "#c9a04e", .45)
    i.hi(f"M{T(9.6,5.9)}L{T(12,4.6)}", .5, .4)

@icon("Population")
def pop(i):
    i.shadow(12, 21.7, 7.6, 1.1)
    _settler(i)

@icon("Age up")
def age(i):
    sun = i.rgrad([(0, "#fffbe0"), (.5, "#ffd257"), (1, "#e07b1a")], .5, .8, .9)
    for a in range(0, 181, 30):
        import math
        r = math.radians(180 + a)
        x1, y1 = 12 + math.cos(r)*7.2, 16.6 + math.sin(r)*7.2
        x2, y2 = 12 + math.cos(r)*10.6, 16.6 + math.sin(r)*10.6
        i.line(f"M{x1:.2f} {y1:.2f}L{x2:.2f} {y2:.2f}", "#ffc94a", 1.2)
    i.shape("path", 'd="M5.6 16.8a6.4 6.4 0 0 1 12.8 0z"', sun)
    i.hi("M7.6 13.6a5 5 0 0 1 3-2.6", .7, .7)
    i.shape("path", 'd="M1.6 17.2c3-1.6 5.6-1 8 .2s5.8 1.6 8.6-.2 4.2-.6 4.2-.6v4.6H1.6z"', i.grad("leaf"))
    i.detail("M3.2 19.4c2.4-.8 4.6-.4 6.6.4", "#c9d07a", .4, .7)

@icon("Sound")
def sound(i):
    i.shape("path", 'd="M3.4 9.2h4.2l5.2-4.4v14.4l-5.2-4.4H3.4z"', i.grad("iron"))
    i.add('<path d="M3.4 9.2h4.2v5.6H3.4z" fill="#1d130c" fill-opacity=".25"/>')
    i.hi("M8.2 8.6l3.6-3", .6, .6)
    i.line("M15.6 9.2a4 4 0 0 1 0 5.6", "#f1e9d6", 1.25)
    i.line("M18.3 6.6a7.6 7.6 0 0 1 0 10.8", "#f1e9d6", 1.25)

@icon("Menu")
def menu(i):
    g = i.grad("brass")
    for y in (6, 11, 16):
        i.shape("rect", f'x="4" y="{y}" width="16" height="2.6" rx="1.3"', g, .6)
        i.hi(f"M5.4 {y+.7}h13", .4, .55)

@icon("Idle Settler")
def idle(i):
    i.shadow(9.6, 21.7, 6, 1)
    _settler(i, -2.4, .86)
    for d in ["M14.4 3.2h4l-4 4h4", "M18.6 9.4h2.8l-2.8 2.8h2.8"]:
        i.line(d, "#f1e9d6", 1.1)

def _saber(i, mirror=False):
    def X(x):
        return 24 - x if mirror else x
    def P(pts):
        return " ".join(f"{X(x):.2f} {y:.2f}" if isinstance(x, float) or isinstance(x, int) else x for x, y in pts)
    i.shape("path", f'd="M{X(6.4)} 17.4C{X(10.2)} 14.6 {X(14.8)} 9.8 {X(19.2)} 3.8C{X(17.9)} 7.6 {X(12.9)} 13.8 {X(7.6)} 18.6z"', i.grad("steel", 0, 0, 1, 1), .6)
    i.hi(f"M{X(8)} 16.6C{X(11.6)} 14 {X(15.4)} 10 {X(18.4)} 5.4", .45, .7)
    i.shape("path", f'd="M{X(3.6)} 15.4l1.2-1.1 4.6 4.6-1.1 1.2z"', i.grad("brass"), .55)
    i.line(f"M{X(5.9)} 18.7l-2 2", "#5a3a22", 1.4)
    i.shape("circle", f'cx="{X(3.4)}" cy="21.1" r=".95"', i.grad("brass"), .5)

@icon("Army")
def army(i):
    i.shadow(12, 21.9, 8, 1)
    _saber(i, False)
    i.add('<g transform="translate(24 0) scale(-1 1)">')
    _saber(i, False)
    i.add('</g>')

@icon("Pathfinder")
def hero(i):
    i.shadow(12, 21.9, 7, 1)
    i.shape("circle", 'cx="12" cy="11.6" r="9"', i.grad("brass"))
    i.shape("circle", 'cx="12" cy="11.6" r="7.1"', i.rgrad([(0, "#fffaf0"), (.7, "#eadfc8"), (1, "#c2b08a")], .45, .4, .8), .6)
    for d in ["M12 5v1.2", "M12 17v1.2", "M5.4 11.6h1.2", "M17.4 11.6h1.2"]:
        i.detail(d, "#5a4a32", .5)
    i.detail("M8.3 7.9l.6.6M15.7 7.9l-.6.6M8.3 15.3l.6-.6M15.7 15.3l-.6-.6", "#8a7a5a", .4)
    i.shape("path", 'd="M12 5.2l2.1 6.4H9.9z"', i.grad("red"), .5)
    i.shape("path", 'd="M12 18l-2.1-6.4h4.2z"', i.grad("iron"), .5)
    i.shape("circle", 'cx="12" cy="11.6" r=".9"', i.grad("brass"), .4)
    i.hi("M5.2 8.4a7.6 7.6 0 0 1 4.4-4.2", .8, .6)

@icon("Town Hall")
def home(i):
    i.shadow(12, 21.4, 9, 1.2)
    i.shape("rect", 'x="15.2" y="4.2" width="2.2" height="4.6"', i.grad("stone"), .5)
    i.shape("path", 'd="M4.2 20.8v-8.6L12 5.6l7.8 6.6v8.6z"', i.grad("plaster", 0, 0, 1, 1))
    i.detail("M4.4 15.6h15.2M8 12.6v8.2M16 12.6v8.2M8 15.6l-3.6 3.6M16 15.6l3.6 3.6", "#6b4a30", .55)
    i.shape("path", 'd="M2.2 12.6 12 4.2l9.8 8.4-1.4 1.6L12 7 3.6 14.2z"', i.grad("roof"))
    i.detail("M5.6 10.6l1 1.1M8.6 8.1l1 1.1M15.4 8.1l-1 1.1M18.4 10.6l-1 1.1", "#4a1a12", .4, .7)
    i.hi("M4 12.6 12 5.6", .5, .45)
    i.shape("path", 'd="M10.1 20.8v-3.9a1.9 1.9 0 0 1 3.8 0v3.9z"', i.grad("wood"), .55)
    i.shape("rect", 'x="5.4" y="16.4" width="2" height="2.4"', i.grad(["#9fb7c8", "#4a6070", "#25313a"]), .45)
    i.shape("rect", 'x="16.6" y="16.4" width="2" height="2.4"', i.grad(["#9fb7c8", "#4a6070", "#25313a"]), .45)
    i.shape("path", 'd="M12 8.4l1.4 1.2v1.6h-2.8V9.6z"', i.grad("brass"), .4)

@icon("Box select")
def box(i):
    i.add(f'<rect x="3.4" y="3.4" width="13.2" height="13.2" fill="#f1e9d6" fill-opacity=".14" stroke="{OL}" stroke-width="2" stroke-dasharray="2.6 1.6"/>')
    i.add('<rect x="3.4" y="3.4" width="13.2" height="13.2" fill="none" stroke="#f1e9d6" stroke-width="1.1" stroke-dasharray="2.6 1.6"/>')
    i.shape("path", 'd="M12.4 11.4l8.6 3.3-3.6 1.3 2.6 3.4-1.6 1.2-2.6-3.4-2.2 3z"', i.grad("cream"), .7)

@icon("Attack-move")
def attack(i):
    i.shadow(11, 21.8, 7, 1)
    i.shape("path", 'd="M5.2 17.6 17.6 5.2l2.8-1.2-1.2 2.8L6.8 19.2z"', i.grad("steel", 0, 0, 1, 1), .6)
    i.hi("M7 17 18 6", .45, .7)
    i.shape("path", 'd="M3.4 15.2l1.2-1.2 5 5-1.2 1.2z"', i.grad("brass"), .55)
    i.line("M5.6 18.4l-2.2 2.2", "#5a3a22", 1.4)
    for d in ["M13.2 14.2l3 3-3 3", "M17.2 14.2l3 3-3 3"]:
        i.line(d, "#ff6a4a", 1.4)

@icon("Stance")
def stance(i):
    i.shadow(12, 22.2, 6, .9)
    i.shape("path", 'd="M12 2.6l8 3v5.8c0 5.1-3.5 8.8-8 10.4-4.5-1.6-8-5.3-8-10.4V5.6z"', i.grad("brass"))
    i.shape("path", 'd="M12 4.2l6.5 2.4v4.8c0 4.2-2.8 7.3-6.5 8.7-3.7-1.4-6.5-4.5-6.5-8.7V6.6z"', i.grad("blue", 0, 0, 1, 1), .5)
    i.shape("path", 'd="M11 4.6h2v15h-2zM5.6 9.6h12.8v2H5.6z"', i.grad("cream"), .4)
    i.hi("M6.4 7.2l5-1.9", .6, .6)

@icon("Town Bell")
def bell(i):
    i.shadow(12, 22.4, 7, 1)
    i.shape("rect", 'x="6.4" y="3" width="11.2" height="2" rx=".6"', i.grad("wood"), .55)
    i.line("M12 5v2", "#5a4a32", .9)
    i.shape("path", 'd="M6.4 16.8c0-6.2 2.4-9.8 5.6-9.8s5.6 3.6 5.6 9.8l1.8 2.2H4.6z"', i.grad("brass", 0, 0, 1, 0))
    i.add('<path d="M4.6 19h14.8l-1.8-2.2H6.4z" fill="#74521d" fill-opacity=".55"/>')
    i.detail("M6.8 15.4h10.4", "#74521d", .5)
    i.hi("M8.6 15c0-3.6.8-5.8 2.2-6.8", .9, .65)
    i.shape("circle", 'cx="12" cy="20.6" r="1.4"', i.grad("iron"), .5)

@icon("Upgrade")
def upgrade(i):
    i.shadow(12, 21.6, 8, 1.1)
    i.shape("path", 'd="M3.4 9.6h12.4c2.6 0 4.8 1.2 5.4 3.1h-5.1l-1.8 2.4v2.2h2.8v3.1H6.9v-3.1h2.8v-2.2C6.5 14.6 4.2 12.6 3.4 9.6z"', i.grad("iron"))
    i.hi("M4.4 10.4h11.4", .6, .6)
    i.shape("path", 'd="M14.6 2.4l2.2 2.2-5.8 5.8-2.2-2.2z"', i.grad("wood", 0, 0, 1, 1), .5)
    i.shape("path", 'd="M15.2 1.2l4 4-1.8 1.8-4-4z"', i.grad("iron", 0, 0, 1, 1), .5)
    for d in ["M19.6 8.2l1.6-.8", "M18.8 6.2l2-1.4", "M20.2 10l1.4.3"]:
        i.line(d, "#ffd257", .8, 1.4)

@icon("Shipment")
def ship(i):
    i.add('<path d="M1.6 21.2c1.4-.8 2.8-.8 4.2 0s2.8.8 4.2 0 2.8-.8 4.2 0 2.8.8 4.2 0 2.8-.8 4.2 0v1.6H1.6z" fill="#3f68b0" fill-opacity=".8"/>')
    i.line("M12 2.4v12.6", "#6e4627", .9)
    i.shape("path", 'd="M12.7 3.6c4 1.6 5.6 5.2 4.4 8.8h-4.4z"', i.grad("sail", 0, 0, 1, 0), .6)
    i.shape("path", 'd="M11.3 5.6c-3.2 1.4-4.4 4.2-3.4 6.8h3.4z"', i.grad("sail", 1, 0, 0, 0), .6)
    i.detail("M13.6 6.4c1.6.8 2.4 2.2 2.4 4", "#bfb08a", .45)
    i.shape("path", 'd="M12 2l3.2 1.2L12 4.4z"', i.grad("red"), .4)
    i.shape("path", 'd="M2.4 14.4h19.2l-2.8 5.4H5.2z"', i.grad("wood"))
    i.detail("M3.6 16h16.8", "#e9c26a", .55)
    i.hi("M4 14.9h16", .45, .5)

@icon("Rally / move")
def flag(i):
    i.shadow(7, 22, 3.5, .8)
    i.line("M6.4 21.4V4.2", "#7a5233", 1.4)
    i.shape("circle", 'cx="6.4" cy="3.2" r="1.2"', i.grad("brass"), .5)
    i.shape("path", 'd="M7.2 4.6c3-1.2 5.4 1 8.4 0s3.4-.8 4.4-.4l-2 3.6 2 3.6c-1-.4-1.6-.6-4.4.4s-5.4-1.2-8.4 0z"', i.grad("red"))
    i.detail("M10.6 5.4v6.2", "#6e1a12", .4, .6)
    i.hi("M8 5.4c2.6-.8 4.6.8 7.2.2", .5, .5)

@icon("Make gate")
def gate(i):
    i.shadow(12, 21.8, 9, 1.1)
    i.shape("path", 'd="M3 21.2V10.6a9 9 0 0 1 18 0v10.6z"', i.grad("stone"))
    i.detail("M3.4 14h2.2M18.4 14h2.2M3.4 17.6h2.2M18.4 17.6h2.2M5 7.4l1.6 1M19 7.4l-1.6 1M12 1.8v1.8", "#5e584d", .45)
    i.shape("path", 'd="M5.4 21.2v-10.4a6.6 6.6 0 0 1 13.2 0v10.4z"', i.grad("wood", 0, 0, 1, 0), .6)
    i.detail("M12 4.4v16.8", OL, .6)
    i.detail("M8.4 6v15.2M15.6 6v15.2", "#43291a", .35, .7)
    for y in (11.6, 16.8):
        i.add(f'<rect x="5.6" y="{y}" width="12.8" height="1.1" fill="#3a3532" stroke="{OL}" stroke-width=".3"/>')
    i.shape("circle", 'cx="10.6" cy="14.6" r=".75"', i.grad("brass"), .35)
    i.shape("circle", 'cx="13.4" cy="14.6" r=".75"', i.grad("brass"), .35)

@icon("Market")
def trade(i):
    i.shadow(12, 21.8, 6, .9)
    b = i.grad("brass")
    i.shape("path", 'd="M11.2 4.2h1.6v15.4h-1.6z"', b, .5)
    i.shape("rect", 'x="7.6" y="19.2" width="8.8" height="1.6" rx=".5"', b, .5)
    i.shape("rect", 'x="3.6" y="6.2" width="16.8" height="1.4" rx=".6"', b, .5)
    i.shape("circle", 'cx="12" cy="4" r="1.1"', b, .4)
    i.detail("M5 7.4 2.8 13M5 7.4 7.4 13M19 7.4l-2.2 5.6M19 7.4l2.4 5.6", "#5a4a32", .4)
    i.shape("path", 'd="M2.2 13.2a2.9 2.9 0 0 0 5.8 0z"', b, .55)
    i.shape("path", 'd="M16 13.2a2.9 2.9 0 0 0 5.8 0z"', b, .55)
    i.shape("ellipse", 'cx="18.9" cy="12.6" rx="1.6" ry=".6"', i.grad("gold"), .35)
    i.shape("ellipse", 'cx="18.9" cy="11.8" rx="1.6" ry=".6"', i.grad("gold"), .35)

@icon("Volley")
def volley(i):
    for cx, cy, r in [(6, 15, 3), (18.4, 14.4, 2.8), (12, 18.4, 3.2)]:
        i.add(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#9a958c" fill-opacity=".85" stroke="{OL}" stroke-width=".5"/>')
    i.shape("path", 'd="M12 1.8l2.1 5.6 5.8-1.9-3.2 5.2 5.2 3.1-6 .6.6 6-4.5-3.9-4.5 3.9.6-6-6-.6 5.2-3.1-3.2-5.2 5.8 1.9z"', i.rgrad([(0, "#fffbe0"), (.4, "#ffc94a"), (1, "#d2481e")], .5, .55, .7))
    i.shape("circle", 'cx="12" cy="11.4" r="2.4"', i.rgrad([(0, "#ffffff"), (1, "#ffe48a")]), .3)

@icon("Cancel")
def cancel(i):
    i.shape("path", 'd="M5.4 3.6 12 10.2l6.6-6.6 1.8 1.8-6.6 6.6 6.6 6.6-1.8 1.8-6.6-6.6-6.6 6.6-1.8-1.8 6.6-6.6-6.6-6.6z"', i.grad("red", 0, 0, 1, 1))
    i.hi("M6 4.8l5.6 5.6", .5, .5)

@icon("Locked")
def lock(i):
    i.shadow(12, 21.9, 6.5, .9)
    i.line("M8.2 10.6V7.6a3.8 3.8 0 0 1 7.6 0v3", "#c9d2da", 1.5, 2.6)
    i.shape("rect", 'x="5" y="10.2" width="14" height="10.6" rx="1.8"', i.grad("brass"))
    i.hi("M6.4 11.6h11.2", .5, .55)
    i.shape("path", 'd="M12 13.4a1.3 1.3 0 0 1 .7 2.4l.5 2.4h-2.4l.5-2.4a1.3 1.3 0 0 1 .7-2.4z"', "#2a1a10", .3)

@icon("Renown")
def renown(i):
    i.shadow(12, 22.2, 5, .8)
    i.shape("path", 'd="M8.4 2.4h3l1.6 7.6-3.2.4z"', i.grad("red"), .5)
    i.shape("path", 'd="M15.6 2.4h-3l-1.6 7.6 3.2.4z"', i.grad("blue"), .5)
    for side in (-1, 1):
        for k in range(4):
            y = 18.6 - k * 2.6
            x = 12 + side * (5.6 + (1.2 if k in (1, 2) else 0))
            i.shape("ellipse", f'cx="{x:.2f}" cy="{y:.2f}" rx=".9" ry="1.7" transform="rotate({side * (35 - k * 18)} {x:.2f} {y:.2f})"', i.grad("leaf"), .4)
    i.shape("circle", 'cx="12" cy="14.4" r="5.2"', i.rgrad([(0, "#fff8c8"), (.45, "#f6c84f"), (1, "#a8701a")], .38, .32, .78))
    i.shape("path", 'd="M12 10.8l1.1 2.2 2.4.3-1.8 1.6.5 2.4-2.2-1.2-2.2 1.2.5-2.4-1.8-1.6 2.4-.3z"', "#c99227", .45)
    i.hi("M8.6 12.4a3.8 3.8 0 0 1 2.4-2.2", .7, .7)

@icon("Halt")
def stop(i):
    i.shape("path", 'd="M8.2 2.6h7.6l5.6 5.6v7.6l-5.6 5.6H8.2l-5.6-5.6V8.2z"', i.grad("red", 0, 0, 1, 1))
    i.add('<path d="M8.8 4h6.4l4.8 4.8v6.4l-4.8 4.8H8.8L4 15.2V8.8z" fill="none" stroke="#f1e9d6" stroke-width=".7"/>')
    i.shape("rect", 'x="6.4" y="10.6" width="11.2" height="2.8" rx=".6"', i.grad("cream"), .5)
    i.hi("M8.6 3.6h6.2", .5, .5)

@icon("Mute")
def mute(i):
    i.shape("path", 'd="M3.4 9.2h4.2l5.2-4.4v14.4l-5.2-4.4H3.4z"', i.grad("iron"))
    i.hi("M8.2 8.6l3.6-3", .6, .6)
    i.line("M15.2 8.8l6 6.4M21.2 8.8l-6 6.4", "#ff6a4a", 1.5)

@icon("Settings")
def settings(i):
    import math
    pts = []
    for k in range(16):
        a = math.radians(k * 22.5 - 11.25)
        r = 9.4 if k % 2 == 0 else 7.2
        pts.append(f"{12 + math.cos(a) * r:.2f} {12 + math.sin(a) * r:.2f}")
    # Square teeth: each tooth spans two points at the outer radius.
    teeth = []
    for k in range(8):
        a0 = math.radians(k * 45 - 12)
        a1 = math.radians(k * 45 + 12)
        a2 = math.radians(k * 45 + 22.5)
        teeth += [(9.6, a0), (9.6, a1), (7.2, a1 + .05), (7.2, a2 + .38)]
    d = "M" + " L".join(f"{12 + math.cos(a) * r:.2f} {12 + math.sin(a) * r:.2f}" for r, a in teeth) + "z"
    i.shape("path", f'd="{d}"', i.grad("brass", 0, 0, 1, 1))
    i.shape("circle", 'cx="12" cy="12" r="5"', i.grad("brass", 1, 1, 0, 0), .5)
    i.shape("circle", 'cx="12" cy="12" r="2.2"', "#2a2622", .5)
    i.hi("M7.4 8.2a6 6 0 0 1 3.4-2.4", .7, .6)

@icon("Groups")
def group(i):
    i.shadow(12, 21.8, 9, 1)
    _settler(i, -5.2, .7)
    _settler(i, 5.2, .7)
    _settler(i, 0, .86)

@icon("Ransom")
def ransom(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M8.6 7.6c-3.4 2.4-5 6-4.4 9.4.5 2.8 3.6 4.2 7.8 4.2s7.3-1.4 7.8-4.2c.6-3.4-1-7-4.4-9.4z"', i.grad("cream", 0, 0, 1, 1))
    i.detail("M7.6 12.6c1.2 3.4 1 6-.4 7.8M15.4 11.6c1.2 2.6 1.4 5.4.6 8.4", "#b3a27c", .45)
    i.shape("path", 'd="M8.2 4.2c1.2 1.2 2.4 1.8 3.8 1.8s2.6-.6 3.8-1.8l-.6 3.6H8.8z"', i.grad("cream"), .55)
    i.line("M8.4 7.8h7.2", "#8a3a2a", 1)
    i.shape("circle", 'cx="12" cy="14.8" r="3"', i.rgrad([(0, "#fff8c8"), (.45, "#f6c84f"), (1, "#a8701a")], .38, .32, .78), .55)
    i.detail("M12 13v3.6M10.8 13.8h1.8a.9.9 0 0 1 0 1.8h-1.2a.9.9 0 0 0 0 1.8H13", "#8a5a12", .45)

@icon("Rail")
def rail(i):
    for k, (y, w) in enumerate([(21, 18), (17.4, 14), (14.2, 10.4), (11.4, 7.6)]):
        i.add(f'<rect x="{12 - w / 2:.2f}" y="{y:.2f}" width="{w}" height="{1.5 - k * .2:.2f}" rx=".3" fill="#7a5233" stroke="{OL}" stroke-width=".4"/>')
    i.line("M4.6 22.6 9.6 9.6", "#c9d2da", 1.1)
    i.line("M19.4 22.6 14.4 9.6", "#c9d2da", 1.1)
    i.shape("rect", 'x="7.4" y="2.6" width="9.2" height="5.6" rx=".8"', i.grad("wood"), .6)
    i.detail("M8.4 4.4h7.2M8.4 6.2h7.2", "#43291a", .4)
    i.shape("circle", 'cx="9.2" cy="8.8" r="1.3"', i.grad("iron"), .45)
    i.shape("circle", 'cx="14.8" cy="8.8" r="1.3"', i.grad("iron"), .45)
    i.shape("circle", 'cx="12" cy="1.6" r="1"', i.rgrad([(0, "#ffffff"), (.5, "#7ff0e4"), (1, "#1c8f86")], .5, .5, .6), .35)

@icon("Treasure")
def treasure(i):
    i.shadow(12, 21.8, 9, 1.1)
    i.add('<ellipse cx="12" cy="9.6" rx="7" ry="3.4" fill="#ffd257" fill-opacity=".35"/>')
    i.shape("path", 'd="M3.6 11.6h16.8v8.6H3.6z"', i.grad("wood"))
    i.shape("path", 'd="M4.4 11.6c.4-4.4 3.4-6.6 7.6-6.6s7.2 2.2 7.6 6.6z"', i.grad("wood", 0, 0, 0, 1), .7)
    i.shape("path", 'd="M5.2 10.8c1-2.2 3.6-3.2 6.8-3.2s5.8 1 6.8 3.2z"', i.rgrad([(0, "#fffbe0"), (.5, "#ffd257"), (1, "#c98a1a")], .5, .7, .7), .5)
    for x in (6.4, 9.6, 12.8, 15.6):
        i.add(f'<circle cx="{x}" cy="{10.4 - (1 if x in (9.6, 12.8) else 0)}" r=".9" fill="#f2c14e" stroke="#8a5a12" stroke-width=".3"/>')
    for x in (5.6, 17.2):
        i.add(f'<rect x="{x}" y="11.6" width="1.4" height="8.6" fill="#c9a04e" stroke="{OL}" stroke-width=".35"/>')
    i.shape("rect", 'x="10.6" y="13.4" width="2.8" height="3.2" rx=".4"', i.grad("brass"), .45)
    i.add('<circle cx="12" cy="14.6" r=".45" fill="#2a1a10"/>')

@icon("Aether")
def aether(i):
    i.add('<circle cx="12" cy="12" r="10" fill="#4ff0dc" fill-opacity=".16"/>')
    i.shadow(12, 22, 4, .8)
    i.shape("path", 'd="M12 1.8l5 6.6-1.8 10.4L12 21.6l-3.2-2.8L7 8.4z"', i.grad(["#e6fffb", "#4fd8c8", "#156a66"], 0, 0, 1, 1))
    i.detail("M12 1.8v19.8M7 8.4l5 1.4 5-1.4M8.8 18.8 12 9.8l3.2 9", "#0f4f4c", .45, .7)
    i.hi("M8.2 8.2 11.4 3.4", .8, .8)
    i.add('<circle cx="12" cy="9.8" r="1.3" fill="#ffffff" fill-opacity=".85"/>')

@icon("Aether Surge")
def surge(i):
    i.add('<circle cx="12" cy="12" r="10.4" fill="#4ff0dc" fill-opacity=".2"/>')
    i.shape("path", 'd="M13.8 1.6 5.4 13.4h5.4L9 22.4l9.6-12.6h-5.6z"', i.grad(["#ffffff", "#7ff0e4", "#1c8f86"], 0, 0, 1, 1))
    i.hi("M13 3.4 7.6 11.6", .7, .8)

@icon("Crate")
def crate(i):
    i.shadow(12, 21.6, 9, 1.1)
    i.shape("rect", 'x="3.6" y="5.2" width="16.8" height="15.4" rx=".6"', i.grad("wood", 0, 0, 1, 1))
    i.detail("M3.8 9.4h16.4M3.8 13.6h16.4M3.8 17.6h16.4", "#43291a", .4, .8)
    i.shape("path", 'd="M5 6.6h2.2l11.8 12.6v1.4h-2.2L5 8z"', i.grad("wood", 1, 0, 0, 1), .5)
    for x, y in [(3.6, 5.2), (18.4, 5.2), (3.6, 18.6), (18.4, 18.6)]:
        i.add(f'<rect x="{x}" y="{y}" width="2" height="2" fill="#c9a04e" stroke="{OL}" stroke-width=".35"/>')
    i.hi("M5.2 5.9h13.6", .5, .45)

@icon("Make wall")
def wall(i):
    i.shadow(12, 21.8, 9.6, 1)
    for k in range(5):
        x = 3.6 + k * 4.2
        h = 14.6 + (k % 2) * 1.2
        i.shape("path", f'd="M{x - 1.6:.2f} 21V{21 - h + 2.2:.2f}L{x:.2f} {21 - h:.2f}L{x + 1.6:.2f} {21 - h + 2.2:.2f}V21z"', i.grad("bark", 0, 0, 1, 0), .55)
        i.hi(f"M{x - .9:.2f} 20V{21 - h + 2.6:.2f}", .4, .4)
    for y in (10.4, 16):
        i.add(f'<rect x="1.4" y="{y}" width="21.2" height="1.2" fill="#5a4030" stroke="{OL}" stroke-width=".35"/>')

@icon("Farming")
def farm(i):
    i.shadow(12, 21.8, 7, 1)
    for d in ["M8 21V9.5", "M8 21 5 11", "M8 21l3-9.6"]:
        i.line(d, "#d6a63c", 1.0)
    g = i.grad("wheat")
    for cx, cy, rot in [(5.2, 9.4, -20), (10.8, 9.4, 20), (8, 7.6, 0)]:
        i.shape("ellipse", f'cx="{cx}" cy="{cy}" rx="1.5" ry="2.9" transform="rotate({rot} {cx} {cy})"', g, .55)
    i.shape("path", 'd="M13.2 19.6l2.2-2.2 1.4 1.4-2.2 2.2z"', i.grad("wood", 0, 0, 1, 1), .5)
    i.shape("path", 'd="M15.8 17.6c3.8-1 6-4.4 5.6-8.6-1.6 3.4-3.8 5.4-6.6 6.6z"', i.grad("steel", 0, 0, 1, 1), .6)
    i.hi("M17 15.4c2-1.2 3.4-3 4-5.2", .45, .7)

@icon("Woodcutting")
def axe(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M5.2 20.6 15.6 6.4l1.6 1.2L6.8 21.8z"', i.grad("wood", 0, 0, 1, 1), .6)
    i.shape("path", 'd="M13.4 3.4c2.6-.8 5.6 0 7.6 2.2l-4.4 6c-1.6-1.4-3.4-1.8-5.4-1.4z"', i.grad("steel", 0, 0, 1, 1))
    i.hi("M14 4.4c1.8-.4 3.8.2 5.4 1.6", .55, .75)
    i.detail("M11.8 9.6l2.8-3.8", "#5d6670", .45)

@icon("Mining")
def pick(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M10.6 7.6l1.6-.8 6.4 14-1.6.8z"', i.grad("wood", 0, 0, 1, 1), .6)
    i.shape("path", 'd="M3 9.6C6 4.6 12 2.6 19.6 4.4c-6.6.6-11 2.6-14.6 7z"', i.grad("iron", 0, 0, 1, 1))
    i.hi("M5 8.4C8 5.4 12.4 4 17 4.4", .5, .6)
    i.shape("ellipse", 'cx="16.6" cy="18.2" rx="1.6" ry="1.1"', i.grad("gold"), .4)

@icon("Hunting")
def hunt(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M5.4 3.2c6.4 2.6 9.8 7.8 9.2 15.6l-1.4.4C13.8 12.2 10.6 7.6 4.6 4.6z"', i.grad("wood", 0, 0, 1, 1), .6)
    i.line("M5 3.9 14 19", "#efe6d2", .45, .9)
    i.line("M3.6 18.4 19.6 5.2", "#7a5233", .9)
    i.shape("path", 'd="M19.6 5.2l1.8-1.2-.6 2.6z"', i.grad("iron"), .45)
    i.shape("path", 'd="M3.6 18.4l-1 .6.8.8 1-.4zM4.4 17.6l-1.6-.2.6 1.2z"', i.grad("red"), .35)

@icon("Infantry")
def musket(i):
    i.shadow(12, 21.8, 8, 1)
    i.shape("path", 'd="M2.6 18.6l3.4-1.4 1.4 2.4-3.6 1.6z"', i.grad("wood"), .55)
    i.shape("path", 'd="M5.2 17.6 18.8 5.6l1.2 1.2L7 19.2z"', i.grad("wood", 0, 0, 1, 1), .55)
    i.line("M8 15.6 21.4 3.4", "#9aa3ab", .7)
    i.shape("path", 'd="M20.6 2.4l1.6-.6-.6 1.6-2.6 2.4-.4-.8z"', i.grad("steel"), .4)
    i.shape("rect", 'x="7.6" y="15.4" width="1.6" height="1" transform="rotate(-42 8.4 15.9)"', i.grad("brass"), .35)
    i.hi("M6.6 17.4l11-9.8", .4, .45)

@icon("Cavalry")
def horse(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M5 20.4C2.8 13 5.4 4 12 4s9.2 9 7 16.4h-3.6c1.8-5.8.2-12.6-3.4-12.6S6.8 14.6 8.6 20.4z"', i.grad("iron", 0, 0, 1, 1))
    for x, y in [(6.4, 16), (6.2, 11.6), (8.4, 7.6), (15.6, 7.6), (17.8, 11.6), (17.6, 16)]:
        i.add(f'<circle cx="{x}" cy="{y}" r=".6" fill="#2a2622"/>')
    i.hi("M6.2 12C6.8 8 9 5.4 12 5.2", .55, .6)

@icon("Artillery")
def cannon(i):
    i.shadow(12, 21.8, 9, 1.1)
    i.shape("path", 'd="M4.4 13.2 18.6 6.4c1.2-.6 2.4.2 2.4 1.4v.6c0 .8-.4 1.4-1.2 1.6L6 15.8z"', i.grad("brass", 0, 0, 0, 1))
    i.hi("M6 13 18.6 7.2", .5, .6)
    i.shape("path", 'd="M3.6 14.6l5.6-2 1.6 4.6-6 1.6z"', i.grad("wood"), .55)
    i.shape("circle", 'cx="9.6" cy="17.4" r="3.4"', i.grad("wood", 0, 0, 1, 1))
    i.add('<circle cx="9.6" cy="17.4" r="1" fill="#3a2718" stroke="#1d130c" stroke-width=".4"/>')
    i.detail("M9.6 14.2v6.4M6.4 17.4h6.4M7.4 15.2l4.4 4.4M11.8 15.2l-4.4 4.4", "#43291a", .45)

@icon("Defences")
def tower(i):
    i.shadow(12, 21.8, 7, 1)
    i.shape("path", 'd="M6.4 21V9.2h11.2V21z"', i.grad("stone", 0, 0, 1, 0))
    i.detail("M6.6 12.4h10.8M6.6 15.8h10.8M6.6 19h10.8M10 9.4v3M14 12.6v3.2M10 16v3", "#5e584d", .45)
    for x in (5.6, 9.4, 13.2):
        i.shape("rect", f'x="{x}" y="5.4" width="2.6" height="3.8"', i.grad("stone"), .5)
    i.shape("rect", 'x="5" y="8.6" width="14" height="1.4"', i.grad("stone"), .5)
    i.shape("path", 'd="M10.6 21v-3.4a1.4 1.4 0 0 1 2.8 0V21z"', "#2a1a10", .4)
    i.line("M12 5.4V1.8", "#5a3a22", .7)
    i.shape("path", 'd="M12.4 1.8h4l-1 1.2 1 1.2h-4z"', i.grad("red"), .4)

if __name__ == "__main__":
    import json
    out = []
    for name, label, fn in ICONS:
        ic = Icon(name)
        fn(ic)
        s = ic.svg()
        open(os.path.join(OUT, f"{name}.svg"), "w").write(s)
        out.append([name, label, s])
    json.dump(out, open(os.path.join(OUT, "_all.json"), "w"))
    print(len(out), "icons")
