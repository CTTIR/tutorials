set.seed(4270)
library(hypermodR)
data <- hm_example(seed = 1L)
obs <- data@observations
id <- as.integer(sub("synthetic_subject_", "", obs$subject_id))
outer <- list(train = which(id <= 9), test = which(id > 9))
inner <- list(train = which(id <= 6), test = which(id %in% 7:9))
task <- hm_task("class", "classification", "spectrum", "subject_id")
wf <- hm_workflow(task, hm_recipe(), hm_model_spec("knn", task, list(k = 21)))
fit <- hm_fit(wf, data, inner)
take <- function(index) hm_spectra(data, list(observation_id = obs$observation_id[index]))
cal <- take(inner$test)
test <- take(outer$test)
scores <- hm_predict(fit, cal)
final <- hm_predict(fit, test)
temps <- c(.5, .75, 1, 1.5, 2, 3)
model <- hypermodR::hm_calibrate(scores, cal$observations, split = inner,
             data = data, temperature_grid = temps, fit = fit, outer_split = outer)
dat <- data.frame(Part = rep(c("cal", "test"), c(length(inner$test), length(outer$test))),
                  Observed = c(cal$observations$class == "high", test$observations$class == "high"),
                  Probability = c(scores$probabilities[, "high"], final$probabilities[, "high"]))
tab <- data.frame(Temperature = temps, Loss = model$scores,
                  Selected = as.integer(model$temperature == temps))
stopifnot(tab$Loss[tab$Selected == 1] == min(tab$Loss))
adjusted <- hm_apply_calibration(model, final)$probabilities[, "high"]
reference <- as.integer(test$observations$class == "high")
print(purrr::map_dbl(list(before = final$probabilities[, "high"], after = adjusted),
                     function(x) mean((x - reference)^2)))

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
