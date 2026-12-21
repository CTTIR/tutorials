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

obj <- Seurat::ScaleData(obj, features = rownames(m), verbose = FALSE)
obj <- Seurat::RunPCA(obj, features = rownames(m), npcs = 3,
                      approx = FALSE, verbose = FALSE)
obj <- Seurat::FindNeighbors(obj, dims = 1:3, k.param = 12, verbose = FALSE)
obj <- Seurat::FindClusters(obj, resolution = .4, random.seed = 23, verbose = FALSE)
pc <- SeuratObject::Embeddings(obj, "pca")
cluster <- SeuratObject::Idents(obj)
p <- t(protein["PIN", , drop = FALSE])
high <- gatekeepR::gk_fixed_threshold_calls(p, c(PIN = 1), c(PIN = TRUE))
stopifnot(identical(rownames(pc), rownames(p)), identical(names(cluster), rownames(p)))
obs <- data.frame(id = rownames(pc), pc, cluster, PIN = p[,1], high = c(high == "HIGH"))
tab <- aggregate(cbind(PIN, high) ~ cluster, obs, mean)
tab$Cells <- as.numeric(table(cluster))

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
cols <- hcl.colors(nlevels(cluster), "Dark 3")
for (i in 1:2) {
  bg <- if (i == 1) cols[cluster] else ink[1 + obs$high]
  plot(pc[,1:2], pch = 21, col = "#ffffff55", bg = bg, cex = 1.25,
       main = c("Seurat communities", "PIN above cutoff in orange")[i])
  if (i == 1) legend("topright", levels(cluster), col = cols, pch = 19,
                     bty = "n", text.col = "white", ncol = 2)
}
invisible(dev.off())
