# =====================================================================
# Who Shows Up in Texas Midterms? County turnout, 2018 to 2026
# 1. Load and clean   2. Explore   3. K-means (4 facts)   4. Decision tree
# Open this file from the repo folder (keep data/ beside it), then:
#   Session > Set Working Directory > To Source File Location
# =====================================================================

pkgs <- c("dplyr", "readr", "stringr", "ggplot2", "rpart", "rpart.plot", "jsonlite")
new <- pkgs[!pkgs %in% installed.packages()[, "Package"]]
if (length(new)) install.packages(new)
library(dplyr); library(readr); library(stringr); library(ggplot2)
library(rpart); library(rpart.plot); library(jsonlite)

raw <- "data/raw/"
key <- function(x) str_replace_all(toupper(x), "[^A-Z]", "")   # "DeWitt" -> "DEWITT"

# ---------------- 1. LOAD + CLEAN ----------------
# County ID numbers (FIPS) and land area
geo  <- fromJSON(paste0(raw, "tx_counties_geo.json"), simplifyVector = FALSE)
fips <- bind_rows(lapply(geo$features, function(f)
  tibble(fips = f$id, name = f$properties$NAME, sqmi = f$properties$CENSUSAREA))) %>%
  mutate(k = key(name))

# 2018 governor votes (OpenElections)
oe  <- read_csv(paste0(raw, "openelections_2018_general_county.csv"), show_col_types = FALSE)
g18 <- oe %>% filter(office == "Governor", candidate == "Total") %>%
  group_by(county) %>% summarise(gov_total = sum(votes), .groups = "drop")

# CLEANING FIX: the file swapped ELLIS and EL PASO (Ellis showed 185% turnout)
i_el <- which(g18$county == "ELLIS"); i_ep <- which(g18$county == "EL PASO")
g18$gov_total[c(i_el, i_ep)] <- g18$gov_total[c(i_ep, i_el)]

y18 <- read_csv(paste0(raw, "sos_registration_nov2018.csv"), show_col_types = FALSE) %>%
  left_join(g18, by = "county") %>% mutate(year = 2018)
y22 <- read_csv(paste0(raw, "sos_enr_2022_general_county.csv"), show_col_types = FALSE) %>%
  select(county, rv, gov_total) %>% mutate(year = 2022)
y26 <- read_csv(paste0(raw, "sos_enr_2026_general_county.csv"), show_col_types = FALSE) %>%
  select(county, rv, gov_total) %>% mutate(year = 2026)

votes <- bind_rows(y18, y22, y26) %>%
  mutate(k = key(county)) %>%
  left_join(fips %>% select(k, fips), by = "k") %>%
  mutate(turnout = 100 * gov_total / rv)         # share of signed-up voters who voted for governor

cat("Rows:", nrow(votes), "| Duplicates:", sum(duplicated(votes[, c("fips", "year")])),
    "| Missing:", sum(is.na(votes$turnout)), "| Turnout over 100%:", sum(votes$turnout > 100), "\n")

# Census county facts (ACS 2020-2024)
acs <- read_csv(paste0(raw, "acs2024_5yr_tx_counties.csv"), col_types = cols(cty = "c")) %>%
  mutate(fips = paste0("48", cty)) %>%
  left_join(fips %>% select(fips, name, sqmi), by = "fips") %>%
  transmute(fips, name, pop,
            med_age     = age,                     # median age
            pct_college = bach,                    # % adults 25+ with a college degree
            med_income  = inc,                     # median household income
            crowded     = log10(pop / sqmi))       # people per sq mile, log scale

# Tone down extreme values from tiny counties (cap at 1st and 99th percentile)
cap <- function(x) { q <- quantile(x, c(.01, .99)); pmin(pmax(x, q[1]), q[2]) }
acs <- acs %>% mutate(across(c(med_age, pct_college, med_income, crowded), cap))

panel <- votes %>% inner_join(acs, by = "fips") %>%
  group_by(year) %>%
  mutate(turnout_level = factor(ifelse(turnout > median(turnout), "High turnout", "Low turnout"))) %>%   # above the middle county
  ungroup()

# ---------------- 2. EXPLORE ----------------
panel %>% group_by(year) %>%
  summarise(statewide_turnout = 100 * sum(gov_total) / sum(rv))   # 52.8, 45.9, 52.0

d26 <- panel %>% filter(year == 2026) %>% arrange(desc(gov_total))
cat("Top 10 counties' share of 2026 votes:", round(100 * sum(d26$gov_total[1:10]) / sum(d26$gov_total), 1), "%\n")

# ---------------- 3. K-MEANS on 4 facts ----------------
facts <- c("med_age", "pct_college", "med_income", "crowded")
X <- scale(d26[, facts])                            # put all 4 facts on the same scale

set.seed(6351)
wss <- sapply(1:7, function(k) kmeans(X, k, nstart = 50)$tot.withinss)
plot(1:7, wss, type = "b", xlab = "Number of groups (k)", ylab = "Within-group spread",
     main = "Elbow chart: bends at 3")

km <- kmeans(X, 3, nstart = 50)
d26$group <- km$cluster
d26 %>% group_by(group) %>%
  summarise(counties = n(),
            share_of_votes = round(100 * sum(gov_total) / sum(d26$gov_total), 1),
            turnout = round(100 * sum(gov_total) / sum(rv), 1),
            med_age = median(med_age), pct_college = median(pct_college),
            med_income = median(med_income), examples = paste(head(name, 3), collapse = ", "))
# Name the groups from this table: Big cities & suburbs / Older small towns /
# Younger, lower-income counties (group numbers can differ from run to run)

# ---------------- 4. DECISION TREE: learn 2018 + 2022, test 2026 ----------------
train <- panel %>% filter(year < 2026)
test  <- panel %>% filter(year == 2026)

tree <- rpart(turnout_level ~ med_age + pct_college + med_income + crowded, data = train,
              method = "class", control = rpart.control(maxdepth = 2))
rpart.plot(tree, type = 4, extra = 104, main = "Will this county have high turnout?")

pred <- predict(tree, test, type = "class")
cat("Decision tree, 2026 accuracy:", round(mean(pred == test$turnout_level), 3), "\n")     # about 0.77
print(table(Actual = test$turnout_level, Predicted = pred))

# Habit benchmark: guess 2026 = what the county did in 2022
last <- panel %>% filter(year == 2022) %>% select(fips, last_time = turnout_level)
hab  <- test %>% left_join(last, by = "fips")
cat("'Same as 2022' accuracy:", round(mean(hab$turnout_level == hab$last_time), 3), "\n")  # about 0.84
# The tree splits on median age (39.45), then, for younger counties, on college degree share (23.85%).
