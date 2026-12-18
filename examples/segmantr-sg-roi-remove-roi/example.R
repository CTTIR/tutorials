set.seed(4702)
dat <- data.frame(ID = paste0("R", 1:6), Left = seq(5, 55, 10))
layer <- segmantR::sg_roi_layer("boxes")
for (i in seq_len(nrow(dat))) {
  x <- dat$Left[i]
  r <- segmantR::sg_roi_rect(x, 5, x + 5, 10, label = "common", id = dat$ID[i])
  layer <- segmantR::sg_roi_layer_add(layer, r)
}
p <- segmantR::sg_roi_project(segmantR::sg_roi_frame(c(64, 64)), layer)
tab <- purrr::map_dfr(dat$ID, function(key) {
  copy <- segmantR::sg_roi_remove_roi(p, key)
  keys <- segmantR::sg_roi_rois(copy)$roi_id
  left <- dat$Left[dat$ID %in% keys]
  stopifnot(setequal(keys, setdiff(dat$ID, key)))
  data.frame(Excluded = key, Count = length(keys), Leftmost = min(left),
             Rightmost = max(left) + 5, Span = max(left) + 5 - min(left))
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
