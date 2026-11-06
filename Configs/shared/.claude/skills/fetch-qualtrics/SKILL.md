---
name: fetch-qualtrics
description: Fetch survey responses and survey definitions from Qualtrics in R with the qualtRics package, quickly and without pulling identifying metadata. Use whenever the user wants to download, pull, fetch, refresh or re-export Qualtrics data, write or fix a fetch script, or look up a survey's answer codes, recode values or export tags through the API, even if they only say "get the latest data" for a survey that lives in Qualtrics.
---

# Fetching Qualtrics data

Worked examples:

- `cmb_main/Surveys/Election-Study/on26-election-study/school-board-candidate-survey/code/fetch.R`
  (responses, column map and survey definition)
- `cmb_main/CMB Data/CMB/Genpop/2025/code/fetch-data.R` (a second fetch of
  one question with labels, bound onto the main fetch)

## Credentials

The account is on the `yul1.qualtrics.com` data centre. Read the key from the
`QUALTRICS_API_KEY` environment variable (set in `~/.Renviron`) and stop with a
clear error if it's empty. Never write a key into a script: each person who
runs the code uses their own account's key.

```r
api_key <- Sys.getenv("QUALTRICS_API_KEY")
if (api_key == "") {
  stop("QUALTRICS_API_KEY is not set.")
}
qualtRics::qualtrics_api_credentials(
  api_key = api_key,
  base_url = "yul1.qualtrics.com",
  install = FALSE
)
```

## Name the survey ID instead of looking it up

`fetch_id(all_surveys(), "Survey name")` lists every survey in the account
first, which is slow. Pass the ID directly as a named vector (the name is the
survey's name in Qualtrics); `fetch_survey()` and `fetch_description()` accept
it. Ask the user for the ID (`SV_...`, in the survey's URL) if it isn't in the
project already.

```r
survey_id <- c("SV_7NA1zdobPo9RwB8")
names(survey_id) <- "ON 2026 School Board Candidates"
```

## fetch_survey() arguments

```r
responses <- fetch_survey(
  surveyID = survey_id,
  include_metadata = c("StartDate", "EndDate", "Duration", "Finished",
                       "RecordedDate", "ResponseId", "UserLanguage"),
  include_display_order = FALSE,
  breakout_sets = TRUE,
  label = FALSE,
  convert = FALSE,
  add_column_map = TRUE,
  verbose = FALSE
)
```

- **`include_metadata`**: list only what's needed. The default includes
  `IPAddress`, `LocationLatitude` and `LocationLongitude`, which identify
  respondents and are rarely used. Keep `IPAddress` only if a check uses it
  (e.g. to find duplicate respondents), and the `Recipient*` fields only when
  the survey went out to a contact list and responses must be linked back to
  it. Drop them all in cleaning.
- **`include_display_order = FALSE`**: drops the randomisation-order columns.
- **`label = FALSE`, `convert = FALSE`**: numeric codes (the recode values),
  not labels or factors, so the data can be checked against a codebook.
- **`breakout_sets`**: `TRUE` gives one `STEM_<code>` column per checkbox
  option (1 or NA); `FALSE` gives one comma-separated column.
- **`add_column_map = TRUE`**: keeps each column's question text and ImportId
  (`QID14_3`). Read it with `extract_colmap()`; save the data as `.rds` to
  keep it, since a CSV loses it.
- **`col_types`**: readr guesses types from the data, so a text column that's
  empty so far comes back logical and numeric-looking text comes back double.
  Force those with `readr::cols(name = readr::col_character())`.
- **`include_questions = c("QID264")`**: fetches only those questions, by QID.
  Use it for a second fetch with different settings, such as labels for one
  question, then `bind_cols()` it on (both fetches return responses in the
  same order).
- **`unanswer_recode`**: codes seen-but-unanswered questions (e.g. `-99`)
  instead of NA, which separates skips from questions not shown. Any check or
  cleaning code that treats NA as "not answered" has to change to match.

## The survey definition

`fetch_description(survey_id, elements = "questions")$questions` returns each
question by QID, with `DataExportTag`, `Choices` or `Answers` (matrix scale
points), `RecodeValues` and `ChoiceDataExportTags`. Save it next to the raw
data; it's how you see the codes respondents' answers were stored under.

## Write the raw data

Write the responses to `data/raw/` as `.rds` (keeps the column map), plus a
CSV of the data and of `extract_colmap()` for quick inspection. Don't clean in
the fetch script: cleaning reads the raw `.rds` in its own script, so it can
rerun without hitting the API.

## Problems to watch for

- **"Exclude from analysis"** on a choice blanks its answers in both API pulls
  and manual exports. Unticking it brings back the answers already given.
- **Missing recode values**: a question with none exports choice positions
  (1-11 for a 0-10 scale). Compare `RecodeValues` with the codebook.
- **Duplicate export tags**: two questions with the same tags make readr
  de-duplicate the names (`MOTIVATIONA...68`). Rename by ImportId from the
  column map, never by position.
- **Export tags with stray spaces**: readr trims them silently, so names in
  the data can differ from the definition's `DataExportTag`.
- **Only finished responses by default**: in-progress responses are left out,
  so counts can be lower than a manual export's.
- **Timestamps** come back in the R session's time zone. Pass `time_zone`
  (e.g. `"America/Toronto"`) when the time of day matters.
