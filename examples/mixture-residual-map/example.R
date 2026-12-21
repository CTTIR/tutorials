set.seed(41)
axis <- seq(-1, 1, length.out = 176)
xy <- expand.grid(x = axis, y = axis)
u <- with(xy, x + .21 * sin(5*y + sin(x*6)) + .07 * cos(y*14))
v <- with(xy, y + .17 * cos(5*x - cos(4*y)) + .06 * sin(x*19))
r <- sqrt(u^2 + v^2)
a <- atan2(v, u)
s <- sin(34*r + 4*sin(5*a + r*13) + 1.1*cos(70*r))
parts <- cbind(exp(1.7*s), exp(2*cos(7*a + 16*r)), exp(2*sin(12*u - 9*v)))
parts <- parts / rowSums(parts)
wave <- seq(420, 720, 10)
ref <- sapply(c(460, 550, 660), function(w) .06 + .78*exp(-((wave-w)/41)^2))
truth <- parts %*% t(ref)
dark <- rep(26, length(wave))
white <- 810 - (wave - 570)^2 / 160
raw <- round(sweep(sweep(truth, 2, white-dark, "*"), 2, dark, "+") +
             matrix(rnorm(length(truth), sd = 3), nrow(truth)))
as_cube <- function(x) array(x, c(176, 176, length(wave)))
input <- hyperspectR::hsi_cube(as_cube(raw), wave)
field <- function(x) as_cube(rep(x, each = nrow(xy)))
cal <- hyperspectR::hs_calibrate(input, dark = field(dark), white = field(white))
m <- matrix(cal$data, ncol = length(wave))

grid <- which(seq_len(nrow(m)) %% 2 == 1 & rep(1:176, each = 176) %% 2 == 1)
observed <- m[grid, ]
patch <- with(xy[grid, ], (x - .35)^2 + (y + .24)^2 < .055)
observed[patch, 18] <- observed[patch, 18] + .22
coef <- t(apply(observed, 1, function(y) nnls::nnls(ref, y)$x))
res <- sqrt(rowMeans((observed - coef %*% t(ref))^2))
obs <- data.frame(xy[grid, ], patch, coef, residual = res)
tab <- aggregate(cbind(RMSE = res, Total = rowSums(coef)),
                 list(Patch = as.integer(patch)), mean)
stopifnot(tab$RMSE[2] > tab$RMSE[1])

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
par(mfrow = c(2, 2), mar = c(.5, 1, 3.2, 1))
for (i in 1:4) {
  z <- if (i < 4) coef[, i] else res
  image(matrix(z, 88), col = pal(180), axes = FALSE,
        zlim = if (i < 4) c(0, 1) else range(res),
        main = "")
  title(main = c("460 nm", "550 nm", "660 nm", "Residual RMS")[i], line = 1.5)
  mtext(cex = .68, sprintf("%.3f  to  %.3f", min(z), max(z)), col = ink[1], line = .1)
}
invisible(dev.off())
