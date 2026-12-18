library(infercalcR)
# Simulated deliveries with known counts by ripeness and selection
dat <- data.frame(batch = LETTERS[1:8],
                  tp = c(24,18,24,24,46,16,30,12),
                  fn = c(6,12,6,6,14,4,10,3),
                  fp = c(7,4,14,7,4,8,12,18),
                  tn = c(63,66,56,133,36,72,48,67))
evaluate <- function(j) {
  counts <- unlist(dat[j, c("tp", "fn", "fp", "tn")])
  values <- classification_metrics(counts)
  row <- values[values$metric_id == "ppv_gap_max_prevalence", ]
  stopifnot(nrow(row) == 1, row$status == "ok")
  row$value
}
value <- vapply(seq_len(nrow(dat)), evaluate, numeric(1))
direct <- with(dat, sqrt(fp/(fp+tn))/(sqrt(tp/(tp+fn))+sqrt(fp/(fp+tn))))
stopifnot(max(abs(value - direct)) < 1e-10)
tab <- data.frame(Batch = dat$batch, ppv_gap_max_prevalence = value,
                  Ripe = dat$tp + dat$fn, Selected = dat$tp + dat$fp)

# Compare with yardstick on the individual labels reconstructed from the cells.
audit_batch <- function(i) {
  sizes <- unlist(dat[i, c("tp", "fn", "fp", "tn")])
  labels <- function(v) factor(rep(v, sizes), levels = c(1, 0))
  observed <- labels(c(1, 1, 0, 0))
  selected <- labels(c(1, 0, 1, 0))
  fixed <- classification_metrics(sizes)
  accuracy <- fixed$value[fixed$metric_id == "accuracy"]
  stopifnot(abs(accuracy - yardstick::accuracy_vec(observed, selected)) < 1e-10)
  recall <- yardstick::recall_vec(observed, selected)
  spec <- yardstick::spec_vec(observed, selected)
  reference <- sqrt(1 - spec) / (sqrt(recall) + sqrt(1 - spec))
  stopifnot(abs(value[i] - reference) < 1e-9)
  accuracy
}
tab$AccuracyCheck <- vapply(seq_len(nrow(dat)), audit_batch, numeric(1))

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
