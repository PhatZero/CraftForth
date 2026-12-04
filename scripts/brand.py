"""Generate the CraftForth QA emblem as an uncompressed 32-bit TGA (WoW texture).
Original vector geometry, no external assets or dependencies.
"""
from math import hypot, sin, cos, pi
from struct import pack

SIZE = 64
SAMPLES = 4

def inside(x, y, poly):
    hit = False
    j = len(poly) - 1
    for i, (a, b) in enumerate(poly):
        c, d = poly[j]
        if (b > y) != (d > y) and x < (c-a)*(y-b)/(d-b)+a:
            hit = not hit
        j = i
    return hit

ANVIL = [(10,35),(20,31),(49,31),(54,35),(44,41),(36,41),(36,48),(45,49),(45,53),(19,53),(19,49),(28,47),(28,41),(20,41)]
HANDLE = [(38,17),(42,20),(30,38),(26,35)]
HAMMER = [(20,17),(26,9),(45,22),(39,30)]
FACE = [(22,17),(27,11),(43,22),(40,25)]
SPARKS = [[(47,29),(49,25),(50,30)],[(49,33),(54,30),(53,34)],[(45,27),(44,23),(48,26)]]
def pixel(x,y):
    r = hypot(x-32,y-32)
    if r>30.5: return (0,0,0,0)
    if r>28.5: return (210,174,101,255)
    if r>26.8: return (85,66,36,255)
    color=(int(24+max(0,28-r)*.5),int(29+max(0,28-r)*.5),int(36+max(0,28-r)*.5),255)
    if inside(x,y,ANVIL): color=(191,155,84,255) if y<37 else (132,104,58,255)
    if inside(x,y,HANDLE): color=(159,114,62,255)
    if inside(x,y,HAMMER): color=(177,185,192,255)
    if inside(x,y,FACE): color=(230,224,207,255)
    if any(inside(x,y,p) for p in SPARKS): color=(255,213,118,255)
    return color

def icon_bytes():
    # TGA origin top left; BGRA pixel order.
    data=bytearray(pack("<BBBHHBHHHHBB",0,0,2,0,0,0,0,0,SIZE,SIZE,32,0x28))
    for y in range(SIZE):
        for x in range(SIZE):
            samples=[pixel(x+(i+.5)/SAMPLES,y+(j+.5)/SAMPLES) for i in range(SAMPLES) for j in range(SAMPLES)]
            alpha=sum(p[3] for p in samples)
            rgb=[round(sum(p[k]*p[3] for p in samples)/alpha) if alpha else 0 for k in range(3)]
            data.extend((rgb[2],rgb[1],rgb[0],round(alpha/len(samples))))
    return bytes(data)
