set.seed(4319)
reference_fixture <- function() {
  d <- c(2L, 3L, 2L)
  wl <- c(550, 690)
  make <- function(value, role, key) {
    ref <- list(role = role, source_sha256 = strrep(key, 64L), sensor_id = "sensor1",
      grid_id = "grid1", response_id = "response1", setup_id = "bench1",
      integration_time_ms = 25, gain = 1, temperature_c = 22,
      linear = TRUE, verified = TRUE)
    hyperspectR::hsi_cube(array(value, d), wl, fwhm = 5, mask = matrix(TRUE, 2, 3),
      metadata = list(processing_mode = "raw", encoding = "linear",
        frame_flags = 0L, sample_valid = array(TRUE, d), reference = ref))
  }
  list(signal = make(60L, "signal", "a"), dark = make(10L, "dark", "b"),
    white = make(110L, "white", "c"),
    panel = data.frame(wavelength = wl, reflectance = c(.8, .9)),
    uncertainty = list(signal = array(2, d), dark = array(1, d),
      white = array(3, d), panel = c(.01, .02)),
    protocol = list(id = "synthetic-1", evidence = "test design",
      panel_id = "panel-1", panel_evidence = "test certificate",
      independent = TRUE, min_span = 10, min_snr = 5, saturation = 255,
      max_uncertainty = .05, max_temperature_delta = 1))
}
response_fixture <- function() {
  basis <- cbind(c(0, 1, 0, 0, 0), c(0, 0, 0, 1, 0))
  weights <- cbind(c(.25, .75), c(0, 1))
  list(response_nm = seq(480, 760, 70), native_nm = c(550, 690), native = basis,
    target_nm = c(655, 690), target = basis %*% weights, weights = weights,
    sensor_id = "sensor1", response_id = "response1", setup_id = "bench1",
    target_id = "test", native_sha256 = strrep("d", 64), target_sha256 = strrep("e", 64),
    max_tv = c(.01, .01), response_std = c(.001, .002))
}
input <- reference_fixture()
input$signal$data[] <- rep(seq(50, 75, 5), 2)
z <- do.call(hyperspectR::hs_reference_calibrate, input)
spec <- response_fixture()
p <- do.call(hyperspectR::hs_response_plan, spec)
m <- hyperspectR::hs_response_apply(z, p, z$digest, p$digest)
dat <- data.frame(Site = 1:6, A = as.vector(z$cube$data[, , 1]),
                  B = as.vector(z$cube$data[, , 2]))
check <- matrixStats::rowWeightedMeans(as.matrix(dat[2:3]), w = spec$weights[, 1])
tab <- data.frame(Site = 1:6, Combined = as.vector(m$cube$data[, , 1]),
                  Direct = check, Second = as.vector(m$cube$data[, , 2]),
                  UpperSD = as.vector(m$std_upper[, , 1]))
stopifnot(max(abs(tab$Combined - tab$Direct)) < 1e-8, max(abs(tab$Second - dat$B)) < 1e-8)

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
