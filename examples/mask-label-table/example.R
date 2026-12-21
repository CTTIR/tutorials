suppressPackageStartupMessages(library(cytomapper))
data(pancreasImages, package = "cytomapper")
data(pancreasMasks, package = "cytomapper")
channels <- channelNames(pancreasImages)
img <- as.array(pancreasImages[[1]])
mask <- as.matrix(pancreasMasks[[1]])
stopifnot(identical(dim(mask), dim(img)[1:2]), channels[1] == "H3")

a <- img[, , 1]
threshold <- segmantR::sg_segment_threshold(
  segmantR::new_sg_image(a/max(a)), method = "otsu",
  min_area = 5L, morphology = list(open = 1L, fill_holes = TRUE))$labels
ids <- sort(unique(c(mask[mask > 0])))
edge <- unique(c(mask[c(1,100), ], mask[, c(1,100)]))
obs <- do.call(rbind, lapply(ids, function(id) {
  take <- mask == id
  data.frame(id, edge = id %in% edge, area = sum(take), meanH3 = mean(a[take]),
             overlap = mean(threshold[take] > 0))
}))
tab <- aggregate(cbind(area, meanH3, overlap) ~ edge, obs, mean)
tab$Objects <- as.integer(table(obs$edge))
stopifnot(sum(obs$area) == sum(mask > 0))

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
par(mfrow = c(1, 2), mar = c(3, 2, 3, 1))
z <- matrix(match(mask, ids, nomatch = 0), 100)
image(z, axes = FALSE, asp = 1, main = "Object identities",
      col = c("#08162c", hcl.colors(length(ids), "Dynamic")))
contour(threshold > 0, levels = .5, drawlabels = FALSE, col = "white", add = TRUE)
plot(obs$area, obs$overlap, pch = 21, bg = ink[1+obs$edge], col = NA,
     main = "Fraction inside the threshold mask", xlab = "Pixels", ylab = "")
legend("bottomright", c("Interior", "Border"), pch = 19, col = ink[1:2],
       text.col = "white", bty = "n", bg = "#08162c")
invisible(dev.off())
