set.seed(37)
data(pancreasSCE, package = "cytomapper")
m <- SummarizedExperiment::assay(pancreasSCE, "counts")
d <- as.data.frame(SummarizedExperiment::colData(pancreasSCE))
stopifnot(identical(colnames(m), rownames(d)), !anyDuplicated(colnames(m)))
xy <- as.matrix(d[, c("Pos_X", "Pos_Y")])

obs <- data.frame(Field = d$ImageNb, xy)
tab <- do.call(rbind, lapply(split(obs, obs$Field), function(z) {
  a <- FNN::get.knn(as.matrix(z[-1]), k = 6)$nn.dist
  data.frame(Field = z$Field[1], First = median(a[,1]), Sixth = median(a[,6]))
}))
stopifnot(nrow(obs)>0, nrow(tab)>1, all(is.finite(as.matrix(tab[-1]))))
utils::write.csv(obs, "observations.csv",row.names=FALSE)
utils::write.csv(tab, "comparison.csv",row.names=FALSE)
print(tab, digits=5)
values <- utils::stack(tab[-1])
values$group <- rep(as.character(tab[[1]]), ncol(tab)-1)
values$group <- factor(values$group, levels = as.character(tab[[1]]))
library(ggplot2)
fig <- ggplot(values, aes(x = group, y = values, colour = ind)) +
  geom_segment(aes(xend = group, yend = 0), linewidth = 1) +
  geom_point(size = 3.8) +
  facet_wrap(~ind, ncol = 1, scales = "free_y") +
  scale_colour_manual(values = c("#107678", "#c3562f", "#544ba0")) +
  labs(title = "Neighbour distances by field", x = names(tab)[1], y = NULL) +
  theme_minimal(base_size = 14) +
  theme(legend.position = "none", strip.text = element_text(hjust = 0),
        panel.grid.major.x = element_blank(),
        axis.text.x = element_text(angle = if (nrow(tab)>8) 60 else 0))
ggsave("comparison.png", fig, width = 10, height = 6.2, dpi = 155, bg = "white")
