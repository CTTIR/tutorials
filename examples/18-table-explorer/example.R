set.seed(37)
path <- system.file("extdata","example.dtable", package = "harbouR", mustWork = TRUE)
base <- harbouR::hb_read_dtable(path)
obs <- do.call(rbind, lapply(c("Samples", "Reference"), function(sheet) {
  x <- harbouR::hb_read_table(base, sheet)
  data.frame(Sheet = sheet, Field = names(x), Missing = vapply(x, function(col) {
    sum(is.na(col))
  }, numeric(1)))
}))
tab <- aggregate(Missing ~ Sheet, obs, sum)
tab$Fields <- as.numeric(table(factor(obs$Sheet, levels = tab$Sheet)))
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
  labs(title = "Fields and missing values in two sheets", x = names(tab)[1], y = NULL) +
  theme_minimal(base_size = 14) +
  theme(legend.position = "none", strip.text = element_text(hjust = 0),
        panel.grid.major.x = element_blank(),
        axis.text.x = element_text(angle = if (nrow(tab)>8) 60 else 0))
ggsave("comparison.png", fig, width = 10, height = 6.2, dpi = 155, bg = "white")
