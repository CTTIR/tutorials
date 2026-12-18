set.seed(4245)
library(hyperannotatR)
dat <- data.frame(Shift = 0:6)
tab <- purrr::map_dfr(dat$Shift, function(dx) {
  p <- at_project(at_example_image("cube"))
  rect <- at_roi_rect(10, 4, 14, 8, "area")
  prop <- list(id = "area1", recording_id = "demo", frame_id = "F", slot = 1L,
               track_id = "track", transform_id = "tx", model_id = "demo",
               visibility = "visible", roi = rect, layer = "area")
  m <- diag(3)
  m[1, 3] <- dx
  tx <- list(recording_id = "demo", slot = 1L, frame_id = "F", matrix = m,
             revision = "r1", verified = TRUE)
  q <- at_import_proposals(p, list(prop), list(tx = tx))
  a <- at_review_observation(q, "area1", "accept", at_annotation_revision(q), "example")
  h <- strrep("a", 64)
  item <- hyperannotatR::at_registered_record(a, "area1", h, h, c(64, 64), tx)
  forward <- matrix(item$forward, 3, byrow = TRUE)
  back <- matrix(item$inverse, 3, byrow = TRUE)
  xy <- c(4, 6, 1)
  view <- forward %*% xy
  data.frame(Offset = dx, X = view[1], Original = (back %*% view)[1],
             MaxError = max(abs(back %*% forward - diag(3))))
})
stopifnot(all(tab$MaxError == 0), all(tab$X == dat$Shift + 4))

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
