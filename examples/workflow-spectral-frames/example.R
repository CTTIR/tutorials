# A continuous wavelength grid and a missing frame
set.seed(2026)
wl <- seq(440, 800, by = 6)
times <- c(0:4, 6:12)
one <- function(time) {
  band <- exp(-((wl - (552 + 3*time))/28)^2)
  a <- array(rep(band, each = 120), c(10,12,length(wl)))
  a[1:4, , ] <- a[1:4, , ] * .6
  a <- a + .2 + array(rnorm(length(a), 0, .04), dim(a))
  cube <- hyperspectR::hsi_cube(a, wl)
  smooth <- hyperspectR::hs_smooth(cube, window = 5, poly = 2)
  ref <- signal::sgolayfilt(a[1, 1, ], p = 2, n = 5)
  stopifnot(max(abs(smooth$data[1, 1, ] - ref[3:59])) < 1e-5)
  plane <- matrix(smooth$data, nrow = 120)
  f <- prcomp(plane)
  mean_curve <- colMeans(plane)
  data.frame(Time = time, Peak = smooth$wavelengths[which.max(mean_curve)],
    Ratio = mean_curve[20]/mean_curve[40],
    PC1 = f$sdev[1]^2 / sum(f$sdev^2))
}
dat <- purrr::map_dfr(times, one)
dat$Known <- 552 + 3 * times
tab <- transform(dat, Error = Peak - Known)[c("Time","Peak","Ratio","PC1","Error")]
print(diff(dat$Peak)/diff(times))
# Fit a forward prediction on the first eight frames only.
model <- lm(Known ~ Ratio, data = dat[1:8, ])
print(predict(model, dat[9:12, ]) - dat$Known[9:12])

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Make a second, small series with eight independent scenes
  scenes <- expand.grid(scene = 1:8, time = times)
  scenes$peak <- 552 + 3 * scenes$time + 2 * scenes$scene
  bands <- t(vapply(scenes$peak, function(p)
    .2 + exp(-((wl - p)/28)^2) + rnorm(length(wl), 0, .025), numeric(length(wl))))
  stopifnot(ncol(bands) == length(wl), all(diff(wl) > 0), !anyDuplicated(scenes[1:2]))

  # 2. Use the common interior of the two filters
  sg <- t(apply(bands, 1, function(x) signal::sgolayfilt(x, p = 2, n = 5)))
  ma <- t(apply(bands, 1, function(x) as.numeric(stats::filter(x, rep(.2, 5)))))
  interior <- 3:(length(wl)-2)
  error <- function(x) wl[interior[max.col(x[,interior], ties.method = "first")]] - scenes$peak
  print(c(local = mean(abs(error(sg))), moving = mean(abs(error(ma)))))

  # 3. Evaluate two predictor sets on identical withheld scenes
  use <- scenes$scene <= 6
  ratio <- bands[,22]/bands[,42]
  stopifnot(min(bands[,42]) > 0)
  ratio_fit <- lm(peak ~ ratio, data.frame(peak = scenes$peak, ratio), subset = use)
  design <- data.frame(peak = scenes$peak, bands)
  multi <- pls::plsr(peak ~ ., data = design[use, ], ncomp = 3)
  p1 <- predict(ratio_fit, data.frame(ratio = ratio[!use]))
  p2 <- drop(predict(multi, design[!use, ], ncomp = 3))
  print(colMeans(abs(cbind(Ratio = p1, PLS = p2) - scenes$peak[!use])))

  # 4. Match the loadings to physical band positions
  pc <- prcomp(bands[use, ])
  print(ggplot2::ggplot(data.frame(wl, loading = pc$rotation[,1]),
    ggplot2::aes(wl, loading)) + ggplot2::geom_line() + ggplot2::theme_minimal())
  print(aggregate(pc$x[,1:2], list(scene = scenes$scene[use]), mean))

  # 5. Compare a time difference with a difference in row numbers
  span <- diff(dat$Time)
  print(data.frame(start = head(dat$Time,-1), span, shift = diff(dat$Peak),
                   per_time = diff(dat$Peak)/span))
  stopifnot(sum(span == 2) == 1, identical(setdiff(0:12, dat$Time), 5L))

  # 6. Check that a known padding translation is reversible
  mask <- matrix(FALSE, 10, 12)
  mask[2:5,3:8] <- TRUE
  padded <- matrix(FALSE, 14, 16)
  padded[3:12,3:14] <- mask
  stopifnot(identical(mask, padded[3:12,3:14]), sum(padded) == sum(mask))
  print(which(padded, arr.ind = TRUE)[1, ] - which(mask, arr.ind = TRUE)[1, ])

  # 7. Compare a linear and a radial kernel on two new scenes
  y <- factor(scenes$peak >= 576)
  stopifnot(!length(intersect(scenes$scene[use], scenes$scene[!use])))
  for (kernel in c("linear","radial")) {
    fit <- e1071::svm(bands[use, ], y[use], kernel = kernel)
    guess <- predict(fit, bands[!use, ])
    print(data.frame(kernel, accuracy = yardstick::accuracy_vec(y[!use], guess)))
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
