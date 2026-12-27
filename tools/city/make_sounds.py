"""Makes every sound of the game from scratch. Usage: python make_sounds.py <out folder>"""
import sys, wave, numpy as np
O = sys.argv[1]; SR = 22050; R = np.random.default_rng(8)
def save(n, x, vol=.8):
    x = np.asarray(x); x = x/max(1e-9, np.abs(x).max())*vol; w = wave.open(f'{O}/{n}.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x*32767).astype('<i2').tobytes()); w.close(); print(n, round(len(x)/SR, 1), 's')
def noise(sec, shape):                       # Noise with a chosen spectrum; made with an FFT, so it loops without a click.
    n = int(sec*SR); f = np.fft.rfftfreq(n, 1/SR); return np.fft.irfft(shape(np.maximum(f, 1))*np.exp(1j*R.uniform(0, 6.283, len(f))), n)
def band(lo, hi, p=1.0): return lambda f: (1/(1+(lo/f)**4))*(1/(1+(f/hi)**4))/f**p
def slow(n, k, lo, hi): t = np.arange(n)/n; v = sum(np.sin(2*np.pi*(j*t+R.random()))/j for j in range(1, k)); v = (v-v.min())/(v.max()-v.min()); return lo+(hi-lo)*v
def env(n, a, d): t = np.arange(n)/SR; return np.minimum(t/a, 1)*np.exp(-t/d)
def put(x, at, y, g=1.0):                    # Adds a sound; what runs past the end wraps to the start.
    i = (int(at*SR)+np.arange(len(y))) % len(x); np.add.at(x, i, y*g)
w = noise(9, band(120, 900, .6)); save('wind', w*slow(len(w), 7, .55, 1), .7)
save('tyres', noise(5, band(90, 420, .5))+.5*noise(5, lambda f: np.exp(-((f-310)/60)**2)*.004), .7)
b = np.zeros(int(4*SR)); t = 0.0
while t < 4: put(b, t, env(900, .001, .008)*R.normal(0, 1, 900)*.6+env(900, .001, .012)*np.sin(2*np.pi*R.uniform(120, 190)*np.arange(900)/SR), R.uniform(.5, 1)); t += R.uniform(.05, .075)
save('bricks', b, .7)
n = int(1.7*SR); t = np.arange(n)/SR
def ding(f): return sum(a*np.sin(2*np.pi*f*m*t+R.random())*np.exp(-t/d) for m, a, d in ((1,1,.5),(2.76,.5,.25),(5.4,.28,.12),(1.004,.7,.5)))*np.minimum(t/.001, 1)
x = ding(2250); d2 = np.zeros(n); k = int(.16*SR); d2[k:] = ding(2310)[:-k]; save('bell', x+d2, .55)
n = int(24*SR); c = 1.0*noise(24, band(45, 260, 1.0)); c /= np.abs(c).max(); c = c*slow(n, 6, .5, .9)+.06*(lambda q: q/np.abs(q).max())(noise(24, band(300, 1500, .7)))
for at in (3.1, 3.7, 4.2, 11.8, 12.3, 18.9, 19.6, 20.1):      # Seagulls far away.
    m = int(.42*SR); tt = np.arange(m)/m; f = 1250+650*np.sin(np.pi*tt**.6)+R.uniform(-120, 120); ph = np.cumsum(2*np.pi*f/SR); put(c, at, (np.sin(ph)+.5*np.sin(2*ph)+.25*np.sin(3*ph))*np.sin(np.pi*tt)**1.5, .055)
m = int(3.4*SR); tt = np.arange(m)/SR; put(c, 14.3, (np.sin(2*np.pi*98*tt)+.6*np.sin(2*np.pi*147*tt)+.3*np.sin(2*np.pi*196*tt))*np.minimum(tt/.3, 1)*np.minimum((3.4-tt)/.9, 1), .05)   # A ship's horn.
save('city', c, .7)
def click(f, d): m = int(.12*SR); tt = np.arange(m)/SR; return (np.sin(2*np.pi*f*tt)+R.normal(0, .7, m))*np.exp(-tt/d)
l = np.zeros(int(1.5*SR)); [put(l, a, click(f, .012), g) for a, f, g in ((.05,1500,.5),(.18,2100,.4),(.26,1700,.4),(.55,900,1),(1.15,600,1.3))]; save('lock', l, .6)
m = int(.9*SR); tt = np.arange(m)/SR; save('coin', sum(np.sin(2*np.pi*f*tt)*np.exp(-np.maximum(tt-s, 0)/.18)*(tt > s) for f, s in ((988, 0), (1319, .08))), .4)
m = int(1.6*SR); tt = np.arange(m)/SR; save('find', sum(np.sin(2*np.pi*f*tt)*np.exp(-np.maximum(tt-s, 0)/.5)*(tt > s) for f, s in ((523,0),(659,.11),(784,.22),(1047,.33))), .4)
m = int(.16*SR); save('step', noise(.16, band(100, 700, .5))*env(m, .004, .03), .5); m = int(.05*SR); save('menu', np.sin(2*np.pi*620*np.arange(m)/SR)*env(m, .002, .014), .3)
s = noise(1.4, band(200, 2500, .5)); save('splash', s*env(len(s), .02, .3), .7)
# Music: slow electric piano, soft bass, brushed noise and tape crackle. 66 beats a minute.
beat = 60/66; bars = 16; L = int(bars*4*beat*SR); mus = np.zeros(L); hz = lambda n: 440*2**((n-69)/12)
def piano(n, dur, g): m = int((dur+1.6)*SR); tt = np.arange(m)/SR; f = hz(n); return g*np.sin(2*np.pi*f*tt+1.1*np.exp(-tt/.5)*np.sin(2*np.pi*f*2*tt)+.25*np.exp(-tt/.08)*np.sin(2*np.pi*f*14*tt))*np.minimum(tt/.006, 1)*np.exp(-tt/1.5)*(1+.13*np.sin(2*np.pi*4.3*tt))
def bass(n, dur): m = int((dur+.2)*SR); tt = np.arange(m)/SR; f = hz(n); return (np.sin(2*np.pi*f*tt)+.25*np.sin(4*np.pi*f*tt))*np.minimum(tt/.02, 1)*np.minimum(np.maximum(dur+.2-tt, 0)/.2, 1)*np.exp(-tt/2.4)
chords = [(41,(57,60,64,67)),(40,(55,59,62,67)),(38,(53,57,60,64)),(43,(53,57,59,64)),(41,(57,60,64,67)),(40,(55,59,62,66)),(45,(55,60,64,67)),(43,(53,57,60,62))]; penta = [72,74,76,79,81,84]; last = 2
for bar in range(bars):
    root, ch = chords[bar % 8]; t0 = bar*4*beat
    for k, nn in enumerate(ch): put(mus, t0+k*.03, piano(nn, 2*beat, .22)); put(mus, t0+2.5*beat+k*.02, piano(nn, beat, .12))
    put(mus, t0, bass(root, 1.7*beat), .5); put(mus, t0+2.5*beat, bass(root+(7 if bar % 2 else 0), 1.2*beat), .38)
    if bar % 4 != 3:
        for q in (1, 1.5, 2.5, 3, 3.66):
            if R.random() < .55: last = int(np.clip(last+R.integers(-2, 3), 0, 5)); put(mus, t0+q*beat, piano(penta[last], beat*.7, .15))
    for q in range(8): h = noise(.09, band(2500, 7000, 0)); h = h/np.abs(h).max()*env(len(h), .004, .02 if q % 2 else .012); put(mus, t0+(q+(.16 if q % 2 else 0))*beat/2, h, .045)
    for q in (0, 2.5): m = int(.3*SR); tt = np.arange(m)/SR; put(mus, t0+q*beat, np.sin(2*np.pi*(48*tt+6*(1-np.exp(-tt/.03))))*np.exp(-tt/.1), .42)
    for q in (1, 3): h = noise(.2, band(700, 3000, .3)); h = h/np.abs(h).max()*env(len(h), .003, .05); put(mus, t0+q*beat, h, .1)
F = np.fft.rfft(mus); f = np.fft.rfftfreq(L, 1/SR); mus = np.fft.irfft(F/(1+(f/3400)**4), L); cr = np.zeros(L); cr[R.integers(0, L, 260)] = R.normal(0, 1, 260); mus += cr*.02
save('music', np.tanh(mus*1.1), .6)
# Rain on the street: a soft hiss, with loose drops on a gutter close by.
x = noise(8, band(500, 5200, .35)); x = x/np.abs(x).max()*slow(len(x), 6, .7, 1); low = noise(8, band(90, 500, .5)); x += low/np.abs(low).max()*.35
for _ in range(230): m = int(.03*SR); f = R.uniform(900, 3200); put(x, R.uniform(0, 8), np.sin(2*np.pi*f*np.arange(m)/SR*(1+np.arange(m)/m*.3))*env(m, .001, .006), R.uniform(.05, .3))
save('rain', x, .6)
