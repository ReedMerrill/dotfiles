---
name: survey-checklist
description: Stage-by-stage reminders and automatic checks for building, translating, testing, launching, exporting and cleaning a CMB Qualtrics survey (Genpop, Politician, Election Study), covering the things that have gone wrong before (HTML tags lost from the French, stale French after an English edit, quotas, over-quota flags, panel redirects, test responses, field dates, Don't know codes, contact lists, lost variables). Use whenever the user starts, programs, edits, translates, reviews, tests, imports, publishes or launches a survey, builds a contact list, or exports or cleans survey responses; asks "is it ready", "what's left", "what are we forgetting" or "what needs to be checked"; reports reviewer feedback; or changes English wording or markup in a survey that already has French, even if they don't ask for a checklist.
---

# Survey checklist

Reminds both Claude and the user of what is easy to forget. It doesn't replace the skills that do the work: `modify-qsf`
(editing and programming), `translate-survey-fr` and `french-house-style` (French), `qualtrics-api-qsf` (fetch and import),
`fetch-qualtrics` (responses).

## How to use it

1. Work out which stage the survey is in. Read the project's `CLAUDE.md` for the live survey ID and the source of truth.
2. Fetch the live survey before checking it. A saved export may be older than the last edit in Qualtrics.
3. Run the **[Claude]** items for that stage. Check them; don't recall them.
4. Report in three short lists: **done** (with how it was checked), **needs you** (the **[You]** items still open, and
   decisions), and **not checked**. Leave out items that don't apply. An item is done only if it was checked in this
   session or the record says when it was. A passing script doesn't mean it looks right on screen.
5. Before a change goes live, say which items it reopens. Changed English reopens the French; changed JS reopens the previews.

When a survey turns up a new kind of mistake, add a line to the stage where it would have been caught, with what
happened, so the next survey gets the reminder. Keep it to mistakes that could happen again.

## Scripts

In `scripts/`. All read QSFs and change nothing.

```sh
S=~/.claude/skills/survey-checklist/scripts
jq -f $S/bilingual-check.jq survey.qsf                                          # French against English
jq -n --slurpfile a older.qsf --slurpfile b newer.qsf -f $S/stale-french.jq     # English changed, French didn't
jq -n --slurpfile a last-year.qsf --slurpfile b this-year.qsf -f $S/quota-compare.jq
jq -f $S/quota-flags.jq survey.qsf                                              # over-quota flag set and exported
```

- `bilingual-check.jq`: missing French; HTML classes, bold, italics, links and piped text that differ between the
  languages; French that pipes an English field when a `_fr` twin exists; curly quotes; spacing before French punctuation. Read `.ok`; `jq -e` doesn't work on it.
- `stale-french.jq`: run it on the export from before and after any English edit. It can't know that a small English fix
  needs no French change, so read each row.
- `quota-compare.jq`: quotas by name: targets, conditions, actions and endings.
- `quota-flags.jq`: every quota that ends the survey flags the response `QuotaMet`, and the flow declares `Q_TerminateFlag`.

None of them sees text inside JS, the survey flow or the header. Check those by hand.

## 1. Starting a survey

- [Claude] Copy generic code from last year's survey, and check the layout first. Classic JS fails silently in the Simple
  layout (`modify-qsf`).
- [Claude] List what last year's survey hard-codes: panel links, field year, ethics dates, quota targets, party leaders
  and office holders.
- [You] Panel and field dates. Both affect the consent text, redirects, quotas and age bands.
- [Claude] All the core modules are in the plan, in the expected order (see Survey types).
- [You] Which codebook governs, and what must stay comparable with last year.

## 2. Building and editing

- [Claude] **Markup is part of the translation.** If JS or CSS depends on a tag in the English (such as
  `<div class="my-custom-label">` on a matrix's end labels), add it to the French in the same change. *Genpop Y3: the div
  was taken off both languages, then put back on the English only. French already in a survey is kept as it is by the
  pipeline, so "Gauche" broke across two lines until a tester reported it.*
- [Claude] After any English edit, run `stale-french.jq`. After any markup edit, run `bilingual-check.jq`.
- [Claude] Text in JS or set by the flow needs its French there, and a `_fr` twin field if a question pipes it.
- [Claude] Every field set by JS is declared in the flow. No "Exclude from analysis" on any choice.
- [Claude] Slider and Number Scale "Don't know" exports blank, the same as a skip, unless a flag field is added.
- [Claude] Back up each question before an API edit, change only the fields you mean to, and read it back afterwards. An
  export's `QuestionText_Unsafe` can be out of date, so never write it back.
- [You] Codebook changes that a survey edit makes necessary (tags, codes, wording, programming notes).
- [You] Browser extensions can leave stray tags or styles in text edited in Qualtrics (Dark Reader, dictation and grammar tools).

## 3. French

- [Claude] `bilingual-check.jq` has no problems, or each one is explained.
- [Claude] Non-breaking space (`&nbsp;`) before `? ! : ; »` and after `«`. Straight quotes. The same words bold as in English.
- [Claude] Reviewer feedback is compared with the live survey item by item, since some is usually already made. Check
  every place it arrives: the group message, direct messages, threads, screenshots, and comments in the Word codebook.
- [Claude] Follow the reviewer's wording. If something looks like a typo or doesn't fit the question, ask.
- [Claude] Put every fix back into its sources, or the next build undoes it: the JS in the survey repo, the pipeline's
  translations, and the French codebook.
- [You] A francophone reads the survey **in Qualtrics**, not only the codebook: broken lines and missing labels don't show in Word.

## 4. Testing

- [Claude] Structural checks and JS tests on a fresh export.
- [Claude] **Every codebook variable is in a test export**, with the right name and codes, and nothing is missing. Do it
  once programming is finished and before launch. Allow half an hour if it's clean, up to a day if it needs debugging.
  Genpop Y3's `code/export/log-responses.R` lists the export in codebook order. Plan the time with the user.
- [Claude] Embedded data and quota fields are right in real test responses. Generated test responses may not run the JS.
- [You] Preview in English and French, on a desktop, in a narrow window and on a phone. Switch language partway through.
- [You] Every randomized arm, the Back button, and each screen-out.
- [You] Pages with custom labels, tables, sliders or long French text. No literal `&nbsp;` or HTML tags showing.

## 5. Quotas

- [Claude] `quota-compare.jq` against last year **as fielded** (the published version, not a later draft). Explain every difference.
- [Claude] Each condition points at choices that exist, and each band the JS writes matches a quota exactly.
- [Claude] Which quotas end the survey and which only count. `ForBranching` quotas do nothing unless a flow branch uses them.
- [Claude] Targets for a subgroup use that subgroup's total. *Genpop: Quebec English was set from all 6,500 (854) instead of Quebec's 2,000 (about 260).*
- [Claude] `quota-flags.jq` is ok. The quota editor says Qualtrics sets `Q_TerminateFlag` to `QuotaMet`, but the field is left
  out of exports until the flow declares it (an embedded data field with no value). Declaring it also fills in earlier
  responses. *Genpop Y2 and Y3: neither survey declared it, so no export had it. Y3 found this while testing a quota.*
- [Claude] Screen-outs ended by a flow branch aren't flagged by the quotas. Check that the flow records the reason (Genpop: `screen`).
- [You] See a full quota end a real response, on a JS-set quota such as an age band, before the panel links go out. It shows
  that the JS value reaches the quota, which nothing else does. Steps:
  - [Claude] Check that the draft is the same as the published version, so nothing else goes live with it.
  - [Claude] Back up the quota, set its target to its current count (at least 1), PUT it without `Count`, and publish. Quotas
    are part of the published version: a changed draft does nothing. Write down that the target is temporary.
  - [You] Answer on the anonymous link, not the preview. The survey ends right after the quota question's page. Getting
    further is a launch blocker.
  - [Claude] The response has the right band and `Q_TerminateFlag` = `QuotaMet`, and the quota's count didn't go up.
  - [Claude] Put the target back, publish, and show that the published version differs from the original only in its
    modified date. **Don't leave the session with the test target live without telling the user.**
  - Test the French ending too, and the panel's quota-full link once it's in.

## 6. Launch

- [Claude] The published version contains the latest edits: an edited draft isn't live until it's published.
- [Claude] Age bands and birth-year cutoffs match the **field year**. January moves them.
- [Claude] No leftovers from last year: panel names and links, ethics or withdrawal dates, office holders.
- [Claude] The panel ID field is declared in the flow.
- [Claude] The core modules are all present and in the flow.
- [You] The panel's complete, screen-out and quota-full links are in, and each one has been tried.
- [Claude] The links pipe the field the survey stores the panel ID in, with the same spelling and case. Léger's links can say
  `${e://Field/PID}` when the survey's field is `pid`. Check last year's data to see which name the panel actually passed.
- [You] Delete the test responses. Then [Claude] confirm every quota count is 0 (`GET /surveys/<SV id>/quotas`): don't assume that deleting resets them.
  Compare the counts with the responses still in the survey, previews included, before explaining a count that looks too high.
  Deleting through the API with `decrementQuotas=true` didn't lower the counts (Genpop Y3, 2026-12-04). Setting each quota's
  `Count` to 0 with a PUT of its definition did, and needs no publish. Do it again after the panel's own test responses.
  The quota list (`GET /survey-definitions/<SV id>/quotas`) comes 10 to a page: follow `nextPage`.
  Responses in progress aren't in a normal export (add `"exportResponsesInProgress": true`), and the API can't delete them
  (404 on their `FS_` IDs). Delete them in Data & Analysis → Responses in progress, or they get recorded later, mid-fieldwork.
- [You] Soft launch, then check the data before opening it fully.

## 7. After any change to a live survey

- [Claude] Export before and after, and show that only the intended elements changed.
- [Claude] Rerun `bilingual-check.jq`. Publish, fetch again, and update the project's `CLAUDE.md`.
- [You] Look at the changed pages in both languages.

## 8. Export

- [Claude] Don't recode seen-but-unanswered questions (Qualtrics' export option, or `unanswer_recode` in `fetch_survey()`).
  The code can be the same as Don't know or another real answer, so a skip can't be told from it.
- [Claude] Don't pull name, email, IP address or GPS coordinates unless a step needs them (`fetch-qualtrics`).
- [Claude] A setting in the Qualtrics editor isn't proof that a field is exported. Find the column in a real export.
- [Claude] New embedded data fields are in the project's field map and checks (Genpop Y3: `embedded-data-map.csv` and
  `verify-embedded-data.R`). A slider's column has a suffix (`ideol_1`), so a pattern for `ideol` doesn't match it.

## 9. Cleaning

- [Claude] Drop retained responses with no meaningful data: the ones that stop before getting past the programming or quota
  questions. Report how many.
- [Claude] Politician: remove name, email, IP address and GPS coordinates.
- [Claude] Use the flow's completion field (Genpop: `complete` = 1) to count completes, never `Finished` or `Progress`.
  Over-quota and screened-out responses export as finished with 100% progress. Check that completes answered the last
  questions too, since someone can reach the end without answering them.
- [Claude] When a check fails, look at the responses behind it before calling it a survey problem: their date, survey
  version, and whether they are previews or tests from before the change.
- [Claude] Recode what the survey stores apart from its question (Don't know flags, text in embedded data).
- [Claude] After the final clean, check again that every codebook variable is there.
- [You] Look over the cleaned data in a spreadsheet.

## Survey types

**Genpop**
- Quotas and panel redirects (stages 5 and 6).

**Politician**
- [Claude] Order: programming questions, then core policy attitudes, then theories of democracy. Y3 has no module by that name;
  the one in that place is "Theories of Voting Behaviour", which is probably the same one (not confirmed).
- [Claude] For reporting, a "complete" is anyone who reached the end of the theories of democracy module, not only those
  who finished the survey. Say which definition a count uses. In Y3, confirm the cutoff module with the user.
- Contact list (the repo is `cmb_main/CMB Data/CMB/contact-lists`; the Qualtrics step is `R/clean-for-qualtrics/<year>/`, whose
  latest version is 2025-2026, to be reused; `Contact Lists_OLD` has the original):
  - [Claude] Emails are lowercase, then checked for duplicates.
  - [Claude] Emails are validated with the `emval` Python package (`validate-emails.py`; it looks up MX records with a fallback).
  - [Claude] The people in `~/.claude/private/survey-do-not-contact.md` are excluded, in the English and French lists. No
    script does this, so check the final files. Never copy those addresses into a skill, script or commit: this folder is
    in a public repo. If the file isn't there, ask the user for the list.
  - [You] Confirm nobody new has asked to be left out.

**Election Study**
- [Claude] Negative vote questions don't show the candidate chosen in the main vote choice question (display logic), in
  every version and language of the question. Test it for each candidate.
