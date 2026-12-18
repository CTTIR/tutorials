# Reference levels crossed with three batches
set.seed(2026)
dat <- expand.grid(level = 0:9, batch = factor(1:3), replicate = 1:3)
dat$response <- with(dat, 2 + 3*level + .12*level^2 +
  as.numeric(batch)/4 + rnorm(nrow(dat), 0, .35))
stopifnot(!anyDuplicated(dat[1:3]))
print(xtabs(~ level + batch, dat))
fit <- subset(dat, !level %in% c(2, 7))
linear <- lm(response ~ level + batch, fit)
curve <- lm(response ~ level + I(level^2) + batch, fit)
stopifnot(all(coef(curve)[2] + 2 * coef(curve)[3] * 0:9 > 0))
dat$linear <- predict(linear, dat)
dat$curve <- predict(curve, dat)
tab <- dat |> dplyr::group_by(level) |>
  dplyr::summarise(Mean = mean(response), Spread = sd(response),
    LinearError = mean(abs(response - linear)),
    CurveError = mean(abs(response - curve)))
print(tab[tab$level %in% c(2, 7), ])
print(broom::tidy(curve, conf.int = TRUE))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Enumerate the expected layout before reading the responses
  layout <- expand.grid(level = 0:9, batch = factor(1:3), replicate = 1:3)
  key <- names(layout)
  print(dplyr::anti_join(layout, dat, by = key))
  stopifnot(!anyDuplicated(dat[key]), nrow(dat) == nrow(layout))

  # 2. Group the residuals by known standard concentration
  res <- broom::augment(linear, data = fit)
  print(aggregate(.resid ~ level, res, mean))
  print(range(fit$level))

  # 3. Confirm that two excluded levels have independent prediction errors
  hold <- subset(dat, level %in% c(2,7))
  print(with(hold, c(line = mean(abs(response - linear)),
                     curve = mean(abs(response - curve)))))
  print(range(coef(curve)[2] + 2 * coef(curve)[3] * seq(0,9,.01)))

  # 4. Calculate within-batch variation separately from variation between batches
  repeat_sd <- aggregate(response ~ level + batch, dat, sd)
  batch_mean <- aggregate(response ~ level + batch, dat, mean)
  print(aggregate(response ~ level, repeat_sd, mean))
  print(aggregate(response ~ level, batch_mean, sd))

  # 5. Fit an illustrative batch intercept and compare the fixed curve
  mixed <- lme4::lmer(response ~ level + I(level^2) + (1|batch), data = fit)
  print(lme4::fixef(mixed))
  print(lme4::isSingular(mixed))
  stopifnot(nlevels(fit$batch) == 3)

  # 6. Retain a common zero for the two batch differences
  ci <- subset(broom::tidy(curve, conf.int = TRUE), grepl("batch", term))
  print(ggplot2::ggplot(ci, ggplot2::aes(estimate, term)) +
    ggplot2::geom_vline(xintercept = 0, linetype = 2) +
    ggplot2::geom_segment(ggplot2::aes(x = conf.low, xend = conf.high, yend = term)) +
    ggplot2::geom_point())
  stopifnot(nobs(curve) + nrow(hold) == nrow(layout))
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
