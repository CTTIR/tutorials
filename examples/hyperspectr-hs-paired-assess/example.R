set.seed(4314)
profile <- function(name, native, width) {
  grid <- c(730, 741, 750, 770)
  y <- cbind(train = rep(.4, 4), control = rep(.1, 4), signal = 1 - abs(grid - 750) / 20)
  hyperspectR::hs_forward_response(grid, y, 750 + c(-width, 0, width), c(0, 1, 0),
                                   750, native, name, "synthetic-panel", "synthetic")
}
a <- profile("scan", seq(500, 995, 5), 20)
b <- profile("xmr", seq(430, 910, 8), 10)
design <- data.frame(day = c("fit", rep(paste0("d", 1:6), each = 2)),
                     target = c("train", rep(c("control", "signal"), 6)),
                     split = c("calibration", rep("validation", 12)),
                     control = c(FALSE, rep(c(TRUE, FALSE), 6)))
margin <- c(tivita = .03, cubert = .03, difference = .02)
p <- hyperspectR::hs_paired_protocol(a, b, design, margin, margin / 10,
                                    "calibration", "geometry", "illumination", min_days = 6L)
dat <- dplyr::filter(p$schedule, split == "validation")
step <- rep(c(-3, -2, -1, 1, 2, 3) / 1000, each = 4)
dat$tivita <- a$values[dat$target] + step
dat$cubert <- b$values[dat$target] - step
dat$reference_ok <- dat$geometry_ok <- dat$stable <- dat$control_ok <- dat$independent <- TRUE
for (field in names(p$ids)) dat[[field]] <- p$ids[[field]]
z <- hyperspectR::hs_paired_assess(p, dat, p$digest)
stopifnot(z$status == "SYNTHETIC", z$n_days == 6L)
r <- z$intervals
radius <- qt(.95, 5) * apply(z$day_errors, 2, sd) / sqrt(6) + margin / 10
stopifnot(max(abs(r$upper - r$estimate - radius)) < 1e-10)
tab <- data.frame(Contrast = rownames(r), Lower = r$lower, Upper = r$upper,
                  Margin = r$margin, Inside = as.integer(r$inside))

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
