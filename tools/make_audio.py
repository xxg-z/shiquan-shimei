"""生成《十全十美》的全部游戏音频（纯程序合成，无任何第三方素材）。

用法：
    pip install numpy scipy soundfile
    python tools/make_audio.py

输出：
    assets/bgm.ogg   背景音乐（C 大调五声音阶，100 BPM，32 小节 = 76.8 秒，可无缝循环）
    assets/pop.wav   消除音效（0.17 秒的“叮”）

这些音频由下面的代码从零合成，属于本项目的原创素材，随项目以 MIT 许可发布。
"""
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import fftconvolve

SR = 44100
ASSETS = Path(__file__).resolve().parent.parent / "assets"


# ---------------------------- 基础工具 ----------------------------

def midi_hz(m: float) -> float:
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


class Track:
    """一段固定长度的立体声缓冲。写入超出末尾的音符会自动绕回开头，保证循环无缝。"""

    def __init__(self, seconds: float):
        self.n = int(seconds * SR)
        self.buf = np.zeros((self.n, 2), dtype=np.float64)

    def add(self, start_s: float, sig: np.ndarray, pan: float = 0.0):
        """sig: 单声道波形；pan: -1 左 ~ +1 右"""
        left = np.cos((pan + 1.0) * np.pi / 4.0)
        right = np.sin((pan + 1.0) * np.pi / 4.0)
        stereo = np.stack([sig * left, sig * right], axis=1)
        start = int(round(start_s * SR))
        idx = (start + np.arange(len(sig))) % self.n
        np.add.at(self.buf, idx, stereo)

    def reverb(self, decay: float = 1.6, mix: float = 0.18, seed: int = 7):
        """用一段指数衰减的噪声做循环卷积混响（FFT 长度恰好等于轨道长度，尾音自然绕回）。"""
        rng = np.random.default_rng(seed)
        ir_n = int(decay * SR)
        t = np.arange(ir_n) / SR
        ir = rng.standard_normal(ir_n) * np.exp(-t / (decay / 4.0))
        ir[0] = 1.0
        # 稍微压掉高频，听起来更像房间而不是沙沙声
        ir = np.convolve(ir, np.ones(24) / 24.0, mode="same")
        wet = np.zeros_like(self.buf)
        ir_pad = np.zeros(self.n)
        ir_pad[:ir_n] = ir
        for ch in range(2):
            shifted = np.roll(ir_pad, int((0.012 if ch else 0.0) * SR))
            wet[:, ch] = np.real(np.fft.ifft(np.fft.fft(self.buf[:, ch]) * np.fft.fft(shifted)))
        self.buf = self.buf * (1.0 - mix) + wet * mix / max(1.0, np.max(np.abs(wet)) / max(1e-9, np.max(np.abs(self.buf))))

    def normalize(self, peak: float = 0.82):
        m = np.max(np.abs(self.buf))
        if m > 0:
            self.buf *= peak / m


# ---------------------------- 音色 ----------------------------

def env_pluck(t: np.ndarray, decay: float, attack: float = 0.004) -> np.ndarray:
    a = np.clip(t / attack, 0.0, 1.0)
    return a * np.exp(-t / decay)


def music_box(freq: float, dur: float, amp: float) -> np.ndarray:
    """八音盒/音乐盒音色：基频 + 两个泛音，快速衰减。"""
    t = np.arange(int(dur * SR)) / SR
    env = env_pluck(t, decay=dur * 0.42)
    vib = 1.0 + 0.0015 * np.sin(2 * np.pi * 5.2 * t)
    phase = 2 * np.pi * freq * t * vib
    sig = np.sin(phase) + 0.32 * np.sin(2 * phase) * np.exp(-t / (dur * 0.18)) + 0.10 * np.sin(3.01 * phase)
    return sig * env * amp


def soft_pad(freq: float, dur: float, amp: float) -> np.ndarray:
    """柔和铺底：三个微微失谐的正弦叠加，慢起慢收。"""
    n = int(dur * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for det in (-0.004, 0.0, 0.004):
        sig += np.sin(2 * np.pi * freq * (1.0 + det) * t)
    a = np.clip(t / 0.35, 0.0, 1.0) * np.clip((dur - t) / 0.45, 0.0, 1.0)
    return sig / 3.0 * a * amp


def bass_tone(freq: float, dur: float, amp: float) -> np.ndarray:
    t = np.arange(int(dur * SR)) / SR
    env = np.clip(t / 0.01, 0.0, 1.0) * np.exp(-t / (dur * 0.55))
    return (np.sin(2 * np.pi * freq * t) + 0.22 * np.sin(4 * np.pi * freq * t)) * env * amp


def shaker(dur: float, amp: float, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    noise = np.diff(noise, prepend=0.0)          # 简单高通，去掉低频
    env = np.clip(t / 0.003, 0.0, 1.0) * np.exp(-t / (dur * 0.35))
    return noise * env * amp


# ---------------------------- 编曲 ----------------------------

BPM = 100.0
BEAT = 60.0 / BPM          # 0.6 s
BAR = BEAT * 4             # 2.4 s
BARS = 32
EIGHTH = BEAT / 2

# 每小节的和弦（和弦音 MIDI）与低音根音
PROG = [
    ((60, 64, 67), 36),   # C
    ((57, 60, 64), 33),   # Am
    ((57, 60, 65), 41),   # F  (F3 A3 C4 的低位排列见下)
    ((59, 62, 67), 43),   # G
]

def chord_notes(kind: int):
    triads = {
        0: (60, 64, 67, 36),   # C
        1: (57, 60, 64, 33),   # Am
        2: (57, 60, 65, 41),   # F
        3: (59, 62, 67, 43),   # G
        4: (55, 59, 62, 40),   # Em
    }
    return triads[kind]

# 主旋律：4 段 × 8 小节，每小节 8 个八分音符位置，None 表示休止
MELODY = [
    # A 段
    ["G5", None, "E5", None, "A5", None, "G5", None],
    ["E5", None, "D5", None, "C5", None, None, None],
    ["A4", None, "C5", None, "E5", None, "D5", None],
    ["D5", None, "B4", None, "G4", None, None, None],
    ["G5", None, "E5", None, "A5", None, "G5", None],
    ["E5", None, "G5", None, "B5", None, "A5", None],
    ["A5", None, "G5", None, "E5", None, "D5", None],
    ["B4", None, "D5", None, "G5", None, None, None],
    # B 段（音区抬高一点）
    ["C6", None, "B5", None, "G5", None, "E5", None],
    ["A5", None, "G5", None, "E5", None, "D5", None],
    ["C5", None, "E5", None, "A5", None, "G5", None],
    ["G5", None, "D5", None, "B4", None, "D5", None],
    ["E5", None, "G5", None, "C6", None, "B5", None],
    ["A5", None, "G5", None, "E5", None, None, None],
    ["D5", None, "E5", None, "G5", None, "A5", None],
    ["G5", None, None, None, None, None, None, None],
    # A' 段
    ["G5", None, "E5", None, "A5", None, "G5", None],
    ["E5", None, "D5", None, "C5", None, None, None],
    ["A4", None, "C5", None, "E5", None, "D5", None],
    ["D5", None, "B4", None, "G4", None, None, None],
    ["G5", None, "E5", None, "A5", None, "G5", None],
    ["E5", None, "G5", None, "B5", None, "A5", None],
    ["A5", None, "G5", None, "E5", None, "D5", None],
    ["B4", None, "D5", None, "G5", None, None, None],
    # C 段（收尾，回到主和弦）
    ["E5", None, "G5", None, "A5", None, "G5", None],
    ["E5", None, "C5", None, "D5", None, "E5", None],
    ["A4", None, "C5", None, "E5", None, "G5", None],
    ["D5", None, "E5", None, "D5", None, "B4", None],
    ["C5", None, "E5", None, "G5", None, "A5", None],
    ["G5", None, "E5", None, "D5", None, "E5", None],
    ["G5", None, "A5", None, "G5", None, "E5", None],
    ["C5", None, None, None, None, None, None, None],
]

NOTE_MIDI = {
    "C5": 72, "D5": 74, "E5": 76, "F5": 77, "G5": 79, "A5": 81, "B5": 83, "C6": 84,
    "G4": 67, "A4": 69, "B4": 71, "C4": 60, "D4": 62, "E4": 64,
}

# 每 8 个小节的调式轮廓：C - Am - F - G - C - Em - F - G
SECTION_CHORDS = [0, 1, 2, 3, 0, 4, 2, 3]


def build_bgm() -> Track:
    tr = Track(BARS * BAR)

    for bar in range(BARS):
        kind = SECTION_CHORDS[bar % 8]
        notes = chord_notes(kind)
        t0 = bar * BAR

        # 1) 铺底长音：整个和弦挂满一小节
        for i, m in enumerate(notes[:3]):
            tr.add(t0, soft_pad(midi_hz(m), BAR, 0.045), pan=(-0.35, 0.0, 0.35)[i])

        # 2) 分解和弦（八分音符，音乐盒音色），高八度
        arp_order = [0, 1, 2, 1, 2, 1, 0, 2]
        for k, idx in enumerate(arp_order):
            m = notes[idx] + 12
            tr.add(t0 + k * EIGHTH, music_box(midi_hz(m), 0.55, 0.075),
                   pan=0.35 if k % 2 else -0.25)

        # 3) 低音：第 1 拍根音、第 3 拍五度
        root = notes[3]
        tr.add(t0, bass_tone(midi_hz(root), BEAT * 1.6, 0.20), pan=0.0)
        tr.add(t0 + BEAT * 2, bass_tone(midi_hz(root + 7), BEAT * 1.3, 0.13), pan=0.0)

        # 4) 沙锤：反拍八分音符，很轻
        for k in (1, 3, 5, 7):
            tr.add(t0 + k * EIGHTH, shaker(0.09, 0.030, seed=bar * 8 + k), pan=0.15)
        # 第 2、4 拍加一点点更轻的
        for k in (2, 6):
            tr.add(t0 + k * EIGHTH, shaker(0.07, 0.018, seed=bar * 8 + k + 100), pan=-0.15)

        # 5) 主旋律
        for k, name in enumerate(MELODY[bar]):
            if name is None:
                continue
            m = NOTE_MIDI[name]
            tr.add(t0 + k * EIGHTH, music_box(midi_hz(m), 0.9, 0.26),
                   pan=0.12 * np.sin(bar + k))

    tr.reverb(decay=1.5, mix=0.20)
    tr.normalize(peak=0.80)
    return tr


def build_pop() -> np.ndarray:
    """0.17 秒的消除音效：两个音高的快速上滑 + 一点点闪光泛音。"""
    dur = 0.17
    n = int(dur * SR)
    t = np.arange(n) / SR
    # 880 Hz → 1320 Hz 的滑音
    freq = 880.0 + (1320.0 - 880.0) * np.clip(t / 0.10, 0.0, 1.0)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    env = np.clip(t / 0.003, 0.0, 1.0) * np.exp(-t / 0.055)
    sig = np.sin(phase) + 0.35 * np.sin(2 * phase) * np.exp(-t / 0.025)
    sig += 0.10 * np.sin(2 * np.pi * 2640.0 * t) * np.exp(-t / 0.012)
    sig = sig * env
    # 结尾 15ms 淡出，避免爆音
    fade = int(0.015 * SR)
    sig[-fade:] *= np.linspace(1.0, 0.0, fade)
    sig /= np.max(np.abs(sig))
    return sig * 0.72


if __name__ == "__main__":
    ASSETS.mkdir(exist_ok=True)

    bgm = build_bgm()
    bgm_path = ASSETS / "bgm.ogg"
    data = bgm.buf.astype(np.float32)
    # 分块写入：部分 Windows 环境下一次性把 300 多万帧交给 libsndfile 会栈溢出
    with sf.SoundFile(str(bgm_path), "w", samplerate=SR, channels=2, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(data), 65536):
            f.write(data[i:i + 65536])
    print(f"bgm.ogg  {bgm.n / SR:.1f}s  {bgm_path.stat().st_size / 1024:.0f} KB")

    pop = build_pop()
    pop_path = ASSETS / "pop.wav"
    sf.write(str(pop_path), pop.astype(np.float32), SR, subtype="PCM_16")
    print(f"pop.wav  {len(pop) / SR:.2f}s  {pop_path.stat().st_size / 1024:.1f} KB")
