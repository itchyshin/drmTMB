s <- read.csv("full-summary.csv")
s$parm <- sub("(Intercept)", "int", sub("fixef:", "", s$parm, fixed = TRUE), fixed = TRUE)
s$parm[s$parm == "sd:mu:(1 | g)"] <- "sd_g"
s$x <- paste0(sprintf("%.1f", 100 * s$coverage), substr(s$verdict, 1, 1))
w <- function(d, id) {
  r <- reshape(d[c(id, "arm", "x")], idvar = id, timevar = "arm", direction = "wide")
  names(r) <- sub("x.", "", names(r), fixed = TRUE)
  r[do.call(order, r[id]), ]
}
A <- subset(s, gap == "A")
cat("== A: sigma intercept (P pass, F fail, B borderline, u uninformative)\n"); print(w(subset(A, parm == "sigma:int"), c("family", "n")), row.names = FALSE)
cat("\n== A: mu intercept, ML arms\n"); print(w(subset(A, parm == "mu:int" & !startsWith(arm, "REML")), c("family", "n")), row.names = FALSE)
cat("\n== A verdicts by arm and n (all parms)\n"); print(table(A$arm, A$n, A$verdict))
B <- subset(s, gap == "B"); B$per <- B$n / B$G
sd <- subset(B, parm == "sd_g")
cat("\n== B: sd(g)\n"); print(w(sd, c("sd_g", "G", "per")), row.names = FALSE)
cat("\n== B: sd(g) detail\n")
o <- sd[order(sd$arm, sd$sd_g, sd$G, sd$per), c("arm", "sd_g", "G", "per", "coverage", "miss_low", "miss_high", "infinite", "upper_gt_10x", "no_bounds")]
print(o, row.names = FALSE, digits = 2)
for (p in c("mu:int", "sigma:int")) {
  cat("\n== B:", p, "by G (mean of 4 cells)\n")
  m <- aggregate(coverage ~ G + arm, subset(B, parm == p), mean)
  print(reshape(m, idvar = "G", timevar = "arm", direction = "wide"), row.names = FALSE, digits = 3)
}
C <- subset(s, gap == "C")
cat("\n== C: bootstrap with 199 refits\n"); print(w(C, c("n", "G", "parm")), row.names = FALSE)
cat("\n== C: sd\n"); print(subset(C, parm == "sd_g")[c("n", "G", "arm", "coverage", "infinite", "upper_gt_10x", "median_width", "miss_low", "miss_high")], row.names = FALSE, digits = 3)
