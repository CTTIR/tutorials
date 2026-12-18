library(infercalcR)
method <- "cluster_hierarchical_ward"
spec <- method_spec(method, alternative = "two.sided", conf.level = 0.95)
inputs <- list(data = structure(list(id = c("case01", "case02", "case03", "case04",
"case05", "case06", "case07", "case08", "case09", "case10", "case11", "case12",
"case13", "case14", "case15", "case16", "case17", "case18"), x = c(-5, -4.6,
-5.2, -4.8, -5.1, -4.9, 0, 0.4, -0.2, 0.2, -0.1, 0.1, 5, 5.4, 4.8, 5.2, 4.9,
5.1), y = c(-4, -4.2, -3.8, -4.1, -3.9, -4, 1, 0.8, 1.2, 0.9, 1.1, 1, 5,
4.8, 5.2, 4.9, 5.1, 5)), class = "data.frame", row.names = c(NA, -18L)),
    variables = c("x", "y"), k = 3, standardize = TRUE, independent_units = TRUE)
fit <- do.call(run_inference, c(list(spec = spec), inputs))
result <- result_data(fit)
stopifnot(result_metadata(fit)$method_id == method,
          any(result$status == "ok"))
print(result[, c("estimand", "estimate", "p.value", "status")])

dat <- inputs$data
tab <- data.frame(Measure = c("Silhouette", "Adjusted Rand"),
                  Value = result$estimate[1:2])

# Inspect a companion calculation. Check the estimand and conventions before comparing.
distances <- dist(scale(dat[inputs$variables]))
groups <- cutree(hclust(distances, method = "ward.D2"), k = inputs$k)
print(summary(cluster::silhouette(groups, distances))$avg.width)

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
