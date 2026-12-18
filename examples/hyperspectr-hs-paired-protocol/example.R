set.seed(4315)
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
dat <- p$schedule
plan <- dplyr::filter(dat, split == "validation")
tab <- dplyr::summarise(dplyr::group_by(plan, day), Rows = dplyr::n(),
                          Targets = dplyr::n_distinct(target),
                          Controls = sum(target == "control"),
                          Signals = sum(target == "signal"))
stopifnot(nrow(tab) == 6L, all(tab$Controls == tab$Signals))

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
