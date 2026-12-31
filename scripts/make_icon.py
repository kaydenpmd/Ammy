"""App icon: an album cover, sent. Albums' black tile, a little larger, with two waves leaving it to the right in Albums' two grays, fading as they go. Issun's icon is the other half of the sentence: the same two waves arriving at a speech bubble. Black on white, and white on the system's own dark background for dark mode, like Albums.

    python scripts/make_icon.py Ammy/AppIcon.icon ammy-icon.png

writes the document that Xcode makes the app's icon from, and the light icon as a picture for Kayden's Source. app_icon.py says more about both."""
import math
import sys
from PIL import ImageDraw
from app_icon import S, gradient, save_picture, shape, squircle, write_document


def wave(cx, cy, r, w, phi, n=160):
    """A thick arc about (cx, cy), phi degrees either side of pointing right, with round ends, as SF Symbols draws its waves."""
    def at(radius, deg):
        a = math.radians(deg)
        return (cx + radius * math.cos(a), cy + radius * math.sin(a))
    def cap(deg, turn):
        ex, ey = at(r, deg)
        a = math.radians(deg) + turn
        return [(ex + w / 2 * math.cos(a + math.pi * i / 32), ey + w / 2 * math.sin(a + math.pi * i / 32))
                for i in range(1, 32)]
    pts = [at(r + w / 2, -phi + 2 * phi * i / n) for i in range(n + 1)]
    pts += cap(phi, 0)
    pts += [at(r - w / 2, phi - 2 * phi * i / n) for i in range(n + 1)]
    pts += cap(-phi, math.pi)
    return pts


# The cover is one of Albums' tiles, a little larger (300 on Albums' 274), with its corner in proportion. The waves are centered on the cover, so they appear to be leaving it, and thick enough to stay two waves at 40 px (2.9 px each there).
COVER, WAVE, FIRST_GAP, GAP, SPREAD = 300, 74, 92, 50, 38
R1 = COVER / 2 + FIRST_GAP + WAVE / 2
R2 = R1 + WAVE + GAP
# Centering the box would leave the solid cover pulling the picture left. This puts its center of weight on the icon's center line, near enough.
CX = S / 2 - (R2 + WAVE / 2 - COVER / 2) / 2 + 30
CY = S / 2

h = COVER / 2
# Each outline with its color in the light icon and in the dark one.
cover = squircle(CX - h, CY - h, CX + h, CY + h, 46 / 274 * COVER), (20, 20, 22), (250, 250, 252)
near = wave(CX, CY, R1, WAVE, SPREAD), (88, 88, 92), (172, 172, 178)
far = wave(CX, CY, R2, WAVE, SPREAD), (160, 160, 166), (104, 104, 110)

write_document(sys.argv[1], "system-light", [("Cover", [shape("cover", *cover)]), ("Waves", [shape("near-wave", *near), shape("far-wave", *far)])])

SS = 4  # supersample for smooth edges
img = gradient(((255, 255, 255), (238, 238, 242)), S * SS)
for points, light, _ in (cover, near, far):
    ImageDraw.Draw(img).polygon([(x * SS, y * SS) for x, y in points], fill=light)
save_picture(img, sys.argv[2])
