set.seed(4591)
tag <- digest::digest("synthetic transform", algo = "sha256", serialize = FALSE)
r <- list(contract = "hsi-registration-v1", recording_id = "demo", frame_id = "f1",
          slot = 1L, stream = "cube", observation_id = "seed",
          source_sha256 = tag, interpretation_sha256 = tag, revision_sha256 = tag, geometry_sha256 = tag,
          transform_revision = "r1", centre = "zero_based", units = "pixel",
          native_dims = c(5L, 3L), view_dims = c(7L, 6L),
          forward = c(1, 0, 1, 0, -1, 4, 0, 0, 1), inverse = c(1, 0, -1, 0, -1, 4, 0, 0, 1),
          review = "reviewed", loss = "none")
dat <- expand.grid(X = 0:4, Y = 0:2)
points <- rbind(dat$X, dat$Y, 1)
view <- matrix(r$forward, 3, byrow = TRUE) %*% points
tab <- purrr::map_dfr(-2:2, function(k) {
  obj <- r
  obj$inverse[3] <- obj$inverse[3] + k
  back <- matrix(obj$inverse, 3, byrow = TRUE) %*% view
  ok <- tryCatch({ qupflowR::qp_hsi_validate(obj, r); TRUE }, error = function(e) FALSE)
  data.frame(Shift = k, Discrepancy = max(abs(back - points)), Accepted = as.integer(ok))
})
stopifnot(all(tab$Accepted == (tab$Shift == 0)))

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
