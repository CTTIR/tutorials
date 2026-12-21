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

base <- mean(y[development])
obs <- data.frame(Sample = 46:60, target, pred, base)
tab <- data.frame(Model = c("Training mean", "PLS"),
                  RMSE = sqrt(c(mean((base-target)^2), mean((pred-target)^2))),
                  Bias = c(mean(base-target), mean(pred-target)))
print(k)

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
par(mfrow = c(1, 2), mar = c(4.5, 4.5, 3, 1))
plot(1:6, sqrt(colMeans(loss)), type = "b", pch = 19, col = ink[4],
     xlab = "Components", ylab = "RMSE", main = "Five training folds")
points(k, sqrt(mean(loss[,k])), pch = 21, bg = ink[2], cex = 2)
rng <- range(target, pred, base)
plot(target, pred, col = ink[1], pch = 19, ylim = rng, xlim = rng,
     main = "Fifteen held-out samples", xlab = "Octane", ylab = "Estimate")
abline(a = 0, b = 1, col = "white", lty = 2)
abline(h = base, col = ink[2])
invisible(dev.off())
