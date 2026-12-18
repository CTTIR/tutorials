library(infercalcR)
method <- "classifier_heldout_validation"
spec <- method_spec(method, alternative = "two.sided", conf.level = 0.95)
inputs <- list(tuning = structure(list(id = c("tuning_1", "tuning_2", "tuning_3", "tuning_4",
"tuning_5", "tuning_6", "tuning_7", "tuning_8"), truth = c(0, 0, 1, 0, 1,
0, 1, 1), score = c(0.1, 0.2, 0.3, 0.4, 0.6, 0.7, 0.8, 0.9)), class = "data.frame", row.names = c(NA,
-8L)), evaluation = structure(list(id = c("evaluation_1", "evaluation_2",
"evaluation_3", "evaluation_4", "evaluation_5", "evaluation_6", "evaluation_7",
"evaluation_8"), truth = c(0, 1, 0, 1, 0, 1, 0, 1), score = c(0.1, 0.2, 0.2,
0.6, 0.7, 0.8, 0.8, 0.9)), class = "data.frame", row.names = c(NA, -8L)),
    direction = "higher_is_positive", comparator = ">=", independent_splits = TRUE)
fit <- do.call(run_inference, c(list(spec = spec), inputs))
result <- result_data(fit)
stopifnot(result_metadata(fit)$method_id == method,
          any(result$status == "ok"))
print(result[, c("estimand", "estimate", "p.value", "status")])

dat <- rbind(inputs$tuning, inputs$evaluation)
cells <- c("tp", "fn", "fp", "tn")
values <- result$estimate[match(cells, result$estimand)]
tab <- data.frame(Cell = toupper(cells), Count = values, Share = values / sum(values))

# Inspect a companion calculation. Check the estimand and conventions before comparing.
obs <- factor(dat$truth, levels = c(0, 1))
area <- yardstick::roc_auc_vec(obs, dat$score, event_level = "second")
ref <- pROC::roc(obs, dat$score, levels = c("0", "1"), direction = "<", quiet = TRUE)
stopifnot(abs(area - as.numeric(pROC::auc(ref))) < 1e-8)
print(area)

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
