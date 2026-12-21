set.seed(37)
x <- bloodspottR::bs_viewer_example()$results$slides
obs <- x[c("tissue_area_mm2","red_area_mm2","candidate_spots")]
stopifnot(all(obs$tissue_area_mm2 > 0))
obs$Recorded <- is.finite(obs$red_area_mm2)
i <- which(obs$Recorded)
tab <- data.frame(Slide = i, Percent = 100*obs$red_area_mm2[i]/obs$tissue_area_mm2[i],
                  Density = obs$candidate_spots[i]/obs$tissue_area_mm2[i])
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
  labs(title = "A denominator for each slide", x = names(tab)[1], y = NULL) +
  theme_minimal(base_size = 14) +
  theme(legend.position = "none", strip.text = element_text(hjust = 0),
        panel.grid.major.x = element_blank(),
        axis.text.x = element_text(angle = if (nrow(tab)>8) 60 else 0))
ggsave("comparison.png", fig, width = 10, height = 6.2, dpi = 155, bg = "white")
