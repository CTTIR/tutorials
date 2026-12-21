data(pancreasSCE, package = "cytomapper")
m <- SummarizedExperiment::assay(pancreasSCE, "counts")
d <- as.data.frame(SummarizedExperiment::colData(pancreasSCE))
stopifnot(identical(colnames(m), rownames(d)), !anyDuplicated(colnames(m)))
xy <- as.matrix(d[, c("Pos_X", "Pos_Y")])

protein <- asinh(m)
assay <- SeuratObject::CreateAssay5Object(data = protein)
obj <- Seurat::CreateSeuratObject(counts = assay, assay = "Protein", meta.data = d)
layer <- SeuratObject::LayerData(obj, assay = "Protein", layer = "data")
stopifnot(identical(dimnames(layer), dimnames(m)),
          max(abs(as.matrix(layer) - protein)) < 1e-8)

spe <- SpatialExperiment::SpatialExperiment(
  assays = list(intensity = m), spatialCoords = xy,
  colData = S4Vectors::DataFrame(d))
stopifnot(identical(colnames(spe), colnames(obj)),
          all(SpatialExperiment::spatialCoords(spe) == xy))
obs <- data.frame(id = colnames(m), image = d$ImageNb, xy, t(protein))
tab <- data.frame(Marker = rownames(m), Raw = rowMeans(m),
                  Transformed = rowMeans(protein), After = asinh(rowMeans(m)))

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
par(mfrow = c(1, 3), mar = c(3, 3, 3, .8))
for (i in unique(d$ImageNb)) {
  sel <- d$ImageNb == i
  val <- protein["PIN", sel]
  col <- pal(100)[cut(val, seq(-.001, max(protein["PIN", ])+.001, length.out = 101))]
  plot(xy[sel, ], asp = 1, pch = 21, col = "#92dfff66", bg = col,
       cex = sqrt(d$Area[sel])/5, ylim = rev(range(xy[sel, 2])),
       main = paste("PIN  /  field", i), xlab = "x", ylab = "")
}
invisible(dev.off())
