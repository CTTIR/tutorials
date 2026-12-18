set.seed(4278)
dims <- c(3L, 4L, 2L, 3L)
v <- array(seq_len(prod(dims)) / prod(dims), dims)
dat <- data.frame(frame_id = c("F1", "F2", "F3"), slot = c(1L, 4L, 9L),
                  acquisition_id = "a", sequence_id = "s", time = c(0, 1, 5),
                  capture_tick = c("1000", "2000", "6000"), clock_id = "A",
                  segment = 1L, timing_quality = "ordered")
b <- list(values = v, valid = array(TRUE, dims), spatial = array(TRUE, dims[c(1, 2, 4)]),
          band_valid = matrix(TRUE, 2, 3), quality = array(NA_integer_, dims[c(1, 2, 4)]),
          frames = dat, bands = data.frame(native_index = c(5, 8), wavelength = c(520, 670)),
          geometry = list(origin = c(0, 0), transform = diag(3)),
          quantity = list(domain = "reflectance", unit = "fraction", gain = 1, offset = 0, applied = TRUE),
          provenance = list(source_sha256 = digest::digest(v, algo = "sha256"),
                            interpretation = "v1", product = "stored"))
obj <- hypermodR::hm_from_hv_block(b)
z <- hypermodR::hm_read_block(obj, list(frame_id = c("F3", "F1", "F2"), bands = 1L))
tab <- dplyr::transmute(z$frames, Frame = frame_id, Slot = slot, Seconds = time,
                        Original = match(frame_id, dat$frame_id))
stopifnot(all(tab$Slot == dat$slot[tab$Original]), all(tab$Seconds == dat$time[tab$Original]))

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
