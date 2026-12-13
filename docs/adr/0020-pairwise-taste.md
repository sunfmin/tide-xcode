# 0020 · Taste judged in pairs, with the owner's critiques

Accepted 2026-12-14. Decided by the implementing agent for Felix, under ADR 0003, on his brief of that day: “For taste, the reviewer compares, never scores alone … a disagreement between orders goes to the owner as a tie.”

## Evidence

Single-screen scores by a vision model agree with people at about chance on hierarchy and ease of use; pairwise comparison beats them by 8–11 points (WebDevJudge, arXiv 2510.18560: GPT-4.1 70.3% against 60.9%; MLLM as a UI Judge, arXiv 2510.08783). Order changes the verdict in 10–17% of pairs. Without the screenshot a judge loses about 10 points. Recalled designer critiques raised critique quality 55% (UICrit, arXiv 2407.08850). Designers agree weakly among themselves (DesignPref, arXiv 2511.20513, α = 0.25), and a written correction carries more than a ranking (arXiv 2509.16779).

## Method

So the reviewer gets each capture's image and view tree. A yes/no rubric comes from the catalog's `question`s, asked only of taste entries a reviewer judges: native app or ported website (AD-165), and on the Mac a stretched iOS layout (AD-166). A no is a Review item. Taste is never scored alone. `review run` asks a fresh reviewer to compare each changed capture with the base's capture of its id, the one last reviewed, in both orders. Preferred in both is better. The base preferred in both is a Warning. Orders that disagree are a tie, for the owner; a tie does not block.

## The owner's critiques

The owner's taste memory is a critiques file. It holds each capture they rejected or commented on (lightbox, Moonlight) with a one-line reason. The three most alike, by shared screen, state, platform, element ids and roles (at least 0.3), go into the request and each comparison. A reason given twice (letter pairs ≥ 0.5 alike) is answered as recurring, to propose as a review rule in an issue.

## Not yet

Best-of-n variants for a new screen have no published evidence for UI. They wait for a measurement against the owner's choices, as does this judge's agreement with them: on 2026-12-14 TodoTide had no owner verdict in Moonlight and no lightbox project.
