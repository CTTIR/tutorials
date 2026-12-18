set.seed(4604)
preview <- function(name) {
  previous <- options(viewer = function(path) stopifnot(file.exists(path)))
  on.exit(options(previous))
  reflowR::reflow_preview(name)
}
p <- preview("brand")
dat <- data.frame(Role = c("text", "heading", "muted", "link"),
                  Light = c(p$text_light, p$heading_light, p$muted_light, p$link_light),
                  Dark = c(p$text_dark, p$heading_dark, p$muted_dark, p$link_dark))
luminance <- function(colours) {
  v <- grDevices::col2rgb(colours) / 255
  lin <- ifelse(v <= .04045, v / 12.92, ((v + .055) / 1.055)^2.4)
  as.numeric(c(.2126, .7152, .0722) %*% lin)
}
ratio <- function(x, bg) {
  a <- luminance(x)
  b <- luminance(bg)
  (pmax(a, b) + .05) / (pmin(a, b) + .05)
}
tab <- data.frame(Role = dat$Role, Light = ratio(dat$Light, p$page_light),
                  Dark = ratio(dat$Dark, p$page_dark))
swatches <- data.frame(Role = dat$Role, stack(dat[2:3]), bg = rep(c(p$page_light, p$page_dark), each = 4))
g <- ggplot2::ggplot(swatches, ggplot2::aes(Role, ind)) +
  ggplot2::geom_tile(ggplot2::aes(fill = bg)) +
  ggplot2::geom_text(ggplot2::aes(label = Role, colour = values), size = 6) +
  ggplot2::scale_fill_identity() + ggplot2::scale_colour_identity() +
  ggplot2::labs(x = NULL, y = NULL) + ggplot2::theme_minimal(base_size = 13)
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
