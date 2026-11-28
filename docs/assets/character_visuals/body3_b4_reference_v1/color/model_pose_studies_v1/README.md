# Body3 T/A pose drawings / Рисованные положения модели

2026-11-18 — IMPLEMENTED / 2D DRAFT. Visual panel/coverage QA inspected;
user acceptance and exact joint/stance matching remain UNTESTED.

RU: Выбранное тело №3 перерисовано с горизонтальными и опущенными руками,
в каждом случае спереди, справа и сзади. Исходный цветной концепт задаёт
внешний вид; настоящие виды study3 задают только положение рук, направление
камеры и более широкую стойку. Это рисованные ориентиры, а не проекции сетки.
Положение суставов и расстояние между ногами совпали лишь приблизительно,
особенно на листе с опущенными руками. По ним нельзя подтверждать точные
пропорции или успешность исправления 3D-модели.

EN: Selected Body3 redrawn in source-rest T and lowered-arm A positions,
each front/right/rear. The original color drawing supplies design; actual
study3 renders supply pose/camera guidance only. These are approximate drawn
references, not mesh projections or calibrated blueprints. Joint placement
and ankle spacing still drift, especially in the lowered-arm sheet.

- [T-pose](body_t_pose.png).
- [Lowered arms](body_a_pose.png).
- [Exact prompts, inputs and generation limits](prompts.json).
- [Original approved design](../body_turnaround.png).
- [Actual geometry overlays against original references](../../../../bodies/female_fit_v1/shoulder_study_v3/concept_comparison/README.md).

Built-in image_gen; no external API/CLI. Opaque linen wraps and the existing
skin/hair palette retained as drawn. T stance received one targeted correction;
the A stance correction did not produce a deliverable, so the initial A drawing
is retained and its wider stance is explicitly a remaining limitation.
Drawn breast volume is present; the current mesh intentionally remains at its
zero-breast foundation stage. No source concept was overwritten, and no body,
armor, native game resource, source dependency or save was changed.

