# Two aligned feature sets and missing views
set.seed(2026)
latent <- rnorm(90)
x <- cbind(latent + rnorm(90), rnorm(90), rnorm(90))
y <- cbind(2*latent + rnorm(90), rnorm(90))
y[seq(10, 90, 10), ] <- NA
dat <- data.frame(id = 1:90, x, y, response = latent)
names(dat) <- c("id","a","b","c","d","e","response")
print(table(complete.cases(x), complete.cases(y)))
ok <- complete.cases(dat)
train <- which(ok & dat$id <= 60)
test <- which(ok & dat$id > 60)
left <- scale(x[train, ])
right <- scale(y[train, ])
print(cancor(left, right)$cor)
print(cancor(left, right[sample(nrow(right)), ])$cor)
forms <- list(response ~ a+b+c, response ~ d+e, response ~ a+b+c+d+e)
pred <- sapply(forms, function(f) predict(lm(f, dat[train, ]), dat[test, ]))
errors <- abs(pred - latent[test])
group <- cut(seq_along(test), 9, labels = FALSE)
tab <- data.frame(Block = 1:9, X = matrixStats::colMeans2(t(rowsum(errors[,1], group)/3)),
                  Y = as.vector(rowsum(errors[,2], group)/3),
                  Both = as.vector(rowsum(errors[,3], group)/3))
stopifnot(all(table(group) == 3))

# Additional exercises by stage
local({
  set.seed(2026)

  # 1. Make unmatched identifiers visible before restricting the data
  available <- dat$id[complete.cases(y)]
  print(setdiff(dat$id, available))
  stopifnot(!anyDuplicated(dat$id), length(available) == 81)

  # 2. Undo a known scale change before checking one-to-one region matches
  points <- data.frame(id = dat$id, x = dat$id %% 10, y = dat$id %/% 10)
  rescaled <- subset(points, id %in% available)
  rescaled[2:3] <- 2 * rescaled[2:3]
  rescaled[2:3] <- rescaled[2:3]/2
  print(table(points$id %in% rescaled$id))
  stopifnot(identical(points$x[match(available,points$id)],rescaled$x))

  # 3. Carry the original centring constants to the withheld data
  apply_scale <- function(z, template)
    scale(z, center = attr(template, "scaled:center"), scale = attr(template,"scaled:scale"))
  combined <- cbind(apply_scale(x[test, ],left)/sqrt(ncol(left)),
                    apply_scale(y[test, ],right)/sqrt(ncol(right)))
  print(colMeans(combined))

  # 4. Compare the leading association with a distribution under random pairing
  perm <- replicate(199,cancor(left,right[sample(nrow(right)), ])$cor[1])
  print(c(observed = cancor(left,right)$cor[1], quantile(perm,c(.5,.95))))

  # 5. Compare predictions in common response units
  dif <- pred[,1] - pred[,2]
  mid <- rowMeans(pred[,1:2])
  print(c(mean = mean(dif), spread = sd(dif)))
  print(ggplot2::ggplot(data.frame(mid,dif), ggplot2::aes(mid,dif)) +
    ggplot2::geom_point() + ggplot2::geom_hline(yintercept = 0, linetype = 2))

  # 6. Compare predictions on exactly the same withheld keys
  stopifnot(!length(intersect(train,test)), nrow(pred)==length(test))
  print(data.frame(model = c("left","right","joint"), MAE = colMeans(errors)))
  print(quantile(errors[,3]-errors[,2], c(.1,.5,.9)))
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
