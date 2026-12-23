# P4a anti-drift lock for the missing-data capability gates.
#
# The response inventory is complete after MR-T6, so its drift guard is now a
# positive equality check rather than a vacuous loop over no remaining families.
# Missing-predictor support is still partial: every response family_type outside
# that allow-list must LOUDLY reject (a family-specific cli_abort), so the
# capability matrix cannot silently drift as predictor slices are added.
#
# New fitted response families must join the response inventory and ship their
# own route-specific masking/recovery tests. Predictor-family promotions must
# still update `predictor_validated` in the same commit that loosens the R gate.
#
# Gates under test (R/drmTMB.R), kept in sync with the SSOT helpers
# drm_missing_response_families() / drm_missing_predictor_families():
#   response  = "include" -> drm_missing_response_families()
#   predictor = "model"   -> drm_missing_predictor_families()
# The `impute` family gate is redundant with the predictor gate for reject
# cases (predictor="model" with a non-validated family hits the predictor gate
# first), so it is exercised through the predictor axis.

response_validated <- c(
  "gaussian", "biv_gaussian", "biv_lognormal", "biv_student", "student",
  "skew_normal", "lognormal", "gamma", "tweedie", "binomial", "poisson",
  "nbinom2", "beta", "zero_one_beta", "beta_binomial", "cumulative_logit",
  "truncated_nbinom2"
)
predictor_validated <- c(
  "gaussian", "poisson", "binomial", "nbinom2", "beta", "gamma", "lognormal",
  "beta_binomial", "student"
)

# One response family object per family_type a user can pass, with a y valid
# enough to reach the policy gate (the gate fires before family y-validation).
cap_family_cases <- function() {
  n <- 30L
  z <- seq_len(n) / n
  base <- function(y) data.frame(y = y, x = rnorm(n), z = z)
  list(
    gaussian          = list(fam = gaussian(),               data = base(rnorm(n))),
    gamma             = list(fam = Gamma(link = "log"),      data = base(rgamma(n, 2, 1))),
    poisson           = list(fam = poisson(link = "log"),    data = base(rpois(n, 3))),
    binomial          = list(fam = binomial(link = "logit"), data = base(rbinom(n, 1, 0.5))),
    nbinom2           = list(fam = nbinom2(),                data = base(rnbinom(n, mu = 3, size = 2))),
    tweedie           = list(fam = tweedie(),                data = base(pmax(0, rnorm(n, 2)))),
    truncated_nbinom2 = list(fam = truncated_nbinom2(),      data = base(1L + rpois(n, 3))),
    beta              = list(fam = beta_family(),                   data = base(plogis(rnorm(n)))),
    zero_one_beta     = list(fam = zero_one_beta(),          data = base(plogis(rnorm(n)))),
    beta_binomial     = list(fam = beta_binomial(),          data = base(rbinom(n, 1, 0.5))),
    cumulative_logit  = list(fam = cumulative_logit(),
                             data = base(factor(sample(1:3, n, TRUE), ordered = TRUE))),
    student           = list(fam = student(),                data = base(rnorm(n))),
    skew_normal       = list(fam = skew_normal(),            data = base(rnorm(n))),
    lognormal         = list(fam = lognormal(),              data = base(rlnorm(n)))
  )
}

test_that("the completed response capability inventory covers every fitted base family", {
  cases <- cap_family_cases()

  expect_setequal(response_validated, drm_missing_response_families())
  # The bivariate families take a two-response formula, so this table of
  # one-response cases does not hold them; test-julia-biv-partial-pairs.R,
  # test-biv-lognormal.R and test-biv-student.R cover their partial pairs.
  expect_setequal(
    names(cases),
    setdiff(response_validated, c("biv_gaussian", "biv_lognormal", "biv_student"))
  )
})

test_that("every non-validated response family loudly rejects miss_control(predictor = \"model\")", {
  set.seed(1)
  cases <- cap_family_cases()
  for (ft in names(cases)) {
    if (ft %in% predictor_validated) next
    cs <- cases[[ft]]
    expect_error(
      drmTMB(
        bf(y ~ x),
        family = cs$fam,
        data = cs$data,
        missing = miss_control(predictor = "model")
      ),
      regexp = "models are currently validated only",
      info = sprintf("family_type = %s", ft)
    )
  }
})

test_that("supplying `impute` with a non-validated response family loudly rejects", {
  set.seed(1)
  cases <- cap_family_cases()
  # Use response families that remain OUTSIDE drm_missing_predictor_families();
  # as P3 validates a family (beta/nbinom2/binomial are now validated) it must
  # move out of this reject set, mirroring predictor_validated above.
  for (ft in c("tweedie", "skew_normal")) {
    cs <- cases[[ft]]
    # predictor="model" + impute on a non-validated response hits the predictor
    # capability gate first; either way it must reject loudly, never proceed.
    expect_error(
      drmTMB(
        bf(y ~ x),
        family = cs$fam,
        data = cs$data,
        missing = miss_control(predictor = "model"),
        impute = list(x = x ~ z)
      ),
      regexp = "is not implemented for the",
      info = sprintf("family_type = %s", ft)
    )
  }
})

# Positive controls: the gates must not OVER-reject the validated families.
test_that("validated families pass the capability gate", {
  set.seed(1)
  cases <- cap_family_cases()

  # gaussian passes the response gate (complete data -> ordinary fit, no gate abort).
  expect_no_error(
    drmTMB(
      bf(y ~ x),
      family = cases$gaussian$fam,
      data = cases$gaussian$data,
      missing = miss_control(response = "include")
    )
  )

  # poisson passes the predictor capability gate: it reaches the mi()-setup
  # check (needs exactly one mi() term) rather than the family reject gate.
  expect_error(
    drmTMB(
      bf(y ~ x),
      family = cases$poisson$fam,
      data = cases$poisson$data,
      missing = miss_control(predictor = "model")
    ),
    regexp = "mi\\(\\)"
  )
})
