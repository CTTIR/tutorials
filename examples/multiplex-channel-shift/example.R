suppressPackageStartupMessages(library(cytomapper))
data(pancreasImages, package = "cytomapper")
data(pancreasMasks, package = "cytomapper")
channels <- channelNames(pancreasImages)
img <- as.array(pancreasImages[[1]])
mask <- as.matrix(pancreasMasks[[1]])
stopifnot(identical(dim(mask), dim(img)[1:2]), channels[1] == "H3")

a <- img[, , 1]
b <- img[, , 2]
moving <- rbind(matrix(0, 2, 100), (b + .16*a + .4)[1:98, ])
landmarks <- data.frame(x = c(14,32,55,78), moved = c(16,34,57,80))
dx <- median(landmarks$moved - landmarks$x)
i <- seq_len(nrow(a) - dx)
aligned <- moving[i + dx, ]
clean <- aligned - .4 - .16*a[i, ]
target <- b[i, ]
obs <- data.frame(expand.grid(x = i, y = 1:100), a = c(a[i, ]), b = c(target),
                  raw = c(moving[i, ]), aligned = c(aligned), clean = c(clean))
tab <- data.frame(Stage = c("Received", "Aligned", "Unmixed"),
                  RMSE = sapply(list(moving[i, ], aligned, clean),
                                function(z) sqrt(mean((z - target)^2))))
stopifnot(tab$RMSE[3] < 1e-10)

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
par(mfrow = c(1, 3), mar = c(1, .6, 3, .6))
lim <- max(asinh(moving), asinh(b))
for (nm in c("raw", "aligned", "clean")) {
  z <- matrix(obs[[nm]], length(i))
  image(asinh(z), asp = 1, axes = FALSE, col = pal(180),
        zlim = c(0,lim), main = nm)
  contour(mask[i, ] > 0, levels = .5, drawlabels = FALSE,
          col = "#e3fbff80", lwd = .6, add = TRUE)
}
invisible(dev.off())
