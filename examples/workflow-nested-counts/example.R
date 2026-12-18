# Independent units with repeated feature counts
set.seed(2026)
unit <- rep(1:12, each = 15)
group <- rep(c(0, 1), each = 90)
ref <- rbind(low = c(4, 6, 8, 8), high = c(8, 6, 8, 4))
counts <- matrix(rpois(length(unit)*4, as.vector(ref[1+group, ])), ncol = 4)
dat <- data.frame(unit, group, counts)
ok <- rowSums(counts) >= 12 & apply(counts, 1, max)/rowSums(counts) < .75
print(table(unit, ok))
rate <- counts[ok, ] / rowSums(counts[ok, ])
fit <- prcomp(rate, center = TRUE)
embedding <- fit$x[, 1:2]
before <- FNN::get.knn(rate, k = 5)$nn.index
after <- FNN::get.knn(embedding, k = 5)$nn.index
retained <- sapply(seq_len(nrow(rate)), function(i)
  length(intersect(before[i, ], after[i, ])) / 5)
scores <- rate %*% t(ref / rowSums(ref))
gap <- scores[, 2] - scores[, 1]
label <- ifelse(abs(gap) < .01, NA, gap > 0)
tab <- data.frame(Unit = unit[ok], label, retained) |>
  dplyr::group_by(Unit) |>
  dplyr::summarise(Count = dplyr::n(), High = mean(label, na.rm = TRUE),
                   Unclear = sum(is.na(label)), Neighbours = mean(retained))
boot <- replicate(1000, mean(sample(tab$High, replace = TRUE)))
print(quantile(boot, c(.025, .975)))
stopifnot(nrow(tab) == 12, sum(tab$Count) == sum(ok))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. One row per unit in the design, fifteen observations per unit
  key <- dplyr::distinct(dat, unit, group)
  stopifnot(nrow(key) == 12, all(table(unit) == 15))
  print(table(key$group))

  # 2. Inspect excluded observations before averaging
  quality <- data.frame(group, keep = ok, total = rowSums(counts))
  print(aggregate(keep ~ group, quality, mean))
  stopifnot(all(is.finite(rate)), max(abs(rowSums(rate) - 1)) < 1e-10)

  # 3. Compare relative composition with centred raw measurements
  centred <- scale(counts[ok, ], center = TRUE, scale = FALSE)
  print(rbind(relative = colMeans(rate), centred = colMeans(centred)))
  print(summary(quality$total[ok]))

  # 4. Compare PCA and UMAP against the original neighbour identities
  layout <- uwot::umap(rate, n_neighbors = 12, n_threads = 1, n_sgd_threads = 1,
                       init = "random", n_epochs = 100)
  near <- FNN::get.knn(layout, k = 5)$nn.index
  overlap <- vapply(seq_len(nrow(rate)), function(i)
    length(intersect(before[i, ], near[i, ]))/5, numeric(1))
  print(colMeans(cbind(PCA = retained, UMAP = overlap)))

  # 5. Check the margin for uncertain assignments against known simulation labels
  known <- group[ok] == 1
  for (limit in c(0, .005, .01, .02)) {
    decide <- abs(gap) >= limit
    print(c(limit = limit, coverage = mean(decide),
            agreement = mean((gap[decide] > 0) == known[decide])))
  }

  # 6. Change the resampling unit while retaining the same assigned observations
  row_means <- replicate(1000, mean(sample(label, replace = TRUE), na.rm = TRUE))
  print(rbind(unit_average = quantile(boot, c(.025, .975)),
              pooled_rows = quantile(row_means, c(.025, .975))))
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
