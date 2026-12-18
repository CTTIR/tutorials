# Plan first, observe second
set.seed(2026)
spec <- inferguidR::analysis_spec("t_means_two_independent", "a_priori",
  inputs = list(alpha = .05, power = .80, d = .5, allocation_ratio = 1),
  options = list(tails = "two"))
plan <- inferguidR::solve_design(spec)
n <- plan$solved$n_total/2
stopifnot(abs(pwr::pwr.t.test(n = n, d = .5, type = "two.sample")$power -
              plan$achieved$power) < 1e-5)
x <- rnorm(n, .5, 1.3)
y <- rnorm(n)
dat <- data.frame(row_index = 1:n, first = x, second = y)
compare <- function(equal) {
  method <- if (equal) "t_means_two_independent_student" else "t_means_two_independent_welch"
  fit <- infercalcR::run_inference(infercalcR::method_spec(method), x = x, y = y)
  a <- infercalcR::result_data(fit)
  check <- t.test(x, y, var.equal = equal)
  stopifnot(abs(a$p.value[1] - check$p.value) < 1e-6)
  data.frame(Method = if (equal) "Pooled" else "Welch", Estimate = mean(x) - mean(y),
    Low = check$conf.int[1], High = check$conf.int[2], P = check$p.value)
}
tab <- rbind(compare(TRUE), compare(FALSE))
print(broom::tidy(t.test(x, y)))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Keep the raw difference distinct from its standardised planning value
  goal <- data.frame(unit = "points",difference = .5, assumed_sd = 1)
  goal$d <- goal$difference/goal$assumed_sd
  print(goal)

  # 2. Construct independent identifiers for values stored on the same display row
  ids <- c(paste0("first-",dat$row_index),paste0("second-",dat$row_index))
  stopifnot(!anyDuplicated(ids), length(ids)==length(x)+length(y))

  # 3. Vary the assumed effect before interpreting the observed measurements
  plans <- inferguidR::sweep_design(spec,"d",c(.3,.4,.5,.6))
  print(plans[,c("value","solved_n_total","achieved_power")])

  # 4. Compare the standard errors and the reference degrees of freedom
  fits <- lapply(c(FALSE,TRUE), function(pool) broom::tidy(t.test(x,y,var.equal=pool)))
  print(dplyr::bind_rows(fits)[c("estimate","parameter","conf.low","conf.high")])

  # 5. Check the practical target against both intervals
  print(transform(tab, includes_target = Low <= goal$difference & High >= goal$difference))
  print((mean(x)-mean(y))/sqrt((var(x)+var(y))/2))

  # 6. Put both differences on the same axis
  print(ggplot2::ggplot(tab, ggplot2::aes(Estimate,Method)) +
    ggplot2::geom_segment(ggplot2::aes(x = Low,xend = High,yend = Method)) +
    ggplot2::geom_point() + ggplot2::geom_vline(xintercept = 0,linetype = 2))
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
