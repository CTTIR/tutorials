set.seed(4293)
library(hypermodR)
data <- hm_example()
task <- hm_task("response", "regression", "spectrum", "subject_id")
w <- hm_workflow(task, hm_recipe(), hm_model_spec("lm", task))
split <- hm_split(data, task, "grouped", seed = 42, folds = 3)$folds[[1]]
test <- hm_spectra(data, list(observation_id = data@observations$observation_id[split$test]))
fit <- hm_fit(w, data, split)
expected <- hm_predict(fit, test)
collect <- function() {
  j <- hypermodR::hm_submit_job(w, data, split, control = list(seed = 42))
  on.exit(hm_cancel_job(j))
  for (i in seq_len(240)) {
    status <- hm_job_status(j)
    if (status$state != "running") break
    Sys.sleep(0.1)
  }
  if (status$state != "completed") stop(status$state)
  status$result$prediction
}
got <- collect()
stopifnot(identical(expected$observation_id, got$observation_id))
dat <- data.frame(Actual = test$observations$response, Local = as.numeric(expected$values),
                  Background = as.numeric(got$values))
tab <- purrr::map_dfr(seq_len(nrow(dat)), function(i) {
  data.frame(Row = i, Local = dat$Local[i], Background = dat$Background[i],
             AbsoluteError = abs(dat$Background[i] - dat$Actual[i]))
})
stopifnot(max(abs(tab$Local - tab$Background)) < 1e-8)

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
