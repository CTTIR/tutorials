library(cellspecR)
set.seed(2026)
cells <- data.frame(cell_id = c("1", "2", "3"), image_id = "img1", sample_id = "s1",
    x = c(10, 20, 30), y = c(5, 15, 25), area = c(50, 62.5, 48))
measurements <- cbind(`cell:CD3e:mean` = c(120, 8, 95), `nucleus:FOXP3:mean` = c(3,
    1, 40))
dictionary <- data.frame(feature_id = colnames(measurements), kind = "intensity",
    marker = c("CD3e", "FOXP3"), compartment = c("cell", "nucleus"), statistic = "mean",
    unit = "a.u.", source_name = c("Cell: CD3e: Mean", "Nucleus: FOXP3: Mean"))
images <- data.frame(image_id = "img1", sample_id = "s1", pixel_size = 0.5)
channels <- data.frame(image_id = "img1", channel_index = 1:3, channel_name = c("DAPI",
    "CD3e", "FOXP3"), marker = c("DAPI", "CD3e", "FOXP3"))
result <- cs_new(cells, measurements, dictionary, images, channels)

# Keep a numeric extract of the result for the comparison.
field <- result$measurements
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
