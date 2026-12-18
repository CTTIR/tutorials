set.seed(4182)
# Arithmetic exercise only. These coordinates are entirely invented.
layout <- gaitR::gait_gdi_layout()
basis <- matrix(0, nrow(layout), 15,
                dimnames = list(layout$key, paste0("f", 1:15)))
basis[cbind(1:15, 1:15)] <- 1
cases <- matrix(0, nrow(layout), 2, dimnames = list(layout$key, c("low", "high")))
cases[1, ] <- c(1, 4)
ref <- gaitR::gait_gdi_reference(
  basis = basis, control_mean = setNames(rep(0, 15), colnames(basis)),
  control_log_mean = log(2), control_log_sd = log(2),
  provenance = list(basis = "Synthetic unit vectors for algebra only",
                    controls = "Invented constants with no population interpretation",
                    verification = "Direct evaluation at distances one and four"),
  verification = list(kinematics = cases, gdi = c(low = 110, high = 90))
)
dat <- as.data.frame(layout)
dat$key <- NULL
dat$cycle <- 1L
dat$side <- "left"
dat$value <- 0
tab <- purrr::map_dfr(c(.5, 1, 2, 4, 8), function(k) {
  d <- dat
  d$value[1] <- k
  z <- gaitR::gait_deviation_index(d, ref, unit = "deg")
  data.frame(Input = k, Distance = z$distance, LogDistance = z$log_distance,
             Scaled = z$gdi, Direct = 100 - 10 * log2(k / 2))
})
stopifnot(max(abs(tab$Scaled - tab$Direct)) < 1e-8)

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
