# Compare count profiles at matched exposure
set.seed(2026)
g <- factor(rep(c("A", "B"), each = 6))
b <- factor(rep(1:2, 6))
mu <- outer(seq(25, 82, by = 3), rep(1, 12))
mu[1:4, 7:12] <- 2 * mu[1:4, 7:12]
counts <- matrix(rnbinom(length(mu), mu = mu, size = 25), ncol = 12)
dimnames(counts) <- list(paste0("item", 1:20), paste0("sample", 1:12))
dat <- data.frame(sample = colnames(counts), g, b, t(counts))
print(table(g, b))
rate <- bambamR::bb_normalize(counts, method = "cpm")
stopifnot(max(abs(rate - edgeR::cpm(counts))) < 1e-5)
design <- model.matrix(~ b + g)
y <- edgeR::DGEList(counts)
y <- edgeR::calcNormFactors(y)
y <- edgeR::estimateDisp(y, design)
fit <- edgeR::glmQLFit(y, design)
test <- edgeR::glmQLFTest(fit, coef = 3)$table
tab <- data.frame(Item = 1:20, Change = test$logFC, P = test$PValue,
                  Adjusted = p.adjust(test$PValue, "BH"))
print(cor(t(scale(t(log1p(rate))))))
print(sapply(7:12, function(i) mean(rate[1, setdiff(7:12, i)]) -
                             mean(rate[1, 1:6])))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Check the actual design, then remove one cell in a separate copy
  stopifnot(identical(colnames(counts), dat$sample), qr(design)$rank == ncol(design))
  print(table(g, b))
  print(xtabs(~ g + b, subset(dat, !(g == "B" & b == "2"))))

  # 2. Compare raw column totals and effective library sizes
  size <- colSums(counts)
  effective <- y$samples$lib.size * y$samples$norm.factors
  print(data.frame(size, effective, offset = log(effective)))
  print(edgeR::cpm(y)[1, ] - rate[1, ])

  # 3. Show the impact of an extra dispersion term at the fitted means
  m <- rowMeans(counts)
  print(head(data.frame(Poisson = m, NB = m + y$tagwise.dispersion * m^2)))
  print(which(rowSums(counts > 0) < 3))

  # 4. Append ten large probabilities to the testing family
  expanded <- p.adjust(c(tab$P,rep(.95,10)), "BH")[seq_len(nrow(tab))]
  print(head(data.frame(tab$Adjusted, expanded)))

  # 5. Compare two heatmaps and inspect the row ordering after a deletion
  z <- log1p(rate)
  heatmap(z, scale = "none", Colv = NA)
  heatmap(z, scale = "row", Colv = NA)
  print(hclust(dist(z[,g=="A"]))$order)

  # 6. Refit after dropping each independent column
  leave <- purrr::map_dfr(seq_len(ncol(counts)), function(j) {
    sub <- edgeR::calcNormFactors(edgeR::DGEList(counts[,-j]))
    X <- design[-j, ]
    fit_i <- edgeR::glmQLFit(edgeR::estimateDisp(sub,X), X)
    tt <- edgeR::glmQLFTest(fit_i, coef = 3)$table
    data.frame(omit = j, first = tt$logFC[1], selected = sum(p.adjust(tt$PValue,"BH")<.05))
  })
  print(leave)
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
