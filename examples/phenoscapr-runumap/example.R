library(phenoscapR)
set.seed(2026)
n <- 180L
coords <- data.frame(x = runif(n), y = runif(n))
group <- factor(ifelse(coords$x < .45, "left", "right"))
features <- matrix(rnorm(n * 8), ncol = 8)
features[,1] <- features[,1] + 2 * (group == "right")
features[,2] <- features[,2] + 3 * coords$y
colnames(features) <- paste0("feature", 1:8)
obj <- CreateSpatialObject(features, coords)
fit <- RunUMAP(obj, use_pca = FALSE, n_neighbors = 12L, seed = 2026L,
               n_threads = 1L)
layout <- Embeddings(fit, "umap")
dat <- data.frame(features, axis1 = layout[,1], axis2 = layout[,2])
# k is the size of the audit neighbourhood, with self excluded.
tab <- purrr::map_dfr(c(2, 4, 6, 8, 10, 15, 20, 25), function(k) {
  a <- FNN::get.knn(as.matrix(features), k = k)$nn.index
  b <- FNN::get.knn(as.matrix(layout), k = k)$nn.index
  fraction <- vapply(seq_len(nrow(a)), function(i)
    length(intersect(a[i, ], b[i, ]))/k, numeric(1))
  data.frame(K = k, Retained = mean(fraction), Lower = unname(quantile(fraction,.1)),
             Chance = k/(nrow(a)-1))
})
stopifnot(all(tab$Retained >= 0 & tab$Retained <= 1))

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
