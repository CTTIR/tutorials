set.seed(4516)
dat <- data.frame(Key = 1:90, x = runif(90), y = runif(90), matrix(rnorm(540), ncol = 6))
counts <- as.matrix(dat[4:9])
meta <- data.frame(cell_id = dat$Key, sample_id = "S")
obj <- phenoscapR::CreateSpatialObject(counts, dat[c("x", "y")], meta)
obj <- phenoscapR::NormaliseData(obj, "zscore")
fit <- phenoscapR::RunSONG(obj, use_pca = FALSE, seed = 8L, epochs = 10L, verbose = FALSE)
embedding <- fit@reductions[["song"]]
dat$MapX <- embedding[, 1]
dat$MapY <- embedding[, 2]
tab <- do.call(rbind, lapply(c(3L, 5L, 10L, 15L), function(k) {
  a <- FNN::get.knn(obj@data, k = k)$nn.index
  b <- FNN::get.knn(embedding, k = k)$nn.index
  keep <- vapply(1:nrow(a), function(i) length(intersect(a[i, ], b[i, ])) / k, numeric(1))
  data.frame(K = k, Average = mean(keep), Median = median(keep), Chance = k / (nrow(a) - 1))
}))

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
