set.seed(4437)
nm <- seq(400, 440, by = 1)
group <- rep(LETTERS[1:3], each = 20)
id <- sprintf("S%02d", 1:60)
signals <- t(vapply(seq_along(id), function(i) {
  centre <- 407 + 6 * match(group[i], LETTERS) + rnorm(1, sd = 3)
  dnorm(nm, centre, 5) + runif(length(nm), 0, 0.035)
}, numeric(length(nm))))
dat <- data.frame(id, group, signals)
names(dat)[-(1:2)] <- paste0("nm", nm)
build <- function(i) {
  spectra <- lapply(i, function(j) libscanR::ls_spectrum(nm, signals[j, ],
                    metadata = list(sample_id = id[j])))
  libscanR::ls_dataset(spectra, sample_info = data.frame(sample_id = id[i], label = group[i]))
}
hold <- which(seq_along(id) %% 4 == 0)
fit <- libscanR::ls_train_classifier(build(setdiff(seq_along(id), hold)), "label",
                                     method = "rf", num.trees = 150L, num.threads = 1L)
z <- libscanR::ls_classify(fit, build(hold))
stopifnot(identical(z$sample_id, id[hold]))
tab <- dplyr::transmute(z, Sample = sample_id, True = match(group[hold], LETTERS),
                        Predicted = match(predicted_class, LETTERS),
                        Correct = as.integer(predicted_class == group[hold]))
stopifnot(all(tab$True %in% 1:3), all(tab$Predicted %in% 1:3))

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
