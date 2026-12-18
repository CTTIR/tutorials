library(qupflowR)
set.seed(2026)
inside <- matrix(FALSE, 60, 80)
inside[12:23, 24:35] <- TRUE
hash <- function(x) digest::digest(x, algo = "sha256", serializeVersion = 2L)
registration <- list(
  contract = "hsi-registration-v1", recording_id = "simulated-scene",
  frame_id = hash(1L), slot = 5L, stream = "cube",
  observation_id = "patch", source_sha256 = hash(inside),
  interpretation_sha256 = hash("mask"),
  revision_sha256 = hash(inside), geometry_sha256 = hash(dim(inside)),
  transform_revision = "r1", centre = "zero_based", units = "pixel",
  native_dims = c(80L, 60L), view_dims = c(100L, 80L),
  forward = c(1, 0, 10, 0, 1, 10, 0, 0, 1),
  inverse = c(1, 0, -10, 0, 1, -10, 0, 0, 1),
  review = "reviewed", loss = "none"
)
received <- registration
canvas <- qp_hsi_mask(inside, received, registration)
back <- qp_hsi_mask(canvas, received, registration, inverse = TRUE)
stopifnot(identical(back, inside))
result <- canvas

# Keep a numeric extract of the result for the comparison.
field <- result
dims <- dim(field)
last <- dims[length(dims)]
z <- matrix(as.numeric(field), ncol = last)
pick <- unique(round(seq(1, last, length.out = min(12, last))))
z <- z[, pick, drop = FALSE]
z[!is.finite(z)] <- NA_real_
good <- colSums(!is.na(z)) > 0
z <- z[, good, drop = FALSE]
pick <- pick[good]
dat <- data.frame(Index = rep(seq_len(nrow(z)), length(pick)),
                  Plane = rep(pick, each = nrow(z)), Value = as.vector(z))
tab <- data.frame(Plane = pick, Count = colSums(!is.na(z)),
                  Mean = matrixStats::colMeans2(z, na.rm = TRUE),
                  Median = matrixStats::colMedians(z, na.rm = TRUE),
                  Peak = matrixStats::colMaxs(z, na.rm = TRUE))
stopifnot(isTRUE(all.equal(tab$Mean, unname(colMeans(z, na.rm = TRUE)))))

# Explore each position before reducing the data to one number per plane.
# cap the number of row positions used in the display only
x_count <- nrow(z)
show_rows <- unique(round(seq(1, x_count, length.out = min(180L, x_count))))
tiles <- dat[dat$Index %in% show_rows, ]
tiles$Position <- match(tiles$Index, show_rows)
tiles$Band <- match(tiles$Plane, pick)
summary_map <- ggplot2::ggplot(tiles,
  ggplot2::aes(x = Band, y = Position, fill = Value)) +
  ggplot2::geom_raster() + ggplot2::scale_y_reverse() +
  ggplot2::scale_x_continuous(breaks = seq_along(pick), labels = pick) +
  ggplot2::scale_fill_viridis_c(na.value = "#CBD3DD") +
  ggplot2::labs(x = "Selected index", y = "Displayed row") +
  ggplot2::theme_minimal()
print(summary_map)
# Check coverage and centre each plane independently.
residual <- sweep(z, 2, tab$Median, FUN = "-")
spread <- matrixStats::colMads(z, na.rm = TRUE, constant = 1)
print(data.frame(Plane = pick, Missing = x_count - tab$Count,
                 MedianAbsoluteDeviation = spread))
stopifnot(max(abs(matrixStats::colMedians(residual, na.rm = TRUE))) <
          1e-8 * max(1, abs(tab$Peak)))
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(summary_map))
}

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
