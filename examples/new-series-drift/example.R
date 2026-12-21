data(gasoline, package = "pls")
set.seed(714)
id <- rep(1:60, each = 3)
x <- gasoline$NIR[id, ] + matrix(rnorm(length(id)*401, sd = .0002), nrow = length(id))
y <- gasoline$octane[id]
fold <- rep(sample(rep(1:5, length.out = 45)), each = 3)
development <- which(id <= 45)
test <- which(id > 45)
stopifnot(!length(intersect(id[test], id[development])))
fit <- function(i) pls::plsr(y ~ X, data = list(y = y[i], X = x[i, ]),
                              ncomp = 6, method = "simpls")
loss <- matrix(NA_real_, 45, 6)
for (f in 1:5) {
  a <- development[fold != f]
  b <- development[fold == f]
  z <- predict(fit(a), newdata = list(X = x[b, ]), ncomp = 1:6)[,1,]
  err <- rowsum(z - y[b], id[b]) / 3
  loss[sort(unique(id[b])), ] <- err^2
}
k <- which.min(colMeans(loss))
model <- fit(development)
estimate <- function(X) {
  z <- predict(model, newdata = list(X = X), ncomp = k)
  drop(rowsum(matrix(z, ncol = 1), id[test]) / 3)
}
target <- gasoline$octane[46:60]
pred <- estimate(x[test, ])

wave <- seq(900,1700,2)
delta <- c(0,.003,.006,.012,.024)
pattern <- exp(-((wave - 1210)/25)^2)
errors <- sapply(delta, function(d) {
  estimate(sweep(x[test, ], 2, d*pattern, "+")) - target
})
obs <- data.frame(Sample = 46:60, errors)
indices <- replicate(1000, sample.int(15, 15, replace = TRUE))
bounds <- apply(errors, 2, function(e) {
  quantile(colMeans(matrix(e[indices], 15)), c(.025,.975))
})
tab <- data.frame(Offset = delta, Bias = colMeans(errors),
                  Low = bounds[1, ], High = bounds[2, ],
                  RMSE = sqrt(colMeans(errors^2)))
stopifnot(isTRUE(all.equal(errors[,1], pred-target)))

stopifnot(nrow(obs) > 0, nrow(tab) >= 2, all(is.finite(as.matrix(tab[-1]))))
utils::write.csv(obs, "observations.csv", row.names = FALSE)
utils::write.csv(tab, "comparison.csv", row.names = FALSE)
print(tab, digits = 5)
png("comparison.png", width = 1960, height = 1250, res = 184,
    bg = "#08162c", pointsize = 12)
par(bg = "#08162c", fg = "#557899", col = "#d9effc", col.axis = "#b5d5e5",
    col.lab = "#c6e7fa", col.main = "white", bty = "l", las = 1,
    mar = c(4, 5, 3.4, 1.6), mgp = c(2.6, .6, 0))
ink <- c("#55e6c1", "#ffac69", "#ab96ff", "#4bc8ff", "#fb689b")
pal <- colorRampPalette(c("#08162c", "#433187", "#007f99", "#5de1b6", "#ffe4a0"))
par(mfrow = c(1, 2), mar = c(4.5, 4.4, 3, 1))
cap <- max(abs(errors))
image(46:60, seq_along(delta), errors, zlim = c(-cap,cap),
      col = colorRampPalette(c(ink[4], "#0c1930", ink[2]))(201),
      yaxt = "n", xlab = "Sample", ylab = "Offset", main = "Signed error")
axis(2, seq_along(delta), delta, cex.axis = .8)
plot(delta, tab$Bias, ylim = range(bounds, 0), type = "b", pch = 19,
     col = ink[1], xlab = "Peak offset", ylab = "Bias", main = "Sample bootstrap")
segments(delta, tab$Low, delta, tab$High, col = ink[1], lwd = 2)
abline(h = 0, col = "white", lty = 2)
invisible(dev.off())
