#!/usr/bin/env python3
"""Builds Loomy/Theme/ThemePalette+Colors.swift from the source palettes in docs/design/palettes.md.

Each theme starts from a tint and an accent seed per appearance. Backgrounds, surfaces and text are mixed
from the tint; secondary text, accent, status and category colors are moved in lightness (hue kept) until
they meet WCAG AA against the background and surface. ThemeContrastTests re-checks the output in Swift.

Usage: scripts/generate-theme-palettes.py > Loomy/Theme/ThemePalette+Colors.swift
"""
import colorsys, json, sys

def h2rgb(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
def rgb2h(c): return '#%02X%02X%02X'%tuple(round(max(0,min(1,x))*255) for x in c)
def lum(c):
    f=lambda x: x/12.92 if x<=0.03928 else ((x+0.055)/1.055)**2.4
    r,g,b=map(f,c); return 0.2126*r+0.7152*g+0.0722*b
def cr(a,b):
    la,lb=sorted([lum(a),lum(b)],reverse=True); return (la+0.05)/(lb+0.05)
def mix(a,b,t): return tuple(a[i]*(1-t)+b[i]*t for i in range(3))
BADGE_TINT=0.15  # badges fill with the color itself at up to this opacity (ThemeTokens.badgeFillOpacity)
def adjust(seed, backs, target, darker, badge_on=None):
    """Move lightness (keeping hue/saturation) until contrast >= target against every back.
    With badge_on, also against that surface tinted with the color itself (badge text on its own fill)."""
    h,l,s=colorsys.rgb_to_hls(*seed)
    for _ in range(400):
        c=h2rgb(rgb2h(colorsys.hls_to_rgb(h,l,s)))  # check the value that is actually shipped (8-bit hex)
        backs_c=backs+([mix(badge_on,c,BADGE_TINT)] if badge_on else [])
        if all(cr(c,b)>=target for b in backs_c): return c
        l=l-0.0025 if darker else l+0.0025
        l=max(0,min(1,l))
    raise SystemExit(f'cannot reach {target} for {rgb2h(seed)}')

WHITE,BLACK=(1,1,1),(0,0,0)
# Status and category seeds per appearance. Light mode has room for strong colors, because they end up dark on
# white. On dark cards the same strength glares, so only green and red (money) are strong there.
SEEDS={
 'light':{'success':'#1F9D5B','danger':'#DB3A3A','info':'#2F78D0',
          'online':'#2F78D0','inPerson':'#0097B2',
          'school':'#E06A00','university':'#9A4FCB'},
 'dark':{'success':'#2FA866','danger':'#F03A3A','info':'#4B80BF',
         'online':'#3F78D0','inPerson':'#3896A0',
         'school':'#C27C3A','university':'#9668B8'}}
VIVID_TARGET=4.6  # these sit closer to the AA minimum to keep their hue: orange turns brown, red pink, teal grey
VIVID={('light','school'),('light','inPerson'),('dark','danger')}
# Chart slices, told apart from each other and free of the green and red that mean money.
CHART=['#3D7FD9','#E08A1E','#9457C8','#1FA3A3','#D65A9A','#7C8794']
CHART_TARGET=3.0  # WCAG minimum for graphics; slices are not text
TEXT_TARGET=5.0       # accent, status and category colors (AA asks 4.5)
SECONDARY_TARGET=5.5  # small captions and amounts
GREY=(0.5,0.5,0.5)
THEMES=[ # id, display name, tint, accent light seed, accent dark seed  (from docs/design/palettes.md, dark accents softened
 # and kept away from danger red, school orange and university purple, so red only ever means money owed)
 ('loomy','Loomy','#80CBC4','#018790','#80CBC4'),   # palettes 2/3
 ('oceanic','Oceanic','#00B7B5','#1F6671','#6CBFC4'), # palette 2
 ('berry','Berry','#EF88AD','#A04D69','#EA94C4'),     # palette 5
 ('earth','Earth','#EAB2A0','#A76F6F','#E3D0B8'),     # palette 7
 ('naval','Naval','#547792','#34507E','#E0CE84'),     # palette 11
 ('misty','Misty','#F4F0E4','#44A194','#8CC9BE'),     # palette 10
]
out={}; report=[]
for tid,name,tint,al,ad in THEMES:
    t=h2rgb(tint); res={}
    for mode in ('light','dark'):
        if mode=='light':
            # A very light tint (Misty's cream) is used as the background itself so cards still stand out.
            light_tint = lum(t) > 0.8
            soft=t if light_tint else mix(t,GREY,0.3)  # calmer than the raw tint, so a full screen of it is easy on the eyes
            bg=mix(WHITE,soft,0.8 if light_tint else 0.17); surface=mix(WHITE,soft,0.1 if light_tint else 0.025)
            text=mix(BLACK,t,0.12); darker=True; aseed=h2rgb(al)
            bg,surface,text=(h2rgb(rgb2h(c)) for c in (bg,surface,text))  # use the shipped 8-bit values
            sec=adjust(mix((0.40,0.40,0.40),t,0.1),[bg,surface],SECONDARY_TARGET,True,badge_on=surface)
        else:
            soft=mix(t,GREY,0.45)  # dark grey with a hint of the tint; near-black makes light text glare
            lift=0.16  # dark tints (Naval, Oceanic) need more of it to get away from black
            while cr(mix(BLACK,soft,lift),BLACK)<1.19: lift+=0.005
            bg=mix(BLACK,soft,lift); surface=mix(BLACK,soft,lift*1.55)
            text=mix(mix(WHITE,BLACK,0.08),t,0.06); darker=False; aseed=h2rgb(ad)
            bg,surface,text=(h2rgb(rgb2h(c)) for c in (bg,surface,text))  # use the shipped 8-bit values
            sec=adjust(mix((0.62,0.62,0.62),t,0.1),[bg,surface],SECONDARY_TARGET,False,badge_on=surface)
        tok={'background':bg,'surface':surface,'text':text,'secondaryText':sec,
             'accent':adjust(aseed,[bg,surface],TEXT_TARGET,darker)}  # tinted buttons are text
        for k,v in SEEDS[mode].items():
            tok[k]=adjust(h2rgb(v),[surface,bg],VIVID_TARGET if (mode,k) in VIVID else TEXT_TARGET,darker,badge_on=surface)  # also drawn as text on the background (lock screen)
        # text on a filled accent (buttons): whichever of black/white reads better
        tok['onAccent']=WHITE if cr(WHITE,tok['accent'])>=cr(BLACK,tok['accent']) else BLACK
        res[mode]={k:rgb2h(v) for k,v in tok.items()}
        res[mode]['chart']=[rgb2h(adjust(h2rgb(c),[surface],CHART_TARGET,darker)) for c in CHART]
        worst=min(cr(tok['text'],bg),cr(tok['text'],surface))
        report.append(f"{name:8} {mode:5} text {worst:5.2f}  secondary {min(cr(sec,bg),cr(sec,surface)):4.2f}  accent {min(cr(tok['accent'],bg),cr(tok['accent'],surface)):4.2f}  onAccent {cr(tok['onAccent'],tok['accent']):4.2f}  bg {res[mode]['background']} surface {res[mode]['surface']} accent {res[mode]['accent']}")
    out[tid]={'name':name,**res}
print('\n'.join(report), file=sys.stderr)

# ---- Swift output ----
t = out
keys = ["background","surface","text","secondaryText","accent","onAccent","success","danger","info","online","inPerson","school","university"]
out = []
w = out.append
w("//")
w("//  ThemePalette+Colors.swift")
w("//  Loomy")
w("//")
w("//  Generated by scripts/generate-theme-palettes.py — do not edit by hand.")
w("//  ThemeContrastTests checks every pair against WCAG AA.")
w("//")
w("")
w("extension ThemePalette {")
w("    /// The resolved colors for this palette in one appearance.")
w("    nonisolated func colors(isDark: Bool) -> ThemeColors {")
w("        switch (self, isDark) {")
for pid, p in t.items():
    for mode in ["light","dark"]:
        w(f"        case (.{pid}, {'true' if mode=='dark' else 'false'}):")
        w("            ThemeColors(")
        vals = p[mode]
        lines = [f"                {k}: RGB(0x{vals[k][1:]})" for k in keys]
        lines.append("                chart: [" + ", ".join(f"RGB(0x{c[1:]})" for c in vals["chart"]) + "]")
        w(",\n".join(lines))
        w("            )")
w("        }")
w("    }")
w("}")
print("\n".join(out))
