set.seed(4228)
gray <- outer(1:32,1:40,function(y,x) (y+2*x)/120)
image_path <- tempfile(fileext=".png")
png::writePNG(gray,image_path)
image <- hyperannotatR::at_read_image(image_path)
layer <- hyperannotatR::at_layer("windows",labels=letters[1:4])
for (j in 1:4) {
  x <- 2+(j-1)*9
  box <- hyperannotatR::at_roi_rect(x,5,x+7,25,label=letters[j])
  layer <- hyperannotatR::at_layer_add(layer,box)
}
project <- hyperannotatR::at_project(image,layer)
pixel <- hyperannotatR::at_extract_pixels(project)
dat <- dplyr::select(pixel,roi_id,band,x,y,value)
summary <- dplyr::summarise(dplyr::group_by(dat,roi_id,band),
  Count=dplyr::n(),Mean=mean(value),Median=median(value),SD=sd(value),.groups="drop")
stopifnot(sum(summary$Count)==nrow(dat))
tab <- data.frame(Row=seq_len(nrow(summary)),summary[c("Count","Mean","Median","SD")])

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
