# Profile confidence limits read off the TMB::tmbprofile() grid by linear
# interpolation were cut short where the profile bends between grid points.
# The skew-normal slant profile in #1738 is flat near zero, so its lower 95%
# limit came out at -0.6137 where the profile deviance is only 3.805.

fix_1738_data <- function() {
  y <- c(
    -0.3800981, 1.100062, 0.4337703, 2.327855, 2.316043, 1.177332,
    0.7646067, 1.501699, 2.833271, 0.9068182, 2.445176, -0.1500082,
    1.084037, -0.2327587, 1.667095, 0.9813975, -0.09171864, 0.4435768,
    -1.367075, 0.5869501, 0.08269642, 1.719503, 2.539489, 0.766004,
    1.524274, 1.504258, -1.230324, 0.9875844, 2.173264, 0.9459124,
    0.8487307, 1.464635, 2.0897, -0.3287743, 1.647692, 0.8669131,
    0.3806848, 2.25324, 0.5329677, 0.9578159, 1.529847, 1.323601,
    1.906775, 0.3038609, 2.794401, 0.9408665, 0.829253, 2.331468,
    3.000688, 2.053865, 0.2877718, 1.89085, 3.914894, 1.399881,
    -0.3862157, -0.2556711, -0.1760917, 0.001034204, 0.4695574, 0.7407826,
    -1.37544, -0.09527922, 2.213594, 0.7998417, 0.4487121, 1.245795,
    1.38931, 2.443098, 1.636943, 3.21343, 0.8077046, -0.4197554,
    1.489547, 1.337195, 1.387908, 0.1910376, 0.7010636, 1.521649,
    0.7791498, 0.8607309, 0.9002902, 1.529033, 2.733971, 1.663283,
    0.1496207, 1.472441, -1.827561, -0.03425965, 1.721657, 0.4679587,
    1.877172, -0.462155, 0.6719471, 0.7665779, 0.9516385, -0.3619323,
    3.526654, 3.421847, 2.534126, -0.7937507, 2.595553, 2.287836,
    0.5038605, 0.8785978, 0.884258, 0.3033178, -0.1853092, 0.46792,
    2.230136, 1.376186, 0.02995837, 1.554453, 3.104479, 0.4136995,
    1.708494, 0.6428774, 0.0932991, 1.915964, 0.3814571, 0.5719891,
    -0.2306293, 0.8119276, 0.8095242, 1.746639, -0.9615271, 0.5599277,
    3.119178, 2.54954, 0.6270934, 0.8110167, 0.280699, 0.4732692,
    -0.3779211, 1.789825, 0.4782532, 1.610602, -0.7818493, 2.784732,
    1.132718, 0.2466507, 0.8089215, 1.935198, 1.098976, 2.559575,
    1.53594, 1.411284, -0.9372985, 1.373209, 0.1758375, 1.797672
  )
  x1 <- c(
    -0.2785831, 1.829986, -1.081637, -0.5282968, 2.45585, 0.977312,
    0.8151845, -0.5155572, 1.829294, -0.4457724, 1.676629, -1.155854,
    0.5577382, -1.0066, -0.6583427, 0.1171545, -0.1120754, 0.4384901,
    -1.694035, 0.773148, -0.05533851, -0.834284, 0.2225988, -2.251699,
    -1.089201, 0.7696268, -1.569603, -0.443522, 2.016157, -0.8994455,
    -0.0944904, 0.6753095, -0.07472606, -1.6795, -0.009109996, 1.162516,
    -1.201873, -0.1967507, 0.09226811, -1.064425, 0.2410773, -0.2214323,
    1.767586, -0.03067978, 0.2907303, 0.9636024, -0.2012917, 0.0485234,
    0.3740558, -0.7839641, 0.139782, -0.1304202, 1.356096, 1.444101,
    -1.819085, -0.85122, -0.2310053, 0.3169333, 0.2995188, -0.2877752,
    -0.1918236, -2.045262, 0.05337227, -0.2307716, -0.1125017, 0.6328276,
    -1.529132, 0.3441103, -1.525788, -0.569211, -0.9790646, -0.074165,
    0.1805275, 0.8578344, 0.2226775, -0.7336739, 1.105369, 1.465178,
    0.5530221, -0.982766, -0.139218, 0.4654536, -0.253357, 1.792535,
    -0.6439449, -1.615583, -1.34326, 0.9189181, -0.3413836, -1.177779,
    1.936664, -1.623767, -0.4937919, -0.2783361, -1.177798, 0.5278714,
    -1.254297, -0.3773245, -0.3395707, 0.1122761, 1.622561, 2.318018,
    -0.08021075, 0.2586489, 0.06153577, 0.7065874, -1.269638, 0.09221292,
    1.719035, -0.3794286, -0.1598255, -0.705101, -0.3526004, 0.1045128,
    -0.8644012, -0.4403417, 0.6580909, 0.2684771, -1.309459, -0.2408344,
    -0.08861026, 0.6827941, 0.8645632, 0.8411417, -1.107965, -0.1008112,
    2.246584, -0.3295455, -0.3245387, -1.104456, 0.3259164, -1.068039,
    -1.679638, 1.003605, -0.157009, -0.2761331, -1.677521, 0.8903555,
    1.57717, -0.1185088, -1.14194, 0.04180118, -0.461253, -0.4046536,
    -0.5398309, -1.197343, 0.02518315, 1.582641, 0.5041496, 1.396585
  )
  x2 <- c(
    0.8998316, -0.5347894, 0.1978737, -0.1629111, 0.8995608, -1.045823,
    0.5549335, 0.3739734, 0.9902549, 0.5976277, -0.03032827, -1.269248,
    -1.208597, 0.5100536, -0.4904198, -1.433897, -0.9583772, 0.01540809,
    1.069961, -1.059188, -0.36491, 0.6962504, -0.08755986, 0.3385391,
    -1.26717, 0.04901959, 0.9034124, 0.2520567, -1.172505, -1.406364,
    -0.7323726, 0.3169165, -1.239983, 0.2494274, 0.6016388, -0.08266103,
    0.03531582, -0.4834998, 1.22778, 1.145381, 0.5454535, -0.4896473,
    -1.319921, 0.2759908, -0.2287923, -1.042769, 0.2082137, -1.06217,
    -0.1157449, -0.8858856, 1.913621, 0.1242003, -0.519641, 0.8903183,
    -1.337264, 1.161248, 0.911403, 0.6096432, 0.5812547, 1.082735,
    1.113303, 0.6878923, -0.4831449, 0.5941653, -0.2923583, 0.4041861,
    -0.7737131, 0.9578176, -2.204553, 0.6403342, 0.03202095, 0.4678902,
    -0.5547534, 0.04220747, -0.5615094, 0.4725926, 1.377051, 1.476103,
    -0.6317147, -0.8674952, 0.4428451, 0.1081887, 0.9609435, 1.300298,
    0.8544158, -0.4849925, 1.219074, 0.130499, -0.02433707, 0.7861857,
    -0.2863059, -0.6764595, 0.4059995, -0.4076353, -1.161372, -0.02392413,
    -0.8332228, -2.603572, -0.08602096, -0.6471485, -1.28304, -0.1819454,
    0.2812929, -1.337551, 0.7056084, -0.9265648, 0.6148549, 0.4144639,
    0.3454694, -0.1752549, 0.6130294, -1.165439, -1.006423, 1.026016,
    -0.6987898, -1.566059, 1.532772, 0.4099313, 0.3100148, 0.7715205,
    0.2395683, 0.2080633, -0.9416306, -1.165077, 0.3638814, 0.4561181,
    0.2785549, -1.243494, 0.8033836, 1.026743, 0.6779014, -0.9400846,
    0.4169024, -0.1604264, -0.6048976, 0.1887941, 1.164023, 0.2101996,
    0.6172602, 0.4527636, 0.2838748, -1.472505, -0.6926685, -0.9109964,
    -0.2777472, 1.314544, -0.9992413, -0.2351824, 0.3234485, 1.132003
  )
  f <- c(
    "a", "a", "a", "b", "c", "a", "b", "a", "b", "a", "a", "a", "c", "c", "b",
    "b", "c", "a", "a", "a", "b", "b", "b", "a", "b", "a", "c", "a", "a", "b",
    "a", "a", "b", "c", "a", "a", "a", "b", "c", "c", "a", "c", "a", "a", "a",
    "a", "b", "c", "c", "a", "a", "a", "b", "b", "c", "a", "c", "c", "b", "a",
    "b", "b", "b", "b", "c", "b", "c", "c", "c", "c", "b", "c", "b", "b", "b",
    "a", "c", "a", "c", "a", "b", "a", "c", "a", "c", "a", "c", "a", "c", "a",
    "b", "a", "a", "a", "a", "b", "c", "b", "b", "c", "c", "a", "a", "b", "c",
    "c", "a", "a", "a", "a", "a", "a", "b", "a", "a", "c", "c", "a", "a", "b",
    "c", "b", "b", "b", "b", "c", "a", "c", "c", "b", "c", "b", "a", "b", "c",
    "b", "c", "b", "b", "b", "a", "b", "c", "c", "c", "b", "c", "a", "a", "a"
  )
  data.frame(y = y, x1 = x1, x2 = x2, f = factor(f))
}

# Profile deviance of the slant intercept from the skew-normal density written
# out by hand, independent of the TMB template and of drmTMB's profile code.
fix_1738_hand_deviance <- function(d, coefs) {
  X <- stats::model.matrix(~ x1 + x2 + f, d)
  nll <- function(par, nu) {
    sg <- exp(par[[6L]])
    z <- (d$y - X %*% par[1:5]) / sg
    -sum(log(2) - log(sg) + stats::dnorm(z, log = TRUE) +
      stats::pnorm(nu * z, log.p = TRUE))
  }
  ctrl <- list(reltol = 1e-14, maxit = 2000)
  best <- stats::optim(
    coefs[1:6], nll, nu = coefs[[7L]], method = "BFGS", control = ctrl
  )
  function(nu) {
    2 * (stats::optim(best$par, nll, nu = nu, method = "BFGS", control = ctrl)$value -
      best$value)
  }
}

test_that("#1738: skew-normal slant profile limits reach the 95% cutoff", {
  d <- fix_1738_data()
  fit <- drmTMB(bf(y ~ x1 + x2 + f, sigma ~ 1), family = skew_normal(), data = d)
  ci <- suppressWarnings(
    confint(fit, parm = "fixef:nu:(Intercept)", method = "profile")
  )
  expect_identical(ci$conf.status, "profile")

  # Exact limits from the hand-written profile in the issue (uniroot, tol 1e-8).
  expect_lt(abs(ci$lower - (-0.6261533)), 1e-3)
  expect_lt(abs(ci$upper - 3.16195), 1e-3)

  deviance <- fix_1738_hand_deviance(d, unlist(coef(fit)))
  cutoff <- stats::qchisq(0.95, df = 1)
  expect_lt(abs(deviance(ci$lower) - cutoff), 0.01)
  expect_lt(abs(deviance(ci$upper) - cutoff), 0.01)
})

test_that("#1738: endpoint refinement solves the cutoff between grid points", {
  # Convex profile objective 0.5 * t^4 on a coarse grid: the chord between
  # t = 1 and t = 2 crosses the cutoff well inside the true root.
  cutoff <- stats::qchisq(0.95, df = 1) / 2
  evaluator <- list(
    start_free = 0,
    evaluate = function(theta, start) list(nll = 0.5 * theta^4, par = start)
  )
  grid <- c(1, 2)
  excess <- 0.5 * grid^4 - cutoff
  chord <- stats::approx(excess, grid, xout = 0)$y
  refined <- drmTMB:::drm_tmbprofile_refine_endpoint(
    evaluator = evaluator,
    theta = grid,
    excess = excess,
    estimate = chord,
    nll_anchor = 0,
    cutoff = cutoff,
    root_tol = 1e-8
  )
  expect_lt(chord, (2 * cutoff)^0.25 - 0.1)
  expect_equal(refined, (2 * cutoff)^0.25, tolerance = 1e-6)

  # No sign change in the bracketing segment: keep the interpolated value.
  expect_identical(
    drmTMB:::drm_tmbprofile_refine_endpoint(
      evaluator = evaluator,
      theta = c(1, 2),
      excess = c(1, 2),
      estimate = 1.5,
      nll_anchor = 0,
      cutoff = cutoff,
      root_tol = 1e-8
    ),
    1.5
  )
})

test_that("#1738: endpoint refinement does not depend on the coefficient scale", {
  # The same quartic profile for a coefficient on a predictor in units 1e2 and
  # 1e4 times larger: the grid step shrinks with the coefficient, so a root
  # tolerance that is absolute on the coefficient stops at the chord.
  cutoff <- stats::qchisq(0.95, df = 1) / 2
  for (scale in c(1, 1e2, 1e4)) {
    evaluator <- list(
      start_free = 0,
      evaluate = function(theta, start) {
        list(nll = 0.5 * (theta * scale)^4, par = start)
      }
    )
    grid <- c(1, 2) / scale
    excess <- 0.5 * (grid * scale)^4 - cutoff
    refined <- drmTMB:::drm_tmbprofile_refine_endpoint(
      evaluator = evaluator,
      theta = grid,
      excess = excess,
      estimate = stats::approx(excess, grid, xout = 0)$y,
      nll_anchor = 0,
      cutoff = cutoff,
      root_tol = 1e-4
    )
    expect_equal(refined * scale, (2 * cutoff)^0.25, tolerance = 1e-3)
  }
})

test_that("#1738: limits are exact for a coefficient on a large-unit predictor", {
  d <- fix_1738_data()
  d$k <- 1e4
  fit <- drmTMB(
    bf(y ~ x1 + x2 + f, sigma ~ 1, nu ~ 0 + k),
    family = skew_normal(),
    data = d
  )
  ci <- suppressWarnings(confint(fit, parm = "fixef:nu:k", method = "profile"))
  expect_identical(ci$conf.status, "profile")
  expect_lt(abs(ci$lower * 1e4 - (-0.6261533)), 1e-3)
  expect_lt(abs(ci$upper * 1e4 - 3.16195), 1e-3)
})

test_that("#1738: summary() and confint() give the same profile limits", {
  d <- fix_1738_data()
  fit <- drmTMB(bf(y ~ x1 + x2 + f, sigma ~ 1), family = skew_normal(), data = d)
  parm <- "fixef:nu:(Intercept)"
  ci <- suppressWarnings(confint(fit, parm = parm, method = "profile"))
  smry <- suppressWarnings(
    summary(fit, conf.int = TRUE, method = "profile", ci_parm = parm)
  )
  row <- smry$coefficients["nu:(Intercept)", , drop = FALSE]
  expect_identical(row$conf.status, "profile")
  expect_equal(row$conf.low, ci$lower, tolerance = 1e-6)
  expect_equal(row$conf.high, ci$upper, tolerance = 1e-6)

  # `TMB::tmbprofile()` controls keep the interpolated limits on both routes.
  smry_grid <- suppressWarnings(summary(
    fit,
    conf.int = TRUE,
    method = "profile",
    ci_parm = parm,
    ystep = 0.1
  ))
  ci_grid <- suppressWarnings(
    confint(fit, parm = parm, method = "profile", ystep = 0.1)
  )
  row_grid <- smry_grid$coefficients["nu:(Intercept)", , drop = FALSE]
  expect_equal(row_grid$conf.low, ci_grid$lower, tolerance = 1e-6)
  expect_equal(row_grid$conf.high, ci_grid$upper, tolerance = 1e-6)
})

test_that("#1738: a bracket much wider than the distance to the root is solved", {
  # `TMB::tmbprofile()` overshoots for a coefficient far below its first step
  # and leaves a bracket hundreds of standard errors wide, so a root located
  # to a fraction of the bracket can still miss the cutoff.
  cutoff <- stats::qchisq(0.95, df = 1) / 2
  evaluator <- list(
    start_free = 0,
    evaluate = function(theta, start) list(nll = 0.5 * theta^2, par = start)
  )
  for (width in c(500, 2000, 20000)) {
    grid <- c(0, width)
    excess <- 0.5 * grid^2 - cutoff
    refined <- drmTMB:::drm_tmbprofile_refine_endpoint(
      evaluator = evaluator,
      theta = grid,
      excess = excess,
      estimate = stats::approx(excess, grid, xout = 0)$y,
      nll_anchor = 0,
      cutoff = cutoff,
      root_tol = 1e-4
    )
    expect_equal(refined, sqrt(2 * cutoff), tolerance = 3e-3)
  }
})

test_that("#1738: limits follow a predictor multiplied by 1e6", {
  set.seed(1738)
  d <- data.frame(g = factor(rep(1:20, each = 10)), x = stats::rnorm(200))
  d$y <- 0.3 + 0.6 * d$x + stats::rnorm(20, sd = 0.5)[d$g] +
    stats::rnorm(200, sd = 0.8)
  d$xs <- d$x * 1e6
  limits <- function(formula, parm) {
    fit <- drmTMB(formula, family = gaussian(), data = d)
    ci <- suppressWarnings(confint(fit, parm = parm, method = "profile"))
    expect_identical(ci$conf.status, "profile")
    c(ci$lower, ci$upper)
  }
  unit <- limits(bf(y ~ x + (1 | g), sigma ~ 1), "fixef:mu:x")
  large <- limits(bf(y ~ xs + (1 | g), sigma ~ 1), "fixef:mu:xs")
  expect_equal(large * 1e6, unit, tolerance = 2e-3)
})
