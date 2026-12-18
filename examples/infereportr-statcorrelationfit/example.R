set.seed(4404)
dat <- data.frame(X = seq(-2, 2, length.out = 45))
dat$Y <- 4 + 2 * dat$X + rnorm(nrow(dat), sd = 1.3)
g <- ggplot2::ggplot(dat, ggplot2::aes(X, Y)) +
  ggplot2::geom_point(size = 2.8, colour = "#176D71") +
  infereportR::stat_correlation(method = "correlation_pearson", fit = TRUE) +
  ggplot2::theme_minimal(base_size = 14) + ggplot2::expand_limits(y = 12)
stopifnot(inherits(infereportR::StatCorrelationFit, "ggproto"),
          inherits(g$layers[[2]]$stat, "StatCorrelationFit"))
z <- ggplot2::ggplot_build(g)$data[[2]]
idx <- unique(round(seq(1, nrow(z), length.out = 15)))
fit <- lm(Y ~ X, data = dat)
tab <- data.frame(Position = z$x[idx], Line = z$y[idx],
                  Direct = as.numeric(predict(fit, data.frame(X = z$x[idx]))),
                  Width = z$ymax[idx] - z$ymin[idx])
stopifnot(max(abs(tab$Line - tab$Direct)) < 1e-7)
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
