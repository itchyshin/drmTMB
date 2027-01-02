# Paired Gaussian ML refits for #2095. Run from the package root.
library(drmTMB)
args <- commandArgs(TRUE)
stopifnot(length(args) == 2L, dir.exists(args[2L]))
stage <- match.arg(args[1L], c("prepare", "tmb", "julia", "compare"))
path <- function(name) file.path(args[2L], paste0(name, ".csv"))
read <- function(name) read.csv(path(name))
save_table <- function(x, name) {
  # Round-trip responses in both languages, including near-boundary cases.
  x[] <- lapply(x, function(v) if (is.double(v)) sprintf("%.17g", v) else v)
  # Only the numeric input is read with Julia's simple delimiter parser.
  write.csv(x, path(name), quote = "detail" %in% names(x), row.names = FALSE)
}

if (stage == "prepare") {
  design <- data.frame(groups = rep(c(10L, 30L), each = 3L),
                       truth = rep(c(0, .1, .5), 2L),
                       seed = c(7301L, 7305L, 7307L, 7311L, 7312L, 7313L))
  inputs <- index <- list()
  for (j in seq_len(nrow(design))) {
    cell <- design[j, ]
    set.seed(cell$seed)
    g <- rep(seq_len(cell$groups), each = 10L)
    x <- rep(seq(-1, 1, length.out = 10L), cell$groups)
    y <- .5 * x + cell$truth * rnorm(cell$groups)[g] + exp(.3 * x) * rnorm(length(g))
    p <- drmTMB:::drm_sd_refits(y, x, g, c(0, .1, .5), include_mle = TRUE)
    stopifnot(all(p$fixed_ok), abs(p$raw_lr[4]) < 1e-7)
    # One set of innovations for all candidates in the ten-group, SD 0.1 case.
    B <- if (cell$seed == 7305L) 39L else 0L
    z <- matrix(rnorm((length(y) + cell$groups) * B), ncol = B,
                nrow = length(y) + cell$groups)
    for (k in seq_len(nrow(p))) {
      for (b in 0:B) {
        response <- y
        if (b > 0L) {
          response <- p$mu0[k] + p$mu1[k] * x + p$sd[k] * z[g, b] +
            exp(p$sigma0[k] + p$sigma1[k] * x) * z[cell$groups + seq_along(y), b]
        }
        id <- length(index) + 1L
        index[[id]] <- data.frame(id, cell, candidate = k, sd = p$sd[k], draw = b)
        inputs[[id]] <- data.frame(id, y = response, x, g, sd = p$sd[k])
      }
    }
  }
  save_table(do.call(rbind, index), "index")
  save_table(do.call(rbind, inputs), "input")
}

if (stage %in% c("tmb", "julia")) {
  data <- read("input")
  rows <- lapply(split(data, data$id), function(d) {
    elapsed <- system.time({
      p <- drmTMB:::drm_sd_refits(d$y, d$x, d$g, unique(d$sd), engine = stage)
    }, gcFirst = FALSE)[["elapsed"]]
    data.frame(id = d$id[1L], p, elapsed)
  })
  save_table(do.call(rbind, rows), stage)
}

if (stage == "compare") {
  index <- read("index")
  stopifnot(nrow(index) == 180L, identical(index$id, seq_len(nrow(index))))
  fits <- lapply(c(tmb = "tmb", bridge = "julia", direct = "direct"), read)
  parity <- function(a, b) {
    cols <- c("free_ll", "fixed_ll", "mu0", "mu1", "sigma0", "sigma1")
    gap <- abs(a[cols] - b[cols])
    interior <- a$free_ok & b$free_ok
    c(vapply(gap, max, numeric(1)),
      raw_lr = max(abs(a$raw_lr - b$raw_lr)),
      interior_sd = max(abs(a$free_sd[interior] - b$free_sd[interior])))
  }

  # All three engines fit the exact same y. Keep the raw likelihood ratios
  # for numerical comparisons, including diagnostics on rejected free fits.
  for (name in names(fits)) {
    a <- fits[[name]]
    stopifnot(identical(a$id, index$id), max(abs(a$sd - index$sd)) < 1e-14,
              all(a$fixed_ok == 1), all(a$free_ok %in% 0:1),
              all(is.finite(a$free_sd)), all(a$free_sd >= 0))
    raw <- 2 * (a$free_ll - a$fixed_ll)
    if (name == "direct") {
      a$raw_lr <- raw
    } else {
      stopifnot(max(abs(raw - a$raw_lr)) < 1e-9,
                all(is.na(a$lr) == !a$free_ok),
                all(a$lr[a$free_ok] == pmax(0, a$raw_lr[a$free_ok])))
    }
    stopifnot(min(raw) >= -1e-7,
              max(abs(raw[index$candidate == 4 & index$draw == 0])) < 1e-7)
    fits[[name]] <- a
    cat(name, "first zero and positive refits (s)", a$elapsed[1:2],
        "warm median (s)", median(a$elapsed[-(1:4)]),
        "flagged free fits", sum(!a$free_ok), "\n")
  }
  gap <- rbind(tmb = parity(fits$tmb, fits$direct),
               bridge = parity(fits$bridge, fits$direct))
  print(gap)
  flags <- data.frame(index, tmb = fits$tmb$free_ok, bridge = fits$bridge$free_ok,
                      direct = as.logical(fits$direct$free_ok),
                      optimizer = as.logical(fits$direct$optimizer_ok))
  save_table(flags, "flags")
  stopifnot(all(gap < 1e-6), identical(flags$bridge, flags$direct))
  cat("Rows with differing public flags:", sum(flags$tmb != flags$bridge), "\n")

  # Upper-tail ties count. Preserve the 39-draw denominator even if either
  # public fit failed. Compare tail membership on every usable draw.
  for (k in 1:4) {
    sel <- index$seed == 7305 & index$candidate == k
    ref <- sel & index$draw == 0
    draw <- sel & index$draw != 0
    ok <- flags$tmb & flags$bridge & flags$direct
    stopifnot(sum(ref) == 1, ok[ref], identical(index$draw[draw], 1:39))
    tails <- vapply(fits, function(a) {
      a$raw_lr[draw & ok] >= a$raw_lr[ref] - 1e-8
    }, logical(sum(draw & ok)))
    stopifnot(all(tails == tails[, 1L]))
    hit <- sum(tails[, 1L])
    unknown <- sum(draw & !ok)
    bound <- (1 + hit + c(0, unknown)) / (sum(draw) + 1)
    decision <- if (bound[1] > .05) "include" else if (bound[2] <= .05) "exclude" else "unknown"
    cat("SD", index$sd[ref], "hits", hit, "unknown", unknown,
        "p range", bound, decision, "\n")
  }
  keep <- index$draw == 0
  direct <- fits$direct
  fields <- setdiff(names(direct), c("id", "sd", "elapsed"))
  save_table(cbind(index[keep, ], direct[keep, fields]), "reference")
}
