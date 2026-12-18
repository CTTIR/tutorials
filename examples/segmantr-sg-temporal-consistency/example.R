set.seed(4717)
d <- c(12L, 15L, 2L, 2L)
g <- expand.grid(y = 1:12, x = 1:15, band = 1:2, when = 1:2)
g$signal <- with(g, .1 + .6 * ((x - 5 - when)^2 + (y - 6)^2 <= 6) + .4 * (y < 3 & x < 3))
dat <- g
block <- list(values = array(g$signal, d), valid = array(TRUE, d),
              spatial = array(TRUE, d[c(1, 2, 4)]), band_valid = matrix(TRUE, 2, 2),
              quality = array(NA_integer_, d[c(1, 2, 4)]),
              frames = data.frame(frame_id = c("A", "B"), slot = 1:2,
                sequence_id = "s", acquisition_id = "a", time = c(0, 2),
                capture_tick = c("5000", "7000"), clock_id = "A", segment = 1L,
                timing_quality = "ordered"),
              bands = data.frame(native_index = c(18, 41), wavelength = c(540, 670)),
              geometry = list(origin = c(3, 5), transform = diag(3)),
              quantity = list(domain = "reflectance", unit = "fraction", gain = 1,
                              offset = 0, applied = TRUE),
              provenance = list(source_sha256 = strrep("a", 64), interpretation = "v1",
                                product = "stored"))
segment <- function(image) {
  segmantR::sg_segment_threshold(image, channel = 1L, min_area = 1L,
                                  morphology = list(open = 0L, fill_holes = FALSE))
}
tab <- purrr::map_dfr(c(0, 2, 4, 6, 8), function(n) {
  b <- block
  if (n > 0) b$valid[, seq_len(n), 1, 2] <- FALSE
  masks <- lapply(1:2, function(i) segment(segmantR::sg_from_hsi_block(b, i)))
  z <- segmantR::sg_temporal_consistency(b, masks, min_coverage = 0.6)
  stopifnot(abs(z$coverage - (15 - n) / 15) < 1e-8)
  data.frame(Columns = n, Common = z$common, Excluded = z$excluded,
             Coverage = z$coverage, Accepted = as.integer(z$status == "ok"))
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
