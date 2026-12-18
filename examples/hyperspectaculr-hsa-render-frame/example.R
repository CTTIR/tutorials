set.seed(4335)
dat <- expand.grid(Y = 1:20, X = 1:30)
dat$Value <- with(dat, (X - 4) / 22 + .1 * sin(Y / 2))
dat$Valid <- with(dat, (X - 13)^2 + (Y - 9)^2 > 9)
dims <- c(20, 30, 1, 1)
block <- list(values = array(dat$Value, dims), valid = array(dat$Valid, dims),
              spatial = array(TRUE, dims[c(1, 2, 4)]), band_valid = matrix(TRUE),
              frames = data.frame(slot = 1, frame_id = "Demo"), bands = data.frame(wavelength = 530),
              quantity = list(unit = "fraction"), provenance = list(product = "demo"))
spec <- hyperspectaculR::hsa_display_spec(c(0, 1), unit = "fraction")
ans <- hyperspectaculR::hsa_render_frame(block, spec)
g <- ans$plot + ggplot2::theme(plot.title = ggplot2::element_text(size = 15))
tab <- do.call(rbind, lapply(split(dat, dat$Y), function(x) {
  data.frame(Line = x$Y[1], Valid = sum(x$Valid), Missing = sum(!x$Valid),
             Clipped = sum(x$Valid & (x$Value < 0 | x$Value > 1)))
}))
stopifnot(sum(tab$Clipped) == ans$provenance$clipped, sum(tab$Valid) == ans$provenance$usable)
ggplot2::ggsave("detail.png", g, width = 8, height = 4.8, dpi = 140, bg = "white")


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
