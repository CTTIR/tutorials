# Two formats from one source table
set.seed(2026)
dat <- data.frame(point = 1:36, value = cumsum(rnorm(36)))
source_file <- tempfile(fileext = ".csv")
write.csv(dat, source_file, row.names = FALSE)
checked <- read.csv(source_file)
stopifnot(isTRUE(all.equal(checked, dat)))
tab <- data.frame(Month = 1:12, Mean = tapply(checked$value, rep(1:12, each = 3), mean)[])
tab$Cumulative <- dplyr::cummean(tab$Mean)
base <- ggplot2::ggplot(tab, ggplot2::aes(Month, Mean)) +
  ggplot2::geom_line(colour = "#156F79") + ggplot2::geom_point(shape = 18) +
  ggplot2::geom_hline(yintercept = 0, linetype = "dashed") +
  ggplot2::labs(caption = "Three readings per month. Dashed line marks zero.",
    alt = "Monthly averages of a simulated random walk.") +
  ggplot2::theme_minimal(base_size = 12)
ggplot2::ggsave("monthly.png", base, width = 6, height = 4, dpi = 180)
ggplot2::ggsave("monthly.pdf", base, width = 6, height = 4)
stopifnot(all(file.size(c("monthly.png","monthly.pdf")) > 1000))
print(ggplot2::ggplot_build(base)$data[[1]]$y)

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Compare the first graphical layer with the values used in the report
  displayed <- ggplot2::ggplot_build(base)$data[[1]]
  stopifnot(all(displayed$x == tab$Month), max(abs(displayed$y-tab$Mean)) < 1e-8)

  # 2. Test a larger theme on a narrow device
  compact <- base + ggplot2::theme_minimal(base_size = 14) +
    ggplot2::theme(axis.text.x = ggplot2::element_text(angle = 45,hjust = 1))
  ggplot2::ggsave("narrow.pdf", compact, width = 3.8, height = 5)

  # 3. Separate the running average by line style and inspect greyscale contrast
  two <- base + ggplot2::geom_line(ggplot2::aes(y = Cumulative), linetype = 3)
  print(two)
  print(grDevices::col2rgb(c("#156F79","#FFFFFF","#1E2023")))

  # 4. Read the raster back and check the requested physical dimensions
  image <- png::readPNG("monthly.png")
  stopifnot(all(dim(image)[1:2] == c(720,1080)))
  print(file.size(c("monthly.png","monthly.pdf")))

  # 5. Make a local record of caption, alternative text and output files
  description <- ggplot2::get_alt_text(base)
  caption <- as.character(base$labels$caption)
  files <- c("monthly.png","monthly.pdf")
  stopifnot(nzchar(description), nzchar(caption), all(file.exists(files)))
  print(data.frame(files, caption, description))

  # 6. Compare the data sent to a widget with the static line
  if (requireNamespace("plotly", quietly = TRUE)) {
    widget <- plotly::plotly_build(plotly::ggplotly(base))
    stopifnot(isTRUE(all.equal(as.numeric(widget$x$data[[1]]$y), as.numeric(tab$Mean))))
    if (interactive()) print(widget)
  }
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
