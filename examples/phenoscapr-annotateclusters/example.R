set.seed(4467)
dat <- data.frame(id = seq_len(60), group = rep(1:3, each = 20),
                  x = runif(60), y = runif(60), matrix(rnorm(300), ncol = 5))
counts <- as.matrix(dat[5:9])
colnames(counts) <- paste0("M", 1:5)
counts[cbind(dat$id, dat$group)] <- counts[cbind(dat$id, dat$group)] + 2
dat[5:9] <- counts
meta <- data.frame(cell_id = dat$id, sample_id = "S", expr_cluster = dat$group)
obj <- phenoscapR::CreateSpatialObject(counts, dat[c("x", "y")], meta)
obj <- phenoscapR::NormaliseData(obj, "zscore")
labels <- phenoscapR::AnnotateClusters(obj, n_markers = 1L, add_column = FALSE)
print(labels)
tab <- do.call(rbind, lapply(1:3, function(k) {
  z <- obj@data
  excess <- matrixStats::colMeans2(z, rows = which(dat$group == k)) - colMeans(z)
  j <- which.max(excess)
  stopifnot(labels[as.character(k)] == paste0(colnames(z)[j], "+"))
  data.frame(Group = k, Leading = j, Elevation = excess[j],
             Separation = diff(sort(excess, decreasing = FALSE)[4:5]))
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
