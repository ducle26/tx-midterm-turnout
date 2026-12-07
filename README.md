# Who shows up in Texas midterms?

A case study for BZAN 6351 (University of Houston, Fall 2026), by Duc (Bill) Le.

Texas has 254 counties, and a handful hold most of the voters. This project looks at turnout in every county across the last three midterms, 2018, 2022 and 2026, groups the counties by four census facts, and tests whether those facts, or a county's own history, can call which counties turn out above the middle county.

The full write-up, with a county map you can click through, is on my portfolio:
https://ducle26.github.io/bill-portfolio/projects/tx-turnout.html

## What I found

- Statewide turnout was 52.8% in 2018, 45.9% in 2022 and 52.0% in 2026.
- Ten counties cast 59% of 2026 votes. The smallest 127 counties, half of all counties, cast 2.9% while covering 55% of the land.
- K-means on median age, college degree share, median income and people per square mile gives three groups: big cities and suburbs (36 counties), older small towns (78) and younger, lower-income counties (140). Older small towns turn out highest and most steadily.
- A two-level decision tree, trained on 2018 and 2022, called 2026 right for 196 of 254 counties (77.2%). Its rule: median age over 39.45 means high turnout; for younger counties, a college degree share over about 24% means high turnout.
- Guessing "same as 2022" did better, at 83.5%. A county's own track record is the best guide.

## Files

| File | What it is |
|---|---|
| `tx_midterm_turnout.R` | The R script: load and clean, explore, k-means, decision tree |
| `data/raw/` | The source files, exactly as pulled (see below) |

## Run it

1. Download this folder and open `tx_midterm_turnout.R` in RStudio.
2. Set the working directory to the script's folder: Session, Set Working Directory, To Source File Location.
3. Run the whole script. It installs any missing packages the first time.

## Data

| File | Source |
|---|---|
| `sos_enr_2026_general_county.csv` | Texas Secretary of State, election night results, November 2026 general. Unofficial, last updated Nov 4, 2026. |
| `sos_enr_2022_general_county.csv` | Texas Secretary of State results archive, November 2022 general |
| `sos_registration_nov2018.csv` | Texas Secretary of State, November 2018 voter registration figures |
| `openelections_2018_general_county.csv` | OpenElections, Texas 2018 general by county, built from state returns (github.com/openelections/openelections-data-tx) |
| `acs2024_5yr_tx_counties.csv` | U.S. Census Bureau, American Community Survey 2020 to 2024 5-year estimates, via Census Reporter |
| `tx_counties_geo.json` | Census county boundaries, for land area |

Turnout is votes in the governor's race over registered voters. That runs a little below ballots cast, since some voters skip the race, but it is measured the same way every year.

## Cleaning log

1. All files join on the county FIPS code, since county names are spelled differently across files ("DeWitt", "LASALLE").
2. 762 rows (254 counties times 3 years), with no duplicates and no missing values.
3. The 2018 OpenElections file swaps Ellis and El Paso, which put Ellis at 185% turnout. The script swaps them back.
4. The state's Ellis County page prints its 2018 turnout as 14%, while its own counts give 56.8%. Turnout is always computed from counts, never taken from a printed percentage.
5. Tiny counties are noisy (Loving has 148 registered voters), so each census fact is capped at its 1st and 99th percentile.
