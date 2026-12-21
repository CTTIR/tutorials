library(hyperSpec)
url <- paste0("https://raw.githubusercontent.com/r-hyperspec/hySpc.chondro/",
              "252359d583ed482b8e741914ff1a589532a5c918/data/chondro.rda")
file <- tempfile(fileext = ".rda")
download.file(url, file, mode = "wb", quiet = TRUE)
stopifnot(tools::md5sum(file) == "325099557f4545057958ec4e52764c4d")
load(file)
spectra <- chondro[[]]
shift <- wl(chondro)
stopifnot(all(diff(shift) == 4), nrow(spectra) == 875)

band <- rowMeans(spectra[, shift >= 998 & shift <= 1006])
roi <- ifelse(chondro$x < median(chondro$x), "West", "East")
time <- c(0,1,2,3,5,6,9,10,12)
gain <- c(1,1.08,1.13,NA,1.42,1.31,1.16,1.12,1.07)
obs <- expand.grid(pixel = seq_along(band), frame = seq_along(time))
obs$seconds <- time[obs$frame]
obs$region <- roi[obs$pixel]
obs$value <- band[obs$pixel] * gain[obs$frame]
tab <- do.call(rbind, lapply(split(obs, obs$region), function(d) {
  y <- tapply(d$value, d$frame, mean)
  w <- diff(time)
  z <- (head(y, -1) + tail(y, -1)) / 2
  use <- is.finite(z)
  data.frame(Region = d$region[1], Seconds = sum(w[use]),
             Mean = weighted.mean(z[use], w[use]), FrameMean = mean(y, na.rm = TRUE))
}))
stopifnot(all(tab$Seconds == 9))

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
plot(chondro$x, chondro$y, asp = 1, pch = 15, cex = 1,
     col = pal(100)[cut(band, 100, labels = FALSE)], xlab = "x (um)",
     ylab = "y (um)", main = "Measured field")
abline(v = median(chondro$x) - .5, col = "white", lty = 2)
y <- with(obs, tapply(value, list(frame, region), mean))
matplot(time, y, type = "o", lty = 1, lwd = 2, col = ink[1:2],
        xlab = "Time (s)", ylab = "Intensity", main = "Simulated sequence")
legend("topright", colnames(y), col = ink, text.col = "white", lwd = 2, bty = "n")
invisible(dev.off())
