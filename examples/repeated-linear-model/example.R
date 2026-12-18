library(infercalcR)
method <- "lmm_repeated_measures"
spec <- method_spec(method, alternative = "two.sided", conf.level = 0.95)
inputs <- list(data = structure(list(factor = structure(c(1L, 2L, 3L, 1L, 2L, 3L, 1L,
2L, 3L, 1L, 2L, 3L, 1L, 2L, 3L, 1L, 2L, 3L, 1L, 2L, 3L, 1L, 2L, 3L), levels = c("before",
"during", "after"), class = "factor"), cluster = c(1L, 1L, 1L, 2L, 2L, 2L,
3L, 3L, 3L, 4L, 4L, 4L, 5L, 5L, 5L, 6L, 6L, 6L, 7L, 7L, 7L, 8L, 8L, 8L),
    id = 1:24, y = c(-6, -3, 1, -2, -2, 2, -1, 2, 3, 1, 2, 4, 0, 4, 6, 2,
    3, 8, 5, 5, 9, 5, 8, 12)), out.attrs = list(dim = c(factor = 3L, cluster = 8L
), dimnames = list(factor = c("factor=before", "factor=during", "factor=after"
), cluster = c("cluster=1", "cluster=2", "cluster=3", "cluster=4", "cluster=5",
"cluster=6", "cluster=7", "cluster=8"))), row.names = c(NA, -24L), class = "data.frame"),
    independent_clusters = TRUE, random_intercept_justified = TRUE)
fit <- do.call(run_inference, c(list(spec = spec), inputs))
result <- result_data(fit)
stopifnot(result_metadata(fit)$method_id == method,
          any(result$status == "ok"))
print(result[, c("estimand", "estimate", "p.value", "status")])

dat <- inputs$data
groups <- dat$factor
parts <- split(dat$y, groups)
tab <- data.frame(Group = names(parts), N = lengths(parts),
                  Mean = sapply(parts, mean), SD = sapply(parts, sd))

# Inspect a companion calculation. Check the estimand and conventions before comparing.
alt <- lme4::lmer(y ~ factor + (1 | cluster), data = dat)
print(broom.mixed::tidy(alt, effects = "fixed", conf.int = TRUE))
print(emmeans::emmeans(alt, ~ factor))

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
