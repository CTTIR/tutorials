# Paired plan, numerical check and a figure
set.seed(2026)
spec <- cttiR::study_paired_spec("pair_run", "Changes", "What is the mean change?",
    "Simulated pairs", "subject_id", "occasion", list(name = "measurement",
    type = "continuous", unit = "mm"), "baseline", "followup", independent_pairs = TRUE)
change <- c(-4, -2, -1, 0, 1, 3, 5, 6)
dat <- data.frame(subject_id = rep(paste0("pair_", 1:8), 2L),
  occasion = rep(c("baseline", "followup"), each = 8L),
  measurement = c(100 + 1:8, 100 + 1:8 + change))
stopifnot(!anyDuplicated(dat[c("subject_id","occasion")]))
result <- cttiR::study_analyze(spec, dat, c(measurement = "mm"))
delta <- result$diagnostics$difference
stopifnot(isTRUE(all.equal(as.numeric(delta), change)))
print(pwr::pwr.t.test(d = .5, power = .8, type = "paired"))
fit <- t.test(delta)
print(broom::tidy(fit))
se <- sd(delta)/sqrt(length(delta))
stopifnot(abs(mean(delta) - qt(.975, 7)*se - fit$conf.int[1]) < 1e-8)
tab <- data.frame(Pair = 1:8, Change = delta, Running = dplyr::cummean(delta),
  LeaveOut = sapply(1:8, function(i) mean(delta[-i])))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Check the key and both measurement occasions before subtracting
  paired <- tidyr::pivot_wider(dat,names_from=occasion,values_from=measurement)
  stopifnot(!anyNA(paired),all(paired$followup-paired$baseline==delta))

  # 2. Keep equal marginal standard deviations while varying the correlation
  rho <- c(.1,.4,.7,.9)
  difference_sd <- sqrt(2*4^2*(1-rho))
  pairs <- vapply(2/difference_sd,function(d)
    ceiling(pwr::pwr.t.test(d=d,power=.8,type="paired")$n),numeric(1))
  print(data.frame(rho,difference_sd,pairs))

  # 3. Reconstruct both limits from one saved set of differences
  limits <- mean(delta) + c(-1,1)*qt(.975,length(delta)-1)*se
  stopifnot(max(abs(limits-fit$conf.int))<1e-8)

  # 4. Compare the individual changes with the common estimate
  print(ggplot2::ggplot(tab,ggplot2::aes(Pair,Change)) +
    ggplot2::geom_point() + ggplot2::geom_hline(yintercept=0,linetype=2) +
    ggplot2::geom_hline(yintercept=mean(delta)))

  # 5. Write the exact values before choosing display precision
  estimate <- data.frame(mean=mean(delta),lower=limits[1],upper=limits[2])
  write.csv(estimate,"paired-estimate.csv",row.names=FALSE)
  print(round(estimate,2))

  # 6. Check a fresh read and show how much each pair affects the mean
  stopifnot(isTRUE(all.equal(estimate,read.csv("paired-estimate.csv"))))
  print(tab$LeaveOut-mean(delta))
  print(digest::digest(readLines("paired-estimate.csv"),algo="sha256"))
})

# Save inputs, a readable comparison table and a panel for each scale.
stopifnot(nrow(dat) > 0, nrow(tab) > 1, all(is.finite(as.matrix(tab[-1]))))
print(tab, row.names = FALSE, digits = 5)
write.csv(dat, "observations.csv", row.names = FALSE)
write.csv(tab, "comparison.csv", row.names = FALSE)
draw_panels <- function(t) {
  cols <- c("#006F73", "#9B4431", "#494E9D", "#764170")
  old <- par(mfrow = c(ncol(t) - 1, 1), mar = c(3, 5, 2, 1),
             las = 1, fg = "#21434A", col.axis = "#21434A")
  on.exit(par(old))
  rows <- seq_len(nrow(t))
  ticks <- unique(round(seq(1, nrow(t), length.out = min(7, nrow(t)))))
  for (j in seq_len(ncol(t) - 1)) {
    y <- t[[j + 1]]
    plot(rows, y, type = "n", xlab = "", ylab = "", xaxt = "n",
         bty = "n", ylim = range(c(0, y)))
    abline(h = axTicks(2), col = "#DFE9E9")
    axis(1, at = ticks, labels = t[[1]][ticks], tick = FALSE)
    segments(rows, 0, rows, y, col = cols[j], lwd = 2)
    points(rows, y, pch = 19, cex = 1.3, col = cols[j])
    title(main = names(t)[j + 1], adj = 0, col.main = cols[j])
  }
}
png("comparison.png", width = 1120, height = 340 * (ncol(tab) - 1),
    res = 130, bg = "white")
draw_panels(tab)
dev.off()
# Compare table columns on separate scales in ggplot2.
series <- stack(tab[-1])
series$row <- rep(seq_len(nrow(tab)), ncol(tab) - 1)
view <- ggplot2::ggplot(series, ggplot2::aes(x = row, y = values)) +
  ggplot2::geom_segment(ggplot2::aes(xend = row, yend = 0), colour = "#80BDB5") +
  ggplot2::geom_point(colour = "#006F73", size = 2) +
  ggplot2::facet_wrap(~ ind, scales = "free_y") +
  ggplot2::labs(x = "Row in comparison table", y = NULL) +
  ggplot2::theme_minimal()
print(view)
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(view))
}
