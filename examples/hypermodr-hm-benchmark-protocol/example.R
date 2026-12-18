set.seed(4268)
protocol <- list(
  version = "1", program = "Spectralverse", cohort = "HeiPor",
  role = "primary_anatomy", dataset_revision = "public-v1",
  reference_revision = "review-v1", license_admitted = TRUE,
  person_grouping_verified = FALSE, source_cases = c("case1", "case2"),
  roi_ids = c("r1", "r2"), input_track = "native_spectral",
  context_budget = 1L, pretraining_overlap = "none_verified",
  prior_outcome_access = FALSE, target_access = "none",
  capabilities = list(list(
    model_id = "lm", task = "regression", platform = "R-cpu",
    qualified = FALSE, evidence = "not-run"
  ))
)
dat <- data.frame(Budget = 0:4)
tab <- purrr::map_dfr(dat$Budget, function(k) {
  p <- protocol
  p$context_budget <- as.integer(k)
  report <- tryCatch(hypermodR::hm_benchmark_protocol(p), error = function(e) NULL)
  data.frame(Budget = k, Parsed = as.integer(!is.null(report)),
             Cases = length(p$source_cases), Regions = length(p$roi_ids),
             Qualified = as.integer(isTRUE(p$capabilities[[1]]$qualified)))
})
stopifnot(tab$Parsed[1] == 0, tab$Parsed[2] == 1, all(tab$Qualified == 0))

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
