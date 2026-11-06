---
name: pew-points
description: Count Pew points and estimate completion time for a survey questionnaire, using Pew Research Center's question-counting rubric (stand-alone 1, battery row 0.67, check-all 2, thermometer 1.5, open-end 5 or 8, vignette 1 per 50 words; 85 points = 15 minutes). Use whenever the user asks for the Pew points, point count, length, duration, "how long is this survey", or whether a codebook, QSF, questionnaire or module fits a point or minute budget, or asks to compare a survey's length against a budget, even if they don't say "Pew".
---

# Counting Pew points

Pew Research Center budgets the length of its online surveys by giving each
question a point value that reflects how long it usually takes to answer. A
15-minute survey is 85 points. Sum the points for what one respondent sees and
compare the total to the budget.

Source: <https://www.pewresearch.org/decoded/2022/12/08/how-we-keep-our-online-surveys-from-running-too-long/>
(Hatley and Kennedy, 2022-12-08). If the user's team has its own sheet, follow its
conventions where they differ and say so.

## The rubric

| Format | Points | Pew's definition |
|---|---|---|
| Stand-alone question | 1 | A question followed by a set of answer choices. About 10 seconds. |
| Battery item | 0.67 | A series with the same stem; each row is 2/3 point. Five rows = 3.35. |
| Check-all | 2 | Select all that apply, charged once for the whole list. |
| Thermometer | 1.5 | 0 to 100 rating; harder than discrete options. |
| Open-end, straightforward | 5 | e.g. "Who would be your choice for the Republican nomination?" |
| Open-end, asks for detail | 8 | e.g. "In a sentence or two, please describe why..." |
| Vignette | 1 per 50 words | Reading only; the questions after it are scored separately. |

Minutes = points x 15 / 85, about 10.6 seconds per point. Pew gives one anchor
(85 points = 15 minutes) and no formula, so this is a linear extrapolation. Say so.

The article is silent on matrices, skip logic, randomization, instruction
screens, consent text and "please specify" boxes. The rules below fill that gap.

## Rules

1. **Count one respondent's path.** Random draws count only what is shown (8 of
   26 statements, 1 of 3 items, one experiment arm). Report a **base** total for
   what everyone sees, and list conditional items separately, so the answer is a
   range: base to base plus all conditionals.
2. **A battery is 0.67 per row, not per column.** Pew's "per answer option"
   wording is misleading; its five-item = 3.35 example settles it. Questions
   that share one stem count as a battery even if they are programmed as
   separate questions (a preamble plus seven agree/disagree items is a 7-row
   battery). A matrix is a battery. Items with different stems are stand-alone.
3. **Zero points:** automatic fields (device, language), flow-set fields,
   parts of one question (a text box attached to a choice, the name, category
   and code of a single picker), and instruction screens. Instruction screens
   are zero by the rubric's face value; flag it.
4. **Vignettes:** words / 50 for the scenario text, prorated by word, not
   rounded up per vignette, plus each outcome question scored on its own
   (stand-alone, unless they share a stem). Take the text from the source of
   the wording (codebook, or the JS that builds it). Never guess lengths. When
   the text varies by draw, use the expected word count over the draw, say what
   it is per arm, and include any lead-in line.
5. **Thermometer:** any 0 to 100 slider. A 0 to 100 percent estimate is the
   closest category; use 1.5 and flag it. 0 to 10 scales are not thermometers:
   a single one is stand-alone, a grid is a battery.
6. **Check-all** is 2 for the whole list, however many options.
7. **Open-ends: face value.** Every free-text box scores 5 (or 8 if it asks
   for detail or reasoning), including short numeric and postal-code boxes.
   Pick 5 or 8 for borderline ones and flag the choice. Also give one
   sensitivity line that rescores the short numeric and postal boxes at 1, since
   the face-value rule overstates them. Optional "please specify" boxes shown
   to a subset are not scored; list them with "add about 5 for those who reach
   it".
8. **Items in the instrument but not the codebook** (consent, language
   switch): put them on a separate "QSF-only" line, not in the codebook total.
   Reading time for long text is optional, 1 per 50 words; show it separately.

## Decide and flag

Make a call, apply it, and name it in the output. These come up every time:

- Matrix vs drag-and-drop sort (battery 0.67 or about 1 per row).
- 0 to 10 grid: battery 0.67, or thermometer 1.5 per row.
- Separately programmed items under one preamble: battery or stand-alone.
- A percent slider: 1.5 or 1.
- Open-end 5 vs 8.
- Constant-sum allocations: no category; the team convention is check-all (2).
- Instruction screens and piped stimuli: 0.

For each one with a score that moves the total, give the change in points if the
other call is made.

## Method

1. Read the questionnaire from its source of truth, the codebook if there is
   one, and check the live question list in the QSF for items the codebook omits
   (and the reverse). Do not edit either.
2. Get display logic and randomization from the flow, not from memory.
3. Write the items to a table with one row per item: module, tag, type, units,
   rate, points, path (base / conditional / qsf_only / unscored), condition,
   note. Compute the totals by script, not by hand, and keep the script so the
   count can be rerun when the codebook changes. For vignette text built by
   code, check the word counts by running the code.
4. Compare to the budget the user gave. If none, show 85 points = 15 minutes
   and the point value of a round target such as 20 minutes (113.3 points).

## Output

- Total by module (base path), with minutes.
- Base total and minutes; conditional items and the range to the maximum.
- QSF-only line.
- Sensitivity lines: short boxes at 1, and each flagged call with its change.
- The flags: what you decided, and where the codebook and QSF disagree.
- The path to the item table.
