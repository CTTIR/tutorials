set.seed(4346)
v <- array(0, c(26, 34, 1, 4))
patch <- matrix(runif(49), 7)
dat <- data.frame(Slot = 1:4, X = c(0, 1, 2, 3), Y = c(0, -1, -2, -3))
for (i in dat$Slot) v[10:16 + dat$Y[i], 11:17 + dat$X[i], 1, i] <- patch
src <- hypervideoR::hv_source(v, ticks = 1:4, quality = array(0, c(26, 34, 4)), frame_flags = rep(0, 4))
h <- hypervideoR::hv_open(src)
b <- hypervideoR::hv_read_block(h)
hypervideoR::hv_close(h)
fit <- hypervideoR::hv_track(b, 10:16, 11:17, 1, radius = 4)
tab <- dplyr::bind_rows(lapply(2:4, function(i) {
  a <- hypervideoR::hv_proposal(b, fit, i, list(label = "patch"), "moving", "track")
  z <- a$transforms[[1]]
  data.frame(Frame = i, X = z$matrix[1, 3], Y = z$matrix[2, 3],
             KnownX = dat$X[i], KnownY = dat$Y[i])
}))
stopifnot(all(tab$X == tab$KnownX), all(tab$Y == tab$KnownY))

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
