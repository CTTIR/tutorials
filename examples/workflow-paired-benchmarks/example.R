# Paired Monte Carlo comparison
set.seed(2026)
design <- expand.grid(effect = c(0, .3, .7), noise = c(1, 2), n = c(12, 40))
one <- function(i) {
  s <- design[i, ]
  purrr::map_dfr(1:100, function(j) {
    x <- rnorm(s$n, s$effect, s$noise)
    data.frame(Scenario = i, Replicate = j, effect = s$effect, noise = s$noise,
      n = s$n, average = mean(x), centre = median(x), p = t.test(x)$p.value)
  })
}
dat <- purrr::map_dfr(1:nrow(design), one)
tab <- dat |> dplyr::group_by(Scenario) |>
  dplyr::summarise(Bias = mean(average - effect),
    MeanError = mean(abs(average - effect)), MedianError = mean(abs(centre - effect)),
    Rejection = mean(p < .05))
print(design)
print(sqrt(tab$Rejection * (1 - tab$Rejection)/100))
print(t.test(abs(dat$average - dat$effect), abs(dat$centre - dat$effect), paired = TRUE))
stopifnot(all(table(dat$Scenario) == 100))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Verify one hundred runs for every crossed combination
  cells <- xtabs(~ effect + noise + n, dat)
  stopifnot(all(cells == 100), any(dat$effect == 0))
  print(cells)

  # 2. Report unsuccessful computations beside each error summary
  diagnostic <- dat |> dplyr::group_by(Scenario) |>
    dplyr::summarise(failed = sum(!is.finite(average)), spread = sd(average),
      paired = mean(abs(average-effect)-abs(centre-effect)))
  print(diagnostic)

  # 3. Check known-variance interval coverage against the generating mean
  covered <- abs(dat$average - dat$effect) <= qnorm(.975)*dat$noise/sqrt(dat$n)
  print(tapply(covered, dat$Scenario, mean))
  print(sqrt(.95*.05/100))

  # 4. Treat one replicate across all scenarios as a prespecified family
  family <- dat |> dplyr::group_by(Replicate) |>
    dplyr::summarise(discoveries = sum(p.adjust(p,"BH")<.05),
      false = sum(p.adjust(p,"BH")<.05 & effect==0),
      power = mean(p.adjust(p,"BH")[effect!=0]<.05))
  print(c(FDR = mean(family$false/pmax(1,family$discoveries)), power = mean(family$power)))

  # 5. Score the same scenario rows with both location estimates
  stopifnot(!anyDuplicated(dat[c("Scenario","Replicate")]))
  truth <- factor(dat$effect > 0, levels = c(TRUE,FALSE))
  paired_auc <- function(x) yardstick::roc_auc_vec(truth,pnorm(x))
  print(c(mean = paired_auc(dat$average), median = paired_auc(dat$centre)))

  # 6. Keep timeout lower bounds distinct from complete and rounded times
  timing <- data.frame(lower = c(.2,.3,.5,1), upper = c(.2,.4,.5,Inf))
  status <- with(timing,ifelse(!is.finite(upper),"lower bound",
    ifelse(lower==upper,"complete","interval")))
  print(data.frame(timing,status))
  print(survival::Surv(timing$lower,timing$upper,type="interval2"))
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
