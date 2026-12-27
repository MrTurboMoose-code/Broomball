"""A stand-in for the noray helper, on this PC only, to test joining by code. Usage: fake_helper.py direct|relay [seconds]
relay: gives out a dead direct address, so the game has to fall back to the relay (which, like the real one, knows people by address and port)."""
import socket, sys, threading, time, random
mode, secs = sys.argv[1], float(sys.argv[2]) if len(sys.argv) > 2 else 40
base = 18890 if mode == "direct" else 18990
people = {}                                    # oid -> dict(pid, conn, addr, relay)
reg = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); reg.bind(("127.0.0.1", base + 1))
def register():
    while True:
        try: d, a = reg.recvfrom(999)
        except OSError: continue
        for p in people.values():
            if p["pid"] == d.decode(errors="ignore"): p["addr"] = a; reg.sendto(b"OK", a)
def relay_for(p):                              # a port that stands for p: whatever arrives is passed to p, from the sender's own port
    if p["relay"]: return
    s = p["relay"] = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.bind(("127.0.0.1", 0))
    def go():
        while True:
            try: d, a = s.recvfrom(4096)
            except OSError: continue
            for q in people.values():
                if q["addr"] == a and q["relay"]: q["relay"].sendto(d, p["addr"]); p["n"] += 1
    threading.Thread(target=go, daemon=True).start()
def serve(c):
    me, buf = None, b""
    while True:
        try: d = c.recv(999)
        except OSError: return
        if not d: return
        buf += d
        while b"\n" in buf:
            l, buf = buf.split(b"\n", 1); w = l.decode().split(" ", 1)
            if w[0] == "register-host":
                oid = "code%d" % random.randrange(10**6); me = people[oid] = dict(pid="pid%d" % random.randrange(10**9), conn=c, addr=None, relay=None, n=0)
                c.sendall(f"set-oid {oid}\nset-pid {me['pid']}\n".encode())
            elif w[0] in ("connect", "connect-relay"):
                q = people.get(w[1])
                if not q: c.sendall(f"{w[0]} no such host\n".encode()); continue
                for a, b in ((me, q), (q, me)):
                    if w[0] == "connect": a["conn"].sendall(("connect 127.0.0.1:%d\n" % (b["addr"][1] if mode == "direct" else 9)).encode())
                    else: relay_for(a); relay_for(b); a["conn"].sendall(("connect-relay %d\n" % b["relay"].getsockname()[1]).encode())
def accept(t):
    while True: threading.Thread(target=serve, args=(t.accept()[0],), daemon=True).start()
t = socket.create_server(("127.0.0.1", base))
for f, a in ((register, ()), (accept, (t,))): threading.Thread(target=f, args=a, daemon=True).start()
time.sleep(secs); print(mode, "helper: people", len(people), "packets relayed", sum(p["n"] for p in people.values()))
