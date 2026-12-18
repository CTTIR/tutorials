set.seed(4128)
spec <- cttiR::study_paired_spec("pair_example", "Paired measurements",
  "What is the mean change?", "Synthetic independent pairs", "id", "visit",
  list(name = "reading", type = "continuous", unit = "mm"), "first", "last", independent_pairs = TRUE)
dat <- data.frame(id = rep(paste0("P", 1:8), 2), visit = rep(c("first", "last"), each = 8),
                  reading = c(21:28, 21:28 + c(-4, -2, -1, 0, 1, 3, 5, 6)))
cases <- list(Complete = dat, Missing = dat[-1, ], Repeated = rbind(dat, dat[2, ]),
              Balanced = dat[-c(1, 9), ])
tab <- purrr::imap_dfr(cases, function(d, name) {
  ok <- tryCatch(isTRUE(cttiR::study_validate(spec, d, c(reading = "mm"))$valid),
                 error = function(e) FALSE)
  data.frame(Version = name, Rows = nrow(d), Units = length(unique(d$id)),
             Paired = sum(rowSums(table(d$id, d$visit) == 1) == 2), Accepted = as.integer(ok))
})
stopifnot(tab$Accepted[1] == 1, tab$Accepted[3] == 0)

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
