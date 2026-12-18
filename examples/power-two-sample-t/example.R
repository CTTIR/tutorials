library(inferguidR)
method <- "t_means_two_independent"
parameters <- list(d = 0.5, allocation_ratio = 1)
settings <- list(tails = "two")
# Each row is a prospective design for a different target.
dat <- data.frame(target = c(.60, .70, .75, .80, .85, .90))
plan <- function(target) {
  inputs <- c(list(alpha = .05, power = target), parameters)
  spec <- analysis_spec(method, "a_priori", inputs = inputs,
                        options = settings)
  result <- solve_design(spec)
  stopifnot(result$status$code == "ok")
  c(Total = result$solved$n_total,
    Achieved = result$achieved$power,
    Size = result$achieved$alpha)
}
designs <- t(vapply(dat$target, plan, numeric(3)))
tab <- data.frame(Target = dat$target, designs)
stopifnot(all(tab$Achieved >= tab$Target - 1e-8))
# Compare design power with stats at the actual integer sizes.
reference <- vapply(tab$Total, function(n)
  power.t.test(n = n/2, delta = .5, sd = 1, type = "two.sample",
               strict = TRUE, sig.level = .05)$power, numeric(1))
stopifnot(max(abs(reference - tab$Achieved)) < 1e-6)

# Examine completion counts separately from the original power calculation.
groups <- 2L
loss_grid <- (0:30) / 100
recruit <- function(i) {
  needed <- ceiling(tab$Total[i] / groups)
  keep <- 1 - loss_grid
  # Equal allocation with independent completion events.
  average <- ceiling(needed / keep - 1e-10)
  # Number of failures observed before 'needed' successes.
  spare <- stats::qnbinom(.90^(1/groups), size = needed, prob = keep)
  joint_n <- needed + spare
  probability <- function(n) {
    stats::pbinom(needed - 1L, size = n, prob = keep, lower.tail = FALSE)^groups
  }
  stopifnot(all(probability(joint_n) >= .9 - 1e-10),
            all(probability(joint_n - 1) < .9 + 1e-10))
  data.frame(Target = tab$Target[i], Loss = loss_grid, Groups = groups,
             Minimum = groups * needed, MeanPlan = groups * average,
             MeanChance = probability(average), JointPlan = groups * joint_n,
             JointChance = probability(joint_n))
}
retention <- purrr::map_dfr(seq_len(nrow(tab)), recruit)
write.csv(retention, "retention.csv", row.names = FALSE)
focus <- retention[retention$Target == .80, ]
print(focus[focus$Loss == .10, ])
curve <- ggplot2::ggplot(focus, ggplot2::aes(x = Loss * 100)) +
  ggplot2::geom_step(ggplot2::aes(y = MeanPlan, colour = "Expected count")) +
  ggplot2::geom_step(ggplot2::aes(y = JointPlan, colour = "90% chance")) +
  ggplot2::scale_colour_manual(values = c("Expected count" = "#087D79", "90% chance" = "#AD5031")) +
  ggplot2::labs(x = "Incomplete units (%)", y = "Starting units", colour = NULL) +
  ggplot2::theme_minimal()
print(curve)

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
