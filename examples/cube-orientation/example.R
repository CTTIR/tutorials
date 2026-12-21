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

stopifnot(all(white - dark > 30))
j <- c(25, 14, 5)
obs <- data.frame(xy, raw[, j], m[, j])
names(obs)[3:8] <- paste0(rep(c("raw", "ratio"), each = 3), rep(wave[j], 2))
obs <- cbind(obs, setNames(as.data.frame(round(m[, seq(1,31,2)],4)),
                           paste0("nm", wave[seq(1,31,2)])))
tab <- data.frame(nm = wave[j], Dark = dark[j], White = white[j],
                  Mean = colMeans(m[, j]),
                  RMSE = sqrt(colMeans((m[, j] - truth[, j])^2)))
stopifnot(max(tab$RMSE) < .01)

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
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
cols <- rgb(m[, j[1]], m[, j[2]], m[, j[3]])
plot.new()
plot.window(c(-1, 1), c(-1, 1), asp = 1)
rasterImage(t(matrix(cols, 176)) [176:1, ], -1, -1, 1, 1, interpolate = FALSE)
title("660 / 550 / 460 nm")
pick <- c(2030, 11500, 20200)
points(xy[pick, ], pch = 21, bg = ink[1:3], cex = 1.6, col = "white")
matplot(wave, t(m[pick, ]), type = "l", xlab = "Wavelength (nm)",
        ylab = "Reflectance", main = "Three positions", lwd = 3, lty = 1,
        col = ink[1:3], ylim = c(0, .9))
invisible(dev.off())
