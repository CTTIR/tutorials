set.seed(4602)
dat <- expand.grid(Sample = LETTERS[1:6], Marker = paste0("M", 1:4), stringsAsFactors = FALSE)
dat$Key <- paste0("P", seq_len(nrow(dat)))
dat$Score <- rnorm(nrow(dat))
dat <- dat[sample(nrow(dat)), ]
recipe <- reflowR::reflow_figure_recipe("tile_heatmap",
  mapping = c(x = "Sample", y = "Marker", value = "Score"), row_key = "Key",
  levels = list(x = rev(LETTERS[1:6]), y = paste0("M", 1:4)), midpoint = 0,
  labels = list(title = "Fixed order", x = "Sample", y = "Marker", fill = "Score"))
g <- reflowR::reflow_figure_plot(dat, recipe)$plot
a <- ggplot2::ggplot_build(g)$data[[1]]
b <- ggplot2::ggplot_build(reflowR::reflow_figure_plot(dat[order(dat$Key), ], recipe)$plot)$data[[1]]
values <- function(x) x$fill[order(x$x, x$y)]
stopifnot(identical(values(a), values(b)))
tab <- data.frame(Sample = recipe$levels$x, Position = 1:6,
                  Initial = match(recipe$levels$x, unique(dat$Sample)),
                  Mean = as.numeric(tapply(dat$Score, dat$Sample, mean)[recipe$levels$x]))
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
