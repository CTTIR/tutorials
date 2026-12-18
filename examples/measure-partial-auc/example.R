library(infercalcR)
set.seed(431)
signal <- rnorm(250)
dat <- data.frame(signal, noise = rnorm(250),
                  label = rbinom(250, 1, plogis(signal)))
compare <- function(s) {
  d <- transform(dat, score = plogis(signal + s * noise))
  spec <- classification_spec(d, truth = "label", positive_label = 1,
                              scores = "score", cutoff = .5,
                              score_scale = "probability")
  summary <- classification_auc(spec, partial_auc = list(focus = "fpr", range = c(0, .3)))
  row <- summary[summary$metric_id == "partial_auc", ]
  stopifnot(row$status[1] == "ok")
  c(partial_auc = row$value[1], MeanScore = mean(d$score))
}
grid <- seq(0, 2, by = .25)
tab <- data.frame(Noise = grid, t(sapply(grid, compare)))

# Compare with yardstick and pROC using the same positive class and direction.
compare_auc <- function(s) {
  p <- plogis(dat$signal + s * dat$noise)
  truth <- factor(dat$label, levels = c(1, 0))
  a <- yardstick::roc_auc_vec(truth, p, event_level = "first")
  b <- pROC::roc(dat$label, p, levels = 0:1, direction = "<", quiet = TRUE)
  stopifnot(abs(a - as.numeric(pROC::auc(b))) < 1e-9)
  reference <- as.numeric(pROC::auc(b, partial.auc = c(1, .7), partial.auc.focus = "specificity",
                                 partial.auc.correct = FALSE))
  expected <- tab[match(s, tab$Noise), 2]
  stopifnot(abs(expected - reference) < 1e-7)
  a
}
tab$AUCcheck <- vapply(grid, compare_auc, numeric(1))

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
