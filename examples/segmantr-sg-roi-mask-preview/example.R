set.seed(4696)
dat <- data.frame(Size = c(1, 2, 4, 8, 12, 16), X = c(5, 22, 36, 54, 72, 98))
layer <- segmantR::sg_roi_layer("boxes")
for (i in seq_len(nrow(dat))) {
  x <- dat$X[i]
  w <- dat$Size[i]
  layer <- segmantR::sg_roi_layer_add(layer,
    segmantR::sg_roi_rect(x, x, x + w, x + w, label = LETTERS[i]))
}
m <- segmantR::sg_roi_mask(segmantR::sg_roi_project(segmantR::sg_roi_frame(c(128, 128)), layer),
                            "labelled")
tab <- do.call(rbind, lapply(c(8, 12, 16, 24, 32, 48, 64, 128), function(k) {
  v <- segmantR::sg_roi_mask_preview(m, max_dim = k)
  data.frame(Limit = k, Width = ncol(v), Found = length(unique(v[v > 0])),
             Visible = sum(v > 0), Share = mean(v > 0))
}))
stopifnot(tail(tab$Found, 1) == 6)
g <- ggplot2::ggplot(tab, ggplot2::aes(Width, Found)) +
  ggplot2::geom_point(size = 4, colour = "#007A73") + ggplot2::geom_hline(yintercept = 6, linetype = 2) +
  ggplot2::scale_y_continuous(limits = c(0, 6), breaks = 0:6) + ggplot2::theme_minimal(base_size = 15)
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
