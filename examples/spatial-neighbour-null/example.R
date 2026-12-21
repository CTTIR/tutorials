data(pancreasSCE, package = "cytomapper")
m <- SummarizedExperiment::assay(pancreasSCE, "counts")
d <- as.data.frame(SummarizedExperiment::colData(pancreasSCE))
stopifnot(identical(colnames(m), rownames(d)), !anyDuplicated(colnames(m)))
xy <- as.matrix(d[, c("Pos_X", "Pos_Y")])

set.seed(59)
measure <- function(i) {
  x <- xy[i, ]
  v <- asinh(m["PIN", i]) > 1
  f <- FNN::get.knn(x, k = 6)
  obj <- phenoscapR::CreateSpatialObject(t(m[, i]), data.frame(x=x[,1], y=x[,2]))
  near <- phenoscapR::FindNeighbours(obj, k = 1L)
  stopifnot(max(abs(near@meta_data$nn_distance - f$nn.dist[,1])) < 1e-5)
  share <- function(y) rowMeans(matrix(y[f$nn.index], ncol = 6) == y)
  null <- replicate(199, mean(share(sample(v))))
  freq <- rowMeans(matrix(v[f$nn.index], ncol = 6))
  data.frame(id = rownames(x), image = d$ImageNb[i], x,
             agreement = share(v), null = mean(null), diversity = 2*freq*(1-freq),
             distance = f$nn.dist[,6])
}
obs <- do.call(rbind, lapply(split(seq_len(nrow(d)), d$ImageNb), measure))
tab <- aggregate(cbind(agreement, null, diversity, distance) ~ image, obs, mean)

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
par(mfrow = c(1, 3), mar = c(2, 1, 3, 1))
for (g in split(obs, obs$image)) {
  x <- as.matrix(g[c("Pos_X","Pos_Y")])
  plot(x, type = "n", asp = 1, axes = FALSE, ylim = rev(range(x[,2])),
       main = paste("Field", g$image[1]))
  j <- FNN::get.knn(x, k = 6)$nn.index
  for (k in 1:6) segments(x[,1], x[,2], x[j[,k],1], x[j[,k],2], col = "#699dca52")
  points(x, pch = 21, col = "#d5ffff80", cex = 1.45, bg = pal(101)[1+round(g$diversity*200)])
}
invisible(dev.off())
