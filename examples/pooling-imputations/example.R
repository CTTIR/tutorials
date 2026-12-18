pages <- c(12, 16, 20, 21, 24, 27, NA, NA)
fills <- list(c(11, 15), c(21, 29), c(29, 35))
complete <- lapply(fills, function(z) replace(pages, is.na(pages), z))
q <- vapply(complete, mean, numeric(1))
u <- vapply(complete, var, numeric(1)) / length(pages)
m <- length(q)
within_var <- mean(u)
between_var <- var(q)
total <- within_var + (1 + 1/m) * between_var
df <- (m - 1) * (1 + within_var / ((1 + 1/m) * between_var))^2
pool <- mean(q) + c(-1, 1) * qt(.975, df) * sqrt(total)
naive <- mean(q) + c(-1, 1) * qt(.975, 7) * mean(sqrt(u))
check <- mice::pool.scalar(q, u, n = Inf)
stopifnot(abs(check$t - total) < 1e-10)
c(mean(q), within_var, between_var, total, df)
rbind(pool, naive)

dat <- data.frame(pages, do.call(cbind, complete))
tab <- data.frame(Draw = 1:m, Mean = q, Variance = u)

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
