library(hyperspectR)
set.seed(2026)
cube <- hs_example_cube()
# Add a smooth change of shape to the boundary between the two labels.
d <- dim(cube$data)
spectra <- matrix(cube$data, ncol = d[3])
# Use only the first and last part of the frame for training.
coords <- expand.grid(i = seq_len(d[1]), j = seq_len(d[2]))
labels <- matrix(ifelse(coords$i <= d[1]/2 + round(5*sin(coords$j*pi/15)), "upper", "lower"), d[1])
train <- matrix(coords$j <= 5 | coords$j > d[2] - 5, d[1])
fit <- hs_classify_rf(cube, labels, training_mask = train,
                       num.trees = 150L, num.threads = 1L, seed = 2026L)
dat <- cbind(coords, truth = as.vector(labels), training = as.vector(train),
             predicted = as.vector(fit$class_map), as.data.frame(spectra))
dat$truth <- factor(dat$truth)
dat$predicted <- factor(dat$predicted, levels = levels(dat$truth))
stopifnot(!anyNA(dat$predicted))
test <- dat[!dat$training, ]
tab <- purrr::map_dfr(split(test, test$j), function(z) {
  data.frame(Column = z$j[1],
    Accuracy = yardstick::accuracy_vec(z$truth, z$predicted),
    UpperRecall = yardstick::sens_vec(z$truth, z$predicted, event_level = "second"),
    LowerRecall = yardstick::spec_vec(z$truth, z$predicted, event_level = "second"))
})
stopifnot(all(tab$Accuracy >= 0 & tab$Accuracy <= 1))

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
