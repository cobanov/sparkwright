# Visual review rubric

The reviewer sees the brief, the contact sheet on the `dark` background and the
metrics summary, but not the effect file. Score each line 1–5:

| Criterion | 1 | 3 | 5 |
|---|---|---|---|
| **Matches the brief** | Wrong kind of effect | Right kind, details off | Exactly what was asked |
| **Read** (shape and beats) | Mush, no clear impact | Readable, beats blur | Clear silhouette and clean beats |
| **Value and color** | Blown out or muddy | Acceptable | Hot core, controlled palette |
| **Timing** | Laggy or popping | Acceptable | Snappy impact, smooth tail |
| **Polish** | Obvious artifacts | Minor issues | Ready to ship |

The rubric score is the mean of the five lines. A brief **passes** when the metric
score is at least 0.8 (`score.mjs`) and the rubric score is at least 3.0.
