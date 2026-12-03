"""La musique du Rond-Point (ticket #283), composée par le code : un thème de valse musette (fa majeur) écrit note à
note, décliné en six versions, joué par la banque d'instruments FluidR3_GM (licence MIT) avec FluidSynth.

    python3 tools/audio/musique.py assets/sons        (ou : tools/godot.sh son)

Écrit assets/sons/musique_<version>_0.ogg (des boucles) et les déclare dans data/sons.json (bus Musique).
"""
import json
import os
import subprocess
import sys
import tempfile

import mido

SF2 = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
TPB = 480  # tics par temps

# ---------------------------------------------------------------- le thème (degrés écrits en notes MIDI)
# Une mesure = 3 temps. (note, durée en temps) ; note None = silence.
N = {"C4": 60, "D4": 62, "E4": 64, "F4": 65, "G4": 67, "A4": 69, "Bb4": 70, "B4": 71, "C5": 72, "D5": 74, "Eb5": 75,
     "E5": 76, "F5": 77, "G5": 79}

A = [("C5", 2), ("A4", 1), ("F4", 2), ("A4", 1), ("C5", 1), ("D5", 1), ("C5", 1), ("A4", 3),
     ("Bb4", 2), ("G4", 1), ("E4", 2), ("G4", 1), ("Bb4", 1), ("C5", 1), ("Bb4", 1), ("G4", 3)]
A2 = [("C5", 2), ("A4", 1), ("F4", 2), ("A4", 1), ("C5", 1), ("F5", 1), ("E5", 1), ("D5", 3),
      ("C5", 1), ("Bb4", 1), ("A4", 1), ("G4", 2), ("E4", 1), ("F4", 3), (None, 3)]
B = [("D5", 2), ("Bb4", 1), ("F4", 2), ("Bb4", 1), ("D5", 1), ("Eb5", 1), ("D5", 1), ("C5", 3),
     ("C5", 2), ("A4", 1), ("F4", 2), ("A4", 1), ("C5", 1), ("D5", 1), ("C5", 1), ("Bb4", 2), ("A4", 1)]
CH_A = ["F", "F", "F", "F", "C7", "C7", "C7", "C7"]
CH_A2 = ["F", "F", "F", "Bb", "F", "C7", "F", "F"]
CH_B = ["Bb", "Bb", "Bb", "F", "F", "F", "C7", "C7"]
CHORDS = {"F": [53, 57, 60], "C7": [48, 52, 58], "Bb": [46, 50, 53], "C": [48, 52, 55]}
ROOTS = {"F": 41, "C7": 36, "Bb": 46, "C": 36}
FIFTHS = {"F": 48, "C7": 43, "Bb": 41, "C": 43}

FORM = [(A, CH_A), (A2, CH_A2), (B, CH_B), (A2, CH_A2)]

# Les instruments General MIDI (numéros à partir de 0)
ACCORDION, MUSETTE = 21, 23
CLARINET, TRUMPET, TROMBONE, TUBA, BRASS = 71, 56, 57, 58, 61
PIZZ, STRINGS, MUSICBOX, CELESTA, TIMPANI = 45, 49, 10, 8, 47

VERSIONS = {
    # nom: tempo, instrument de la mélodie, contre-chant, basse, accords, batterie, transposition, volume (dB)
    "explore": dict(tempo=104, lead=ACCORDION, counter=CLARINET, bass=TUBA, comp=PIZZ, drums="balais", shift=0, db=-12.0),
    "nuit": dict(tempo=72, lead=MUSICBOX, counter=None, bass=None, comp=STRINGS, drums=None, shift=0, db=-14.0),
    "chantier": dict(tempo=138, lead=TRUMPET, counter=ACCORDION, bass=TUBA, comp=TROMBONE, drums="caisse", shift=2, db=-12.0),
    "conseil": dict(tempo=66, lead=BRASS, counter=None, bass=TUBA, comp=STRINGS, drums="timbales", shift=-2, db=-13.0),
    "inauguration": dict(tempo=120, lead=TRUMPET, counter=CLARINET, bass=TUBA, comp=ACCORDION, drums="fanfare", shift=0, db=-10.0),
}


def _track(ch, program, name):
    t = mido.MidiTrack()
    t.append(mido.MetaMessage("track_name", name=name, time=0))
    if ch != 9:
        t.append(mido.Message("program_change", channel=ch, program=program, time=0))
    return t


def _notes(track, ch, events, vel=90):
    """events : [(début en temps, durée en temps, note)] -> messages MIDI, dans l'ordre."""
    msgs = []
    for start, dur, note in events:
        if note is None:
            continue
        msgs.append((int(start * TPB), 1, note, vel))
        msgs.append((int((start + dur * 0.92) * TPB), 0, note, 0))
    msgs.sort(key=lambda m: (m[0], m[1]))
    now = 0
    for at, on, note, v in msgs:
        track.append(mido.Message("note_on" if on else "note_off", channel=ch, note=note, velocity=v, time=at - now))
        now = at


def compose(version, path):
    v = VERSIONS[version]
    mid = mido.MidiFile(ticks_per_beat=TPB)
    meta = mido.MidiTrack()
    meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(v["tempo"]), time=0))
    meta.append(mido.MetaMessage("time_signature", numerator=3, denominator=4, time=0))
    mid.tracks.append(meta)
    lead, counter, bass, comp, drums = [], [], [], [], []
    beat = 0.0
    sh = v["shift"]
    for melody, chords in FORM:
        at = beat
        for note, dur in melody:
            lead.append((at, dur, N[note] + sh if note else None))
            if v["counter"] is not None and note and dur >= 2:  # le contre-chant : une tierce dessous, sur les notes longues
                counter.append((at, dur, N[note] + sh - 4))
            at += dur
        for b, ch in enumerate(chords):
            m0 = beat + 3 * b
            root = ROOTS[ch] + sh
            bass.append((m0, 1, root if b % 2 == 0 else FIFTHS[ch] + sh))  # oum…
            for k in (1, 2):  # … pa-pa
                for n in CHORDS[ch]:
                    comp.append((m0 + k, 0.8, n + sh + 12))
            # la batterie : un temps fort, deux temps faibles
            drums.append((m0, 0.5, 36 if v["drums"] in ("caisse", "fanfare", "timbales") else None))
            drums.append((m0 + 1, 0.5, 38 if v["drums"] in ("caisse", "fanfare") else (42 if v["drums"] == "balais" else None)))
            drums.append((m0 + 2, 0.5, 38 if v["drums"] in ("caisse", "fanfare") else (42 if v["drums"] == "balais" else None)))
        beat += 3 * len(chords)
    t = _track(0, v["lead"], "melodie")
    _notes(t, 0, lead, 100)
    mid.tracks.append(t)
    if v["counter"] is not None:
        t = _track(1, v["counter"], "contre-chant")
        _notes(t, 1, counter, 60)
        mid.tracks.append(t)
    if v["bass"] is not None:
        t = _track(2, v["bass"], "basse")
        _notes(t, 2, bass, 95)
        mid.tracks.append(t)
    t = _track(3, v["comp"], "accords")
    _notes(t, 3, comp, 55 if v["comp"] != STRINGS else 45)
    mid.tracks.append(t)
    if v["drums"] == "timbales":
        t = _track(4, TIMPANI, "timbales")
        _notes(t, 4, [(s, d, 41 + sh) for s, d, n in drums if n == 36], 90)
        mid.tracks.append(t)
    elif v["drums"]:
        t = _track(9, 0, "batterie")
        _notes(t, 9, drums, 70 if v["drums"] == "balais" else 85)
        mid.tracks.append(t)
    mid.save(path)
    return beat * 60.0 / v["tempo"]  # durée en secondes


def sting(path):
    """Le carton du titre : une petite fanfare (fa, do7, fa) aux trompettes et au tuba."""
    mid = mido.MidiFile(ticks_per_beat=TPB)
    meta = mido.MidiTrack()
    meta.append(mido.MetaMessage("set_tempo", tempo=mido.bpm2tempo(110), time=0))
    mid.tracks.append(meta)
    tr = _track(0, TRUMPET, "trompettes")
    _notes(tr, 0, [(0, 0.5, 72), (0.5, 0.5, 72), (1, 0.5, 74), (1.5, 0.5, 76), (2, 1, 77), (3, 1, 76), (4, 3, 77)], 110)
    mid.tracks.append(tr)
    tb = _track(1, TUBA, "tuba")
    _notes(tb, 1, [(0, 2, 41), (2, 2, 36), (4, 3, 41)], 100)
    mid.tracks.append(tb)
    mid.save(path)
    return 7 * 60.0 / 110 + 1.5


def render(mid, ogg, seconds, loop=True):
    with tempfile.TemporaryDirectory() as tmp:
        wav = os.path.join(tmp, "out.wav")
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.7", "-r", "44100", "-F", wav, SF2, mid], check=True,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        # une boucle : la durée exacte du morceau (la réverbération qui dépasse est fondue dans le début par le jeu)
        args = ["-t", "%.3f" % seconds] if loop else []
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav] + args +
                       ["-af", "loudnorm=I=-18:TP=-2", "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)


def build(out_dir, data_path):
    os.makedirs(out_dir, exist_ok=True)
    data = json.load(open(data_path)) if os.path.exists(data_path) else {"sons": {}}
    with tempfile.TemporaryDirectory() as tmp:
        for version in VERSIONS:
            mid = os.path.join(tmp, version + ".mid")
            secs = compose(version, mid)
            render(mid, os.path.join(out_dir, "musique_%s_0.ogg" % version), secs)
            data["sons"]["musique_" + version] = {"bus": "Musique", "volume": VERSIONS[version]["db"], "variantes": 1,
                                                  "hauteur": 0.0, "boucle": True}
            print("Musique :", version, "%.0f s" % secs)
        mid = os.path.join(tmp, "titre.mid")
        sting(mid)
        render(mid, os.path.join(out_dir, "musique_titre_0.ogg"), 0, loop=False)
        data["sons"]["musique_titre"] = {"bus": "Musique", "volume": -8.0, "variantes": 1, "hauteur": 0.0, "boucle": False}
    json.dump(data, open(data_path, "w"), ensure_ascii=False, indent=1)
    open(data_path, "a").write("\n")


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "assets", "sons"), os.path.join(root, "data", "sons.json"))
