library(hyperspectR)
set.seed(2026)
d <- c(1L, 2L, 1L)
capture <- function(counts, role, key) {
    ref <- list(role = role, source_sha256 = strrep(key, 64), sensor_id = "demo",
        grid_id = "grid", response_id = "band", setup_id = "bench", integration_time_ms = 25,
        gain = 1, temperature_c = 20, linear = TRUE, verified = TRUE)
    hsi_cube(array(counts, d), 550, mask = matrix(TRUE, 1, 2), metadata = list(processing_mode = "raw",
        encoding = "linear", sample_valid = array(TRUE, d), frame_flags = 0L, reference = ref))
}
u <- list(signal = array(2, d), dark = array(1, d), white = array(3, d), panel = 0.01)
rules <- list(id = "demo", evidence = "test design", panel_id = "P", panel_evidence = "test fixture",
    independent = TRUE, min_span = 10, min_snr = 5, saturation = 255, max_uncertainty = 0.05,
    max_temperature_delta = 1)
result <- hs_reference_calibrate(capture(c(60, 255), "signal", "a"), capture(10, "dark", "b"),
    capture(110, "white", "c"), data.frame(wavelength = 550, reflectance = 0.8),
    u, rules)

# Keep a numeric extract of the result for the comparison.
field <- result$flags$saturation
v <- as.numeric(field)
dat <- data.frame(Index = seq_along(v), Value = v)
dat <- dplyr::filter(dat, is.finite(Value))
prob <- seq(0, 1, by = 0.1)
tab <- data.frame(Percent = round(100 * prob),
  Linear = as.numeric(quantile(dat$Value, prob, type = 7)),
  Observed = as.numeric(quantile(dat$Value, prob, type = 1)))
tab$AtOrBelow <- ecdf(dat$Value)(tab$Linear)
stopifnot(isTRUE(all.equal(tab$Linear[6], median(dat$Value))))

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
