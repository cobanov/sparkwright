# Visual review rubric

The reviewer sees the brief, the contact sheet on the `dark` background and the
metrics summary, but not the effect file. Score each line 1–5:

| Criterion | 1 | 3 | 5 |
|---|---|---|---|
| **Matches the brief** | Wrong kind of effect | Right kind, details off | Exactly what was asked |
| **Gameplay clarity** | Cannot tell where, how big or when | Readable with effort | One obvious primary; the area reads at its true size, on the ground |
| **Loudness fits importance** | A small hit as loud as a big spell, or the reverse | Roughly right | Exactly as loud as its gameplay weight; secondaries stay quiet |
| **Read** (shape and beats) | Mush, no clear impact | Readable, beats blur | Clear silhouette and clean beats |
| **Value and color** | Blown out or muddy | Acceptable | Hot core, controlled palette |
| **Timing** | Laggy, popping or lingering | Acceptable | Anticipation where it fits, eased main beat, short quiet tail |
| **Polish** | Obvious artifacts | Minor issues | Ready to ship |

The criteria follow the readability rules in the design guide (ADR 0018). The rubric
score is the mean of the seven lines (the 2026-12-04 baseline used the first five
lines without the two gameplay lines). A brief **passes** when the metric
score is at least 0.8 (`score.mjs`) and the rubric score is at least 3.0.
