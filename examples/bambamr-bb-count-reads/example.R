set.seed(4052)
# Create three disjoint intervals on a fictional coordinate axis.
dat <- data.frame(Region = paste0("g", 1:3), Low = c(1, 101, 201),
                  High = c(55, 175, 295))
annotation <- tempfile(fileext = ".gtf")
attributes <- sprintf('gene_id "%s"; transcript_id "%s";', dat$Region, paste0("t", 1:3))
writeLines(paste("demo", "test", "exon", dat$Low, dat$High, ".", "+", ".",
                 attributes, sep = "\t"), annotation)
pos <- seq(10, 300, 10)
text <- tempfile(fileext = ".sam")
records <- paste(paste0("item", seq_along(pos)), 0, "demo", pos, 60,
                 "4M", "*", 0, 0, "AAAA", "IIII", sep = "\t")
writeLines(c("@HD\tVN:1.6\tSO:coordinate", "@SQ\tSN:demo\tLN:1000", records), text)
out <- Rsamtools::asBam(text, destination = tempfile(), indexDestination = TRUE)
BiocParallel::register(BiocParallel::SerialParam())
z <- bambamR::bb_count_reads(out, annotation, method = "internal", threads = 1L)
expected <- purrr::map2_int(dat$Low, dat$High, function(a, b) sum(pos <= b & pos + 3 >= a))
tab <- data.frame(Region = dat$Region, Width = dat$High - dat$Low + 1,
                  Counted = as.numeric(z[dat$Region, 1]), Expected = expected)
stopifnot(all(tab$Counted == expected), sum(tab$Counted) < length(pos))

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
