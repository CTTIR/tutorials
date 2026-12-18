set.seed(4509)
dat <- data.frame(row = rep(LETTERS[1:4], c(8, 14, 20, 32)),
                  value = rnorm(74, rep(c(-.4, .1, .6, 1), c(8, 14, 20, 32))))
z <- dplyr::summarise(dplyr::group_by(dat, row), n = dplyr::n(), estimate = mean(value),
                      se = sd(value) / sqrt(n), half = qt(.975, n - 1) * se,
                      lower = estimate - half, upper = estimate + half)
g <- phenoscapR::PlotIntervalForest(z, dat, label = "n = {n|d}", label_size = 11, label_x = .87,
                                    tick_size_x = 12, tick_size_y = 12, point_size = 12,
                                    interval_linewidth = 4, estimate_size = 32,
                                    colours = c(A = "#995537", B = "#695AA5", C = "#047D75", D = "#156088")) +
  ggplot2::theme(plot.margin = ggplot2::margin(12, 48, 16, 18))
tab <- dplyr::transmute(z, Group = row, Estimate = estimate, Low = lower, High = upper,
                        Width = upper - lower)
stopifnot(max(abs(tab$Width - 2 * z$half)) < 1e-9)
ggplot2::ggsave("detail.png", g, width = 8, height = 4.8, dpi = 140, bg = "white")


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
