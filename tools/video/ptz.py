"""The camera of the filmed game: stands still, turns and zooms. Metres on the ice <-> places in the picture.
Rink as in sim/rink.gd: x along it (0 = red line), y across it (far boards = +HW), z up."""
import numpy as np
HL, HW, R = 30.48, 12.95, 8.53          # a 200 x 85 ft rink
BLUE, GOAL = 7.77, 27.13                # middle of the blue line, goal line 11 ft from the end
W, H = 1920, 1080

def rot(pan, tilt, roll):               # pan 0 = straight across, plus = to the right; tilt plus = down
    f = np.array([np.sin(pan)*np.cos(tilt), np.cos(pan)*np.cos(tilt), -np.sin(tilt)])
    r = np.array([np.cos(pan), -np.sin(pan), 0]); d = np.cross(f, r)          # right, down, forward
    c, s = np.cos(roll), np.sin(roll)
    return np.array([c*r + s*d, -s*r + c*d, f])

def see(C, v, P):                       # v = pan, tilt, roll, log of the zoom (focal length in pixels)
    q = (np.asarray(P, float) - C) @ rot(*v[:3]).T
    z = np.where(q[..., 2] > .3, q[..., 2], np.nan)
    f = np.exp(v[3]); return np.stack([W/2 + f*q[..., 0]/z, H/2 + f*q[..., 1]/z], -1)

def ice(C, v, uv, z=0.0):               # where a place in the picture is on the ice (z: that high above it)
    uv = np.asarray(uv, float); f = np.exp(v[3])
    d = np.stack([(uv[..., 0]-W/2)/f, (uv[..., 1]-H/2)/f, np.ones(uv.shape[:-1])], -1) @ rot(*v[:3])
    t = (z - C[2]) / np.where(d[..., 2] < -1e-6, d[..., 2], np.nan)
    return C[:2] + d[..., :2]*t[..., None]

def boards(n=60):                       # the foot of the boards, all round
    a = np.linspace(0, np.pi/2, n//4); pts = []
    for sx, sy, k in ((1, 1, 0), (-1, 1, 1), (-1, -1, 2), (1, -1, 3)):
        t = a + k*np.pi/2; pts += list(zip(sx*(HL-R) + R*np.cos(t), sy*(HW-R) + R*np.sin(t)))
    pts.append(pts[0]); pts = np.array(pts); out = []
    for p, q in zip(pts[:-1], pts[1:]):
        m = max(int(np.hypot(*(q-p))/.25), 1); out += [p + (q-p)*k/m for k in range(m)]
    return np.c_[np.array(out), np.zeros(len(out))]
