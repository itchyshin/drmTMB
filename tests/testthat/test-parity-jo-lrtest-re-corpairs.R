# DRModels.jl scorecard (#1689): jo_lrtest, jo_re_sd_vc, jo_corpairs_data.
#
# Julia lrtest(reduced, full) -> R anova(reduced, full) (plain chi-square);
# Julia lrtest(reduced, full; mixture = true) -> R lrt_boundary(full,
# reduced, q = 1) and the chi-bar row of anova(). Julia re_sd()/vc() ->
# R summary(fit)$parameters random-effect SD and correlation rows (vc built
# as SD x cor x SD). Julia corpairs_data(fit) -> R rho12(fit) (per-row rho)
# and corpairs(fit)$modelled (in these two fits Julia `constant` is its
# negation; corpairs(fit)$constant is a separate column).
#
# data-jo-gaussian-re.csv holds y, x, z, f, g from the 300-row scorecard
# main.csv (codex-parity-1203/scorecard2/gen_data.R, seed 20261203; sha256
# of that main.csv starts b763aab1bf0f8ced), exported unquoted with
# python csv: columns y, x, z, f, g copied verbatim, same row order.
# data-jo-biv-rho.csv is simulated by tools/drmjl-parity/make-data-jo-biv-rho.R
# (set.seed(20261205), n = 300, rho12 = tanh(0.2 + 0.6 x), sigma1 = 1,
# sigma2 = 1.5).
# Reference: tools/drmjl-parity/make-reference-jo-lrtest-re-corpairs.jl,
# DRModels.jl main ffe6b6f33d7076e07797a1c5d5d850d9572fd11d,
# Totoro, Julia 1.12.6, 2026-12-05 ~05:45 MT. Julia is not needed here.
#
# Observed on drmTMB 8d950ba76 (R 4.5.3, box): LR statistics <= 1.2e-11,
# p-values <= 1e-11 rel, RE SDs <= 8e-12, rho12 <= 5.3e-7 (the 0.999999
# rho guard; see below), logLik <= 6e-12 except the rho12 ~ x fit (1.7e-6).
# Bands follow drmjl_parity_tol (test-drmjl-parity-fixtures.R): logLik
# 1e-6 abs; estimates (SDs, variances, rho) 1e-5 abs; p-values 1e-4 rel.
# LR statistics are 2 x a logLik difference, so they get 2 x 1e-6 abs.

jo_ref <- list(
  lr_plain = list(loglik_reduced = -428.20510742373443, loglik_full =
    -416.2539932127011, statistic = 23.902228422066628, dof = 1, pvalue
    = 1.01354369735879e-6),
  lr_mixture = list(loglik_full = -415.4606643003499, statistic = 25.488886246769084,
    dof = 1, pvalue = 2.2246928176252944e-7, pvalue_naive =
    4.449385635250589e-7),
  re_int = list(sd = 0.43781669088851555, vc = 0.19168345482056998, loglik =
    -415.4606643003499),
  re_slope = list(sd_intercept = 0.4386616862537814, sd_slope = 0.1492914604576955,
    vc = c(0.19242407498701095, -0.01297256629905293,
    -0.01297256629905293, 0.022287940165591658), loglik =
    -414.92271341305195),
  corpairs_x = list(constant = FALSE, loglik = -944.9299663070861, rho =
    c(0.07647776713170787, 0.681276380609183, -0.09483429950350117,
    0.6766245881490427, -0.33585535619624657, -0.31170530681305825,
    0.44824378508273005, 0.9378256209206118, 0.18294886119591391,
    0.5592788522006138, 0.5934898241676282, -0.10425825336572837,
    -0.23991562618369694, 0.6141609842810826, 0.7587160691703145,
    0.7827117470056189, -0.870439340689019, 0.163335691550641,
    0.4741632558773259, -0.32994627039411956, 0.1006235081997019,
    0.6256733846738264, 0.7904761139300621, 0.679886929814956,
    0.5351227083203981, -0.42432933602783923, -0.03599978788381409,
    0.4284418717134596, -0.35937877464126433, 0.8251697721844172,
    0.07525568311480463, 0.6036824711121758, 0.138906459230338,
    0.612788293681564, 0.560192019511295, 0.684261066155916,
    0.7880374131779857, 0.8547608537614083, -0.37615872069461087,
    0.035053433971805534, -0.08249140900097461, 0.0916822449516581,
    0.6792339197731937, 0.31760634980287633, 0.1217364011491406,
    0.8904030892954699, -0.1620129685088783, 0.7466552561122117,
    0.15796762548348528, 0.8010772799691981, 0.366640424996787,
    0.2709553069102967, -0.6040585413416777, 0.916650565311848,
    0.21613080279576816, 0.1519291233547493, 0.7180453098389308,
    -0.17828282941744197, 0.1209225256325368, 0.3605727102171319,
    0.2657642108730231, 0.6600635581559582, 0.5711833782536939,
    -0.2358730483484155, 0.3275999136274298, 0.11961642030319776,
    0.14781821699880932, 0.7174737837625895, -0.8887999901417977,
    -0.2743607514934059, -0.5235690154881988, 0.008523642807173108,
    0.5449137205782261, 0.0447541215249198, 0.6395255448399468,
    0.5935659973728021, -0.4239175814140118, -0.6771741247122021,
    0.6377367321746744, 0.1608560842230818, -0.7407442923559697,
    -0.343758952183304, 0.28835662635621084, 0.8616684443872055,
    0.16943940812436814, 0.5803223706167188, 0.6557090754825603,
    0.7190754438449075, 0.1697211124735094, 0.7042004451548388,
    0.26281655390895436, 0.08512057915767922, 0.4001072267158115,
    -0.00474130682405072, -0.3858153751436036, -0.5289981325753556,
    -0.09606906653626363, -0.7345758494977492, 0.2564000511999653,
    -0.04126360900383767, 0.09716413086115634, 0.3345525616298687,
    0.40545016133539824, 0.01108857137004813, 0.3147388639754962,
    0.2881632594105427, 0.5106920173569636, -0.2004440022034642,
    0.40670468539993787, 0.6209699227067875, -0.06174846387443514,
    -0.622294044839594, 0.22902019952752622, 0.6257174221882367,
    0.05100934189930626, 0.8106315731869671, -0.4733862322020195,
    0.9097976412349673, 0.6029330659272468, -0.22192410759852477,
    0.568126904205692, 0.6753870072521759, 0.07720787259148067,
    0.46816338732333185, 0.9493985616540714, 0.087934781517453,
    0.5345438564486464, 0.21094570981416405, -0.7915705704661882,
    -0.16687475302912147, 0.24675868088528644, 0.8171659478086007,
    0.3352021314645071, 0.8497692314637989, 0.913484683495844,
    0.44529506001498365, -0.20090631606695725, 0.39332180198756134,
    0.6978260324820207, 0.18347560252377976, -0.026085698690194843,
    0.5636382363557458, -0.1647628008784745, -0.3096676646943824,
    0.897671689445227, 0.35933991568268253, 0.4679978196724284,
    0.6255959653136072, 0.816715936930223, 0.6013592392003699,
    0.34376597152742194, 0.035733311346561505, 0.7063744536099458,
    -0.0387663278564825, 0.33677904729510083, -0.0804616529387996,
    0.47726819469763104, 0.21210582970375566, 0.2207794117723049,
    -0.431709453527128, 0.5142710726928675, -0.012281903048265756,
    -0.2564306461664828, 0.7998455453675907, -0.4922938278723598,
    -0.10923511498727245, 0.6103295347443489, 0.1390983045356299,
    -0.45543001868302413, 0.409499053541938, 0.1881433293422889,
    0.7974576672638862, 0.4427558411301804, -0.15463715906382272,
    0.23503517228974077, -0.578655373115676, -0.24209322540792422,
    -0.3474779096034406, -0.028782839726563553, 0.6484668816076712,
    0.7793618730203673, 0.13019725496934795, -0.15862133301341774,
    0.7265523378167147, 0.3952470596351844, 0.7806290046524339,
    -0.14562742718641564, -0.16195571076323576, 0.6516535247276654,
    -0.0446141402092053, 0.030227893757002928, -0.09387048525134109,
    0.7873139852048562, -0.09183805591853886, 0.34115177959036436,
    0.15690457142169606, -0.3074326452118779, 0.7142403764922435,
    0.5459483991765551, -0.05343497287303229, 0.48434956497512704,
    -0.046826401320685974, 0.1785642316594035, 0.5010171129928278,
    -0.4080547220476921, 0.4612071304165853, -0.11133177557458866,
    0.25782305017523527, 0.386634643343139, 0.37225492070411087,
    -0.5156736014474409, 0.1633555025255697, -0.7897274616678109,
    -0.4997180260116735, -0.06592092936131719, -0.1631567931649947,
    0.20420451666611503, 0.4583526865744, 0.29270760295076914,
    0.315049553618568, 0.7448076358609361, 0.45697648017534975,
    -0.471609812766314, 0.5417565749628598, -0.3369579468391409,
    0.29415852056865166, 0.5722109967003816, 0.5743677032881558,
    -0.48187334764118284, -0.7531597798081341, -0.10081430647339241,
    0.6638318151449013, 0.10846751705358156, 0.4801241912234745,
    0.6128716139813288, 0.1416855265492143, -0.2879112360294117,
    -0.09902256066821527, 0.7710535528909911, -0.6938059408331606,
    -0.7005802571969046, -0.931145152581104, 0.32771296438294967,
    0.0968958585606957, 0.6647624234590097, 0.48654747937667026,
    -0.36049495152648053, 0.24040209706483237, 0.6513001117962676,
    -0.3347413016130107, -0.7789795561870784, -0.6143148134664049,
    0.6268634004817883, 0.047073540910410216, -0.7671803078468089,
    0.22518401425869985, -0.620324749290564, 0.7100646450741376,
    -0.015785499543375776, -0.6366798729889882, -0.158000107522355,
    0.5172167445415096, 0.1437963268086088, 0.18371325734137658,
    0.366334518029589, 0.5340061326302722, -0.1694876903941924,
    0.9321814998201354, -0.38366025286514527, -0.6481961444010719,
    -0.28609692843146634, 0.10673957155301533, -0.3299956457632944,
    0.7853684240255969, 0.37421846512068385, -0.13539259819949348,
    0.7470665306941614, -0.7040841179663686, -0.1863958508586245,
    0.019144631626679252, -0.24883357287469535, 0.44471013829088624,
    0.07862513045131547, 0.866797056022942, 0.48020902286695133,
    -0.14749518432296846, 0.7009862651535498, -0.12608592118192993,
    -0.06641967196908947, -0.5766602343677424, 0.5009167445261806,
    0.6181426000715896, 0.6649103853016334, 0.8158955442618074,
    0.12745447328254556, 0.20354449451048823, -0.6639241217185691,
    -0.4216855943415121, -0.1250230488624249, 0.7722167201684462)),
  corpairs_1 = list(constant = TRUE, loglik = -997.5518028946416, n = 300, rho =
    0.14967833502537903)
)

jo_read <- function(file) {
  utils::read.csv(
    testthat::test_path("fixtures", "drmjl-parity", file),
    stringsAsFactors = FALSE
  )
}

jo_gaussian_re_data <- function() {
  dat <- jo_read("data-jo-gaussian-re.csv")
  dat$f <- factor(dat$f, levels = c("a", "b"))
  stats::contrasts(dat$f) <- stats::contr.treatment(levels(dat$f), base = 1L)
  dat$g <- factor(dat$g)
  dat
}

jo_param <- function(fit, row) {
  p <- summary(fit)$parameters
  expect_true(row %in% rownames(p))
  est <- p[row, "estimate"]
  expect_true(is.numeric(est) && length(est) == 1L && is.finite(est))
  est
}

test_that("anova() and lrt_boundary() match DRModels.jl lrtest", {
  skip_on_cran()
  ref <- jo_ref
  dat <- jo_gaussian_re_data()
  red <- drmTMB(bf(y ~ x + f), family = gaussian(), data = dat)
  full <- drmTMB(bf(y ~ x + f, sigma ~ z), family = gaussian(), data = dat)
  re <- drmTMB(bf(y ~ x + f + (1 | g)), family = gaussian(), data = dat)
  for (fit in list(red, full, re)) {
    expect_true(summary(fit)$converged)
    expect_identical(fit$REML, FALSE)
  }

  # Plain chi-square: sigma ~ z against constant sigma.
  a <- anova(red, full)
  expect_identical(nrow(a), 2L)
  expect_true(all(c("logLik", "Chisq", "Df", "Pr(>Chisq)") %in% names(a)))
  expect_lt(abs(a$logLik[1] - ref$lr_plain$loglik_reduced), 1e-6)
  expect_lt(abs(a$logLik[2] - ref$lr_plain$loglik_full), 1e-6)
  expect_lt(abs(a$Chisq[2] - ref$lr_plain$statistic), 2e-6)
  expect_equal(a$Df[2], ref$lr_plain$dof, tolerance = 0)
  expect_identical(attr(a, "p.method")[2], "chisq")
  expect_lt(abs(a[["Pr(>Chisq)"]][2] / ref$lr_plain$pvalue - 1), 1e-4)

  # Boundary mixture: one added variance component, (1 | g) against none.
  lb <- lrt_boundary(re, red, q = 1L)
  for (key in c("statistic", "df", "pvalue", "pvalue_naive")) {
    value <- lb[[key]]
    expect_true(is.numeric(value) && length(value) == 1L && is.finite(value))
  }
  expect_lt(abs(lb$statistic - ref$lr_mixture$statistic), 2e-6)
  expect_equal(lb$df, ref$lr_mixture$dof, tolerance = 0)
  expect_lt(abs(lb$pvalue / ref$lr_mixture$pvalue - 1), 1e-4)
  expect_lt(abs(lb$pvalue_naive / ref$lr_mixture$pvalue_naive - 1), 1e-4)
  # anova() warns that the added variance sits on the boundary at 0.
  expect_warning(a2 <- anova(red, re), "boundary")
  expect_identical(nrow(a2), 2L)
  expect_true(all(c("logLik", "Pr(>Chisq)") %in% names(a2)))
  expect_identical(attr(a2, "p.method")[2], "chibar")
  expect_lt(abs(a2$logLik[2] - ref$lr_mixture$loglik_full), 1e-6)
  expect_lt(abs(a2[["Pr(>Chisq)"]][2] / ref$lr_mixture$pvalue - 1), 1e-4)
})

test_that("summary()$parameters matches DRModels.jl re_sd and vc", {
  skip_on_cran()
  ref <- jo_ref
  dat <- jo_gaussian_re_data()

  re <- drmTMB(bf(y ~ x + f + (1 | g)), family = gaussian(), data = dat)
  expect_true(summary(re)$converged)
  expect_lt(abs(as.numeric(logLik(re)) - ref$re_int$loglik), 1e-6)
  sd_g <- jo_param(re, "sd:mu:(1 | g)")
  expect_lt(abs(sd_g - ref$re_int$sd), 1e-5)
  expect_lt(abs(sd_g^2 - ref$re_int$vc), 1e-5)

  rc <- drmTMB(bf(y ~ x + f + (1 + x | g)), family = gaussian(), data = dat)
  expect_true(summary(rc)$converged)
  expect_lt(abs(as.numeric(logLik(rc)) - ref$re_slope$loglik), 1e-6)
  sd_i <- jo_param(rc, "sd:mu:(1 + x | g):(Intercept)")
  sd_s <- jo_param(rc, "sd:mu:(1 + x | g):x")
  cor_is <- jo_param(rc, "cor:mu:cor((Intercept),x | g)")
  expect_lt(abs(sd_i - ref$re_slope$sd_intercept), 1e-5)
  expect_lt(abs(sd_s - ref$re_slope$sd_slope), 1e-5)
  # Julia vc(fit)[:g] is the 2 x 2 covariance, stored column-major.
  V_jl <- matrix(ref$re_slope$vc, 2L, 2L)
  V_r <- diag(c(sd_i, sd_s)) %*% matrix(c(1, cor_is, cor_is, 1), 2L) %*%
    diag(c(sd_i, sd_s))
  expect_lt(max(abs(V_r - V_jl)), 1e-5)
})

test_that("rho12() and corpairs() match DRModels.jl corpairs_data", {
  skip_on_cran()
  ref <- jo_ref
  dat <- jo_read("data-jo-biv-rho.csv")
  expect_identical(names(dat), c("y1", "y2", "x"))

  fx <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ x),
    family = biv_gaussian(), data = dat
  )
  expect_true(summary(fx)$converged)
  # Check the correlation table, not likelihood parity, on this fit:
  # drmTMB guards rho12 as 0.999999 * tanh(eta) (src/drmTMB.cpp), which puts
  # its logLik 1.7e-6 below DRModels.jl's (corpairs_x$loglik, kept for the
  # record). The 1e-6 logLik band is not widened; the constant-rho fit
  # below keeps a logLik check.
  rho <- as.numeric(rho12(fx))
  expect_length(rho, length(ref$corpairs_x$rho))
  expect_length(rho, nrow(dat))
  expect_true(all(is.finite(rho)))
  expect_lt(max(abs(rho - ref$corpairs_x$rho)), 1e-5)
  cp <- corpairs(fx)
  expect_identical(nrow(cp), 1L)
  expect_identical(cp$parameter, "rho12")
  expect_identical(cp$modelled, !ref$corpairs_x$constant)
  expect_identical(cp$n_values, length(ref$corpairs_x$rho))
  expect_true(all(c("min", "max") %in% names(cp)))
  expect_lt(abs(cp$min - min(ref$corpairs_x$rho)), 1e-5)
  expect_lt(abs(cp$max - max(ref$corpairs_x$rho)), 1e-5)

  f1 <- drmTMB(
    bf(mu1 = y1 ~ x, mu2 = y2 ~ x, sigma1 = ~ 1, sigma2 = ~ 1, rho12 = ~ 1),
    family = biv_gaussian(), data = dat
  )
  expect_true(summary(f1)$converged)
  expect_lt(abs(as.numeric(logLik(f1)) - ref$corpairs_1$loglik), 1e-6)
  rho1 <- as.numeric(rho12(f1))
  expect_length(rho1, ref$corpairs_1$n)
  expect_lt(max(abs(rho1 - ref$corpairs_1$rho)), 1e-5)
  cp1 <- corpairs(f1)
  expect_identical(nrow(cp1), 1L)
  expect_identical(cp1$parameter, "rho12")
  expect_identical(cp1$modelled, !ref$corpairs_1$constant)
})
