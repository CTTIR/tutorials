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

z <- spectra[401, ]
corrupt <- z
corrupt[150] <- z[150] + 450
candidate <- abs(corrupt - runmed(corrupt, 5)) > 250
clean <- replace(corrupt, candidate, runmed(corrupt, 5)[candidate])
windows <- c(5, 9, 17, 33)
smooths <- sapply(windows, function(w) signal::sgolayfilt(clean, p = 2, n = w))
deriv <- apply(smooths, 2, function(y) diff(y) / diff(shift))
obs <- data.frame(shift, z, corrupt, clean, smooths)
tab <- data.frame(Window = windows, Width = 4*(windows - 1),
                  Peak = apply(smooths, 2, max),
                  Roughness = apply(deriv, 2, sd))
stopifnot(candidate[150])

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
plot(shift, corrupt, type = "l", col = "#8290ac", xlab = "Raman shift (1/cm)",
     ylab = "Signal (a.u.)", main = "Spectrum 401 with one added spike")
matlines(shift, smooths, col = ink, lty = 1, lwd = 1.7)
points(shift[candidate], corrupt[candidate], col = ink[5], pch = 1, cex = 1.6)
legend("topright", paste(windows, "points"), col = ink, lwd = 2,
       text.col = "white", bty = "n", ncol = 2)
invisible(dev.off())
