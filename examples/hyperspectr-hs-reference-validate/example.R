library(hyperspectR)
set.seed(2026)
# Synthetic identities and thresholds illustrate the contract only.
d <- c(1L, 2L, 1L)
capture <- function(counts, role, key) {
  ref <- list(role = role, source_sha256 = strrep(key, 64),
    sensor_id = "demo", grid_id = "grid", response_id = "band",
    setup_id = "bench", integration_time_ms = 25, gain = 1,
    temperature_c = 20, linear = TRUE, verified = TRUE)
  hsi_cube(array(counts, d), 550, mask = matrix(TRUE, 1, 2),
    metadata = list(processing_mode = "raw", encoding = "linear",
      sample_valid = array(TRUE, d), frame_flags = 0L, reference = ref))
}
u <- list(signal = array(2, d), dark = array(1, d),
          white = array(3, d), panel = 0.01)
rules <- list(id = "demo", evidence = "test design", panel_id = "P",
  panel_evidence = "test fixture", independent = TRUE, min_span = 10,
  min_snr = 5, saturation = 255, max_uncertainty = .05,
  max_temperature_delta = 1)
dat <- data.frame(raw = seq(20, 100, 10), dark = 10, white = 110, panel = .8)
tab <- purrr::map_dfr(dat$raw, function(x) {
  z <- hs_reference_calibrate(capture(c(x,255), "signal", "a"),
    capture(10, "dark", "b"), capture(110, "white", "c"),
    data.frame(wavelength = 550, reflectance = .8), u, rules)
  stopifnot(hs_reference_validate(z))
  swapped <- z
  swapped$cube$data[1] <- z$cube$data[1] + .02
  caught <- inherits(try(hs_reference_validate(swapped), silent = TRUE), "try-error")
  stopifnot(caught, abs(z$cube$data[1] - .8*(x-10)/100) < 1e-8)
  data.frame(Signal = x, Reflectance = z$cube$data[1], Uncertainty = z$uncertainty[1])
})

# Preserve the coordinates used by the linked charts.
stopifnot(is.data.frame(dat), nrow(dat) > 0, is.data.frame(tab),
          nrow(tab) >= 2, nrow(tab) <= 64, ncol(tab) >= 3,
          ncol(tab) <= 5, !anyDuplicated(tab[[1]]),
          all(vapply(tab[-1], is.numeric, logical(1))),
          all(is.finite(as.matrix(tab[-1]))))
print(tab, row.names = FALSE, digits = 6)
write.csv(dat, "observations.csv", row.names = FALSE)
write.csv(tab, "comparison.csv", row.names = FALSE)

# Keep the tabulated order even for discrete categories.
panels <- utils::stack(tab[-1])
panels$case <- rep(seq_len(nrow(tab)), ncol(tab) - 1L)
at <- unique(round(seq(1, nrow(tab), length.out = min(7, nrow(tab)))))
chart <- ggplot2::ggplot(panels, ggplot2::aes(x = case, y = values)) +
  ggplot2::geom_segment(ggplot2::aes(xend = case, yend = 0),
                        colour = "#93c3c4", linewidth = .85) +
  ggplot2::geom_point(shape = 21, size = 3.2, stroke = .45,
                      fill = "#00756f", colour = "#123942") +
  ggplot2::scale_x_continuous(breaks = at, labels = tab[[1]][at]) +
  ggplot2::facet_wrap(~ ind, scales = "free_y", ncol = 1) +
  ggplot2::labs(x = names(tab)[1], y = NULL) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(strip.text = ggplot2::element_text(hjust = 0, face = "bold"),
                 panel.grid.major.x = ggplot2::element_blank(),
                 panel.grid.minor = ggplot2::element_blank())
ggplot2::ggsave("comparison.png", chart, width = 8.6,
                height = 2.45 * (ncol(tab) - 1), dpi = 145, bg = "white")
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(chart))
}
