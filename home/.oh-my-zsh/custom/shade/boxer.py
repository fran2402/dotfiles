#!/usr/bin/env python3
"""shade box: the running command writes to a pty the width of the box, and what it draws is
rendered inside a box under the prompt rail.

The shell starts this in preexec, reads "PID SLAVE" from it and points its stdout/stderr at SLAVE;
stdin stays the real terminal. In precmd it puts its fds back and sends SIGUSR1: the box is closed,
"done" is written back, and the process exits (or lingers, passing output through, while a stopped
job still holds the pty).

The pty is a small terminal: cursor moves, erases, colours and wraps are applied to a grid of the
rows still on screen, and changed rows are redrawn in place, so progress bars and programs that draw
side by side (fastfetch) come out right. The box gives way to plain output when it can't hold the
program: full-screen programs (alternate screen, absolute cursor moves, clear) get the whole
terminal, and a program waiting for a typed line gets its prompt moved under the box, where the
terminal's echo can follow it.

Env: SHADE_W box width, SHADE_ROWS / SHADE_COLS terminal size, SHADE_RAIL rail prefix (raw escapes),
SHADE_BC border colour escape, SHADE_TTY terminal path.
"""
import codecs, fcntl, os, pty, re, select, signal, struct, sys, termios, time, unicodedata

W = int(os.environ['SHADE_W'])
ROWS = int(os.environ.get('SHADE_ROWS', '40'))
COLS = int(os.environ.get('SHADE_COLS', '80'))
RAIL = os.environ.get('SHADE_RAIL', '')
BC = os.environ.get('SHADE_BC', '')
R = '\x1b[0m'
KEEP = max(ROWS - 3, 4)          # rows kept live (redrawable); older ones are left as drawn

master, slave = pty.openpty()
fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', ROWS, W, 0, 0))
tty = os.open(os.environ['SHADE_TTY'], os.O_WRONLY | os.O_NOCTTY)
ttydev = os.fstat(tty).st_rdev

# Programs set terminal modes on whichever fd they like; here stdout (the pty) and stdin (the real
# terminal) are different devices. The pty starts with the terminal's modes, and whatever a program
# changes on the pty is copied to the terminal (input flags, line discipline, control chars), so a
# program that goes raw through stdout really reads raw keys. The terminal gets its modes back at the end.
orig_modes = termios.tcgetattr(tty)
termios.tcsetattr(slave, termios.TCSANOW, orig_modes)
seen_modes = termios.tcgetattr(master)
modes_changed = False

def sync_modes():
    global seen_modes, modes_changed
    try:
        cur = termios.tcgetattr(master)
    except termios.error:
        return
    if cur == seen_modes:
        return
    seen_modes = cur
    try:
        new = termios.tcgetattr(tty)
        new[0], new[3], new[6] = cur[0], cur[3], cur[6]
        termios.tcsetattr(tty, termios.TCSANOW, new)
        modes_changed = True
    except termios.error:
        pass
signal.signal(signal.SIGINT, signal.SIG_IGN)
signal.signal(signal.SIGTSTP, signal.SIG_IGN)
signal.signal(signal.SIGHUP, signal.SIG_IGN)
signal.signal(signal.SIGTTOU, signal.SIG_IGN)   # changing the terminal's modes from the background
signal.signal(signal.SIGTTIN, signal.SIG_IGN)
wake_r, wake_w = os.pipe()
os.set_blocking(wake_w, False)
signal.set_wakeup_fd(wake_w)
signal.signal(signal.SIGUSR1, lambda *a: None)

out = []
def emit(s):
    out.append(s)
def flush():
    if out:
        data = ''.join(out).encode('utf-8', 'surrogateescape')
        out.clear()
        while data:
            try:
                n = os.write(tty, data)
                data = data[n:]
            except BlockingIOError:
                select.select([], [tty], [])
            except OSError:
                return


def width(c):
    if unicodedata.combining(c) or c in '\u200b\u200d\ufe0f':
        return 0
    return 2 if unicodedata.east_asian_width(c) in 'WF' else 1


# ---------------------------------------------------------------- colours

class Sgr:
    def __init__(self):
        self.flags, self.fg, self.bg, self.ul = set(), '', '', ''
        self.code = ''

    def apply(self, params):
        ps = params.split(';') if params else ['0']
        i = 0
        while i < len(ps):
            p = ps[i]
            if ':' in p:                         # 4:3 underline styles, 38:2::r:g:b
                head = p.split(':')[0]
                if head in ('38', '48', '58'):
                    v = p
                    if head == '38': self.fg = v
                    elif head == '48': self.bg = v
                    else: self.ul = v
                elif head == '4':
                    self.flags.discard('4'); self.flags.add(p)
                i += 1
                continue
            n = int(p) if p.isdigit() else 0
            if n == 0:
                self.flags.clear(); self.fg = self.bg = self.ul = ''
            elif n in (38, 48, 58):
                if i + 1 < len(ps) and ps[i + 1] == '5':
                    v = ';'.join(ps[i:i + 3]); i += 2
                elif i + 1 < len(ps) and ps[i + 1] == '2':
                    v = ';'.join(ps[i:i + 5]); i += 4
                else:
                    v = ''
                if n == 38: self.fg = v
                elif n == 48: self.bg = v
                else: self.ul = v
            elif n in (1, 2, 3, 4, 5, 7, 8, 9, 53):
                self.flags.add(str(n))
            elif n == 22: self.flags -= {'1', '2'}
            elif n == 23: self.flags.discard('3')
            elif n == 24: self.flags = {f for f in self.flags if not f.startswith('4')}
            elif n == 25: self.flags.discard('5')
            elif n == 27: self.flags.discard('7')
            elif n == 28: self.flags.discard('8')
            elif n == 29: self.flags.discard('9')
            elif n == 39: self.fg = ''
            elif n == 49: self.bg = ''
            elif n == 59: self.ul = ''
            elif 30 <= n <= 37 or 90 <= n <= 97: self.fg = str(n)
            elif 40 <= n <= 47 or 100 <= n <= 107: self.bg = str(n)
            i += 1
        self.code = ';'.join(sorted(self.flags) + [x for x in (self.fg, self.bg, self.ul) if x])


# ---------------------------------------------------------------- the box

BLANK = (' ', '')
CSI_RE = re.compile(r'\x1b\[([0-?]*)([ -/]*)([@-~])')

class Box:
    def __init__(self):
        self.rows = [[]]
        self.cy = self.cx = 0
        self.wrap = False
        self.saved = (0, 0)
        self.sgr = Sgr()
        self.drawn = 0             # live rows currently on screen (the cursor waits below them)
        self.dirty = None
        self.opened = False
        self.raw = False           # plain output from here on
        self.marker = False        # inside shade's own (already boxed) output

    # ---- grid
    def row(self, y):
        while len(self.rows) <= y:
            self.rows.append([])
        return self.rows[y]

    def touch(self, y):
        if self.dirty is None or y < self.dirty:
            self.dirty = y

    def put(self, ch):
        w = width(ch)
        if w == 0:
            r = self.row(self.cy)
            x = min(self.cx, len(r)) - 1
            if x >= 0:
                c, a = r[x]
                r[x] = (c + ch, a)
                self.touch(self.cy)
            return
        if self.wrap or self.cx + w > W:
            self.cy += 1; self.cx = 0; self.wrap = False
        r = self.row(self.cy)
        while len(r) < self.cx + w:
            r.append(BLANK)
        if r[self.cx][0] == '' and self.cx > 0:       # overwriting the right half of a wide char
            r[self.cx - 1] = BLANK
        r[self.cx] = (ch, self.sgr.code)
        if w == 2:
            r[self.cx + 1] = ('', self.sgr.code)
        self.cx += w
        if self.cx >= W:
            self.cx = W - 1; self.wrap = True
        self.touch(self.cy)

    def move(self, y=None, x=None):
        if y is not None:
            self.cy = max(0, y); self.row(self.cy)
        if x is not None:
            self.cx = min(max(0, x), W - 1)
        self.wrap = False

    # ---- drawing
    def frame(self, top):
        a, b = ('╭', '╮') if top else ('╰', '╯')
        return '\r' + RAIL + ' ' + BC + a + '─' * (W + 2) + b + R + '\x1b[K\n'

    def line(self, cells):
        s, cur, n = [], '', 0
        for c, a in cells[:W]:
            n += 1
            if c == '':
                continue
            if a != cur:
                s.append(R + ('\x1b[' + a + 'm' if a else ''))
                cur = a
            s.append(c)
        return ''.join(s) + R, n

    def count(self):
        n = len(self.rows)
        if n and not self.rows[-1] and self.cy == n - 1:
            n -= 1                                   # the empty row the cursor waits on isn't drawn yet
        return n

    def render(self):
        if self.dirty is None or self.raw:
            return
        n = self.count()
        if n == 0 and not self.opened:
            self.dirty = None
            return
        if not self.opened:
            emit(self.frame(True)); self.opened = True
        start = min(self.dirty, self.drawn)
        if self.drawn - start > 0:
            emit('\x1b[%dA' % (self.drawn - start))
        for y in range(start, n):
            text, w = self.line(self.rows[y])
            emit('\r' + RAIL + ' ' + BC + '│' + R + ' ' + text + ' ' * (W - w) + ' ' + BC + '│' + R + '\x1b[K\n')
        if n < self.drawn:                           # rows erased below: wipe them, come back up
            for _ in range(self.drawn - n):
                emit('\x1b[2K\n')
            emit('\x1b[%dA' % (self.drawn - n))
        self.drawn = max(n, start)
        self.dirty = None
        extra = len(self.rows) - KEEP                # rows that scroll away for good
        if extra > 0 and self.cy >= extra:
            del self.rows[:extra]
            self.cy -= extra
            self.drawn = max(0, self.drawn - extra)

    def close(self):
        self.render()
        if self.opened:
            emit(self.frame(False))
        self.opened = False
        self.rows, self.cy, self.cx, self.drawn, self.dirty, self.wrap = [[]], 0, 0, 0, None, False

    def go_raw(self, full, partial=False):
        """Stop boxing. full: the program wants the whole terminal. partial: move the line being
        typed into (a prompt) below the box."""
        if self.raw:
            return
        pending = ''
        if partial and self.rows[self.cy:] and any(c for c, _ in self.row(self.cy)):
            pending, _ = self.line(self.rows[self.cy])
            del self.rows[self.cy:]
            self.rows.append([])
            self.touch(self.cy)
        self.close()
        self.raw = True
        emit(pending)
        if full:
            fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack('HHHH', ROWS, COLS, 0, 0))
            try:
                os.killpg(os.tcgetpgrp(tty), signal.SIGWINCH)
            except OSError:
                pass

    # ---- input
    def feed(self, text):
        i, n = 0, len(text)
        while i < n:
            if self.marker:
                j = text.find('\x1b]7703;end\x07', i)
                if j < 0:
                    emit(text[i:]); return ''
                emit(text[i:j]); i = j + len('\x1b]7703;end\x07'); self.marker = False
                continue
            if self.raw:
                j = text.find('\x1b]7703;', i)
                if j < 0:
                    emit(text[i:]); return ''
                emit(text[i:j]); i = j
                end = text.find('\x07', i)
                if end < 0:
                    return text[i:]
                i = end + 1
                continue
            c = text[i]
            if c == '\x1b':
                if i + 1 >= n:
                    return text[i:]
                k = text[i + 1]
                if k == '[':
                    m = CSI_RE.match(text, i)
                    if not m:
                        if len(text) - i < 64:
                            return text[i:]
                        i += 2; continue
                    i = m.end()
                    self.csi(m.group(1), m.group(2), m.group(3), m.group(0))
                    if self.raw:
                        continue
                elif k in ']P_^X':
                    term = ('\x07', '\x1b\\') if k == ']' else ('\x1b\\',)
                    ends = [(text.find(t, i + 2), t) for t in term]
                    ends = [(e, t) for e, t in ends if e >= 0]
                    if not ends:
                        if len(text) - i < 1 << 20:
                            return text[i:]
                        i = n; continue
                    e, t = min(ends)
                    seq = text[i:e + len(t)]
                    i = e + len(t)
                    if k == ']':
                        body = seq[2:-len(t)]
                        if body == '7703;raw':
                            self.close(); self.marker = True
                            continue
                        if body.startswith('8;'):            # hyperlinks: dropped
                            continue
                    self.render(); emit(seq)                 # queries, titles, images: to the terminal
                elif k == '7':
                    self.saved = (self.cy, self.cx); i += 2
                elif k == '8':
                    self.move(*self.saved); i += 2
                elif k in '()*+#%':
                    i += 3
                elif k == 'M':
                    self.move(y=self.cy - 1); i += 2
                elif k == 'c':
                    i += 2; self.go_raw(True)
                else:
                    i += 2
                continue
            if c == '\n' or c == '\x0b' or c == '\x0c':
                self.cy += 1; self.row(self.cy); self.wrap = False
            elif c == '\r':
                self.cx = 0; self.wrap = False
            elif c == '\b':
                self.cx = max(0, self.cx - 1); self.wrap = False
            elif c == '\t':
                r = self.row(self.cy)
                nx = min(W - 1, (self.cx // 8 + 1) * 8)
                while len(r) < nx:
                    r.append(BLANK)
                self.cx = nx
            elif c == '\x07':
                emit(c)
            elif c < ' ' or c == '\x7f':
                pass
            else:
                j = i
                while j < n and text[j] >= ' ' and text[j] != '\x7f' and text[j] != '\x1b':
                    self.put(text[j]); j += 1
                i = j
                continue
            i += 1
        return ''

    def csi(self, p, inter, f, seq):
        if p[:1] in '?><=' and p:
            if p[0] == '?' and f in 'hl':
                modes = [int(x) for x in p[1:].split(';') if x.isdigit()]
                if f == 'h' and any(m in (47, 1047, 1049) for m in modes):
                    self.go_raw(True); emit(seq); return
                if 7 in modes:
                    return
            self.render(); emit(seq)
            return
        if inter:
            if f == 'q' or f == 'p':
                self.render(); emit(seq)
            return
        nums = [int(x) if x.isdigit() else 0 for x in p.split(';')] if p else []
        a = nums[0] if nums else 0
        a1 = a or 1
        if f == 'm':
            self.sgr.apply(p)
        elif f == 'A':
            self.move(y=self.cy - a1)
        elif f in 'Be':
            self.move(y=self.cy + a1)
        elif f in 'Ca':
            self.move(x=self.cx + a1)
        elif f == 'D':
            self.move(x=self.cx - a1)
        elif f == 'E':
            self.move(y=self.cy + a1, x=0)
        elif f == 'F':
            self.move(y=self.cy - a1, x=0)
        elif f in 'G`':
            self.move(x=a1 - 1)
        elif f in 'Hfd':
            self.go_raw(True); emit(seq)
        elif f == 'J':
            if a == 0:
                del self.row(self.cy)[self.cx:]
                del self.rows[self.cy + 1:]
                self.touch(self.cy)
            elif a == 1:
                for y in range(self.cy):
                    self.rows[y] = []
                r = self.row(self.cy)
                for x in range(min(self.cx + 1, len(r))):
                    r[x] = BLANK
                self.touch(0)
            else:
                self.go_raw(True); emit(seq)
        elif f == 'K':
            r = self.row(self.cy)
            if a == 0:
                del r[self.cx:]
            elif a == 1:
                for x in range(min(self.cx + 1, len(r))):
                    r[x] = BLANK
            else:
                r.clear()
            self.touch(self.cy)
        elif f == 'X':
            r = self.row(self.cy)
            for x in range(self.cx, min(self.cx + a1, len(r))):
                r[x] = BLANK
            self.touch(self.cy)
        elif f == 'P':
            del self.row(self.cy)[self.cx:self.cx + a1]; self.touch(self.cy)
        elif f == '@':
            r = self.row(self.cy)
            r[self.cx:self.cx] = [BLANK] * a1
            del r[W:]
            self.touch(self.cy)
        elif f == 'L':
            self.row(self.cy)
            self.rows[self.cy:self.cy] = [[] for _ in range(a1)]; self.touch(self.cy)
        elif f == 'M':
            del self.rows[self.cy:self.cy + a1]; self.row(self.cy); self.touch(self.cy)
        elif f == 's' and not p:
            self.saved = (self.cy, self.cx)
        elif f == 'u' and not p:
            self.move(*self.saved)
        elif f in 'nctu':
            self.render(); emit(seq)


# ---------------------------------------------------------------- waiting for a typed line?

def wants_line():
    """A foreground process blocked reading the terminal in line mode: its prompt must sit where
    the terminal echoes what is typed."""
    try:
        if not termios.tcgetattr(tty)[3] & termios.ICANON:
            return False                     # raw mode: the program echoes through us (readline, REPLs)
        pg = os.tcgetpgrp(tty)
    except OSError:
        return False
    for pid in os.listdir('/proc'):
        if not pid.isdigit():
            continue
        try:
            with open('/proc/%s/stat' % pid) as fh:
                st = fh.read()
            if int(st[st.rindex(')') + 2:].split()[2]) != pg:
                continue
            with open('/proc/%s/wchan' % pid) as fh:
                if fh.read().strip() != 'wait_woken':
                    continue
            for fd in os.listdir('/proc/%s/fd' % pid):
                try:
                    if os.stat('/proc/%s/fd/%s' % (pid, fd)).st_rdev == ttydev:
                        return True
                except OSError:
                    pass
        except (OSError, ValueError):
            continue
    return False


# ---------------------------------------------------------------- main loop

sys.stdout.write('%d %s\n' % (os.getpid(), os.ttyname(slave)))
sys.stdout.flush()

box = Box()
dec = codecs.getincrementaldecoder('utf-8')('surrogateescape')
rest = ''
ending = False
last_out = time.monotonic()
checked = 0.0
eof = False

def take(data):
    global rest, last_out
    sync_modes()
    rest = box.feed(rest + dec.decode(data))
    last_out = time.monotonic()

while not eof:
    timeout = 0.15 if not box.raw else None
    try:
        r, _, _ = select.select([master, wake_r], [], [], timeout)
    except InterruptedError:
        continue
    if wake_r in r:
        try:
            sig = os.read(wake_r, 64)
        except BlockingIOError:
            sig = b''
        if signal.SIGUSR1 in sig:
            ending = True
    if master in r:
        try:
            data = os.read(master, 65536)
        except OSError:
            data = b''; eof = True
        if data:
            take(data)
            # coalesce a burst before drawing
            while True:
                rr, _, _ = select.select([master], [], [], 0.004)
                if not rr:
                    break
                try:
                    more = os.read(master, 65536)
                except OSError:
                    eof = True; break
                if not more:
                    break
                take(more)
                if len(out) > 2000:
                    break
    sync_modes()
    if ending:
        # everything the command wrote is in the pty already: drain it
        while True:
            rr, _, _ = select.select([master], [], [], 0)
            if not rr:
                break
            try:
                data = os.read(master, 65536)
            except OSError:
                break
            if not data:
                break
            take(data)
        if rest and not box.raw:
            box.feed(rest + '\x00')
        if not box.raw:
            box.close()
        flush()
        if modes_changed:
            try:
                termios.tcsetattr(tty, termios.TCSANOW, orig_modes)
            except termios.error:
                pass
        sys.stdout.write('done\n'); sys.stdout.flush()
        sys.stdout.close()
        # a stopped job may still hold the pty: keep passing its output through until it lets go
        os.close(slave)
        box.raw = True
        while True:
            try:
                rr, _, _ = select.select([master], [], [], None)
                data = os.read(master, 65536)
            except InterruptedError:
                continue
            except OSError:
                break
            if not data:
                break
            sync_modes()
            emit(dec.decode(data)); flush()
        break
    box.render()
    flush()
    now = time.monotonic()
    if not box.raw and now - last_out > 0.3 and now - checked > 0.25:
        checked = now
        if wants_line():
            box.go_raw(False, partial=True)
            flush()
