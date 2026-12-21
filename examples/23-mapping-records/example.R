set.seed(37)
obs <- read.csv(text = 'doi,year,first,authors,references
10.1093/bioinformatics/btq046,2010,Pau,5,7
10.1093/bioinformatics/btaa1061,2020,Eling,4,21
10.1093/bioinformatics/btac299,2022,Righelli,9,42
10.1038/s41587-023-01767-y,2023,Hao,11,121
10.1016/j.cell.2021.04.048,2021,Hao,25,90
10.1101/gr.193789.115,2015,Shen,6,126
10.1038/nbt.3192,2015,Satija,5,50
10.1016/j.cmet.2018.11.014,2019,Damond,11,48')
obs$Period <- ifelse(obs$year < 2020, "Earlier", "2020 onwards")
tab <- aggregate(cbind(authors,references) ~ Period, obs, mean)
tab$Works <- as.numeric(table(obs$Period))
stopifnot(!anyDuplicated(obs$doi))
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
  labs(title = "References and authors by publication period", x = names(tab)[1], y = NULL) +
  theme_minimal(base_size = 14) +
  theme(legend.position = "none", strip.text = element_text(hjust = 0),
        panel.grid.major.x = element_blank(),
        axis.text.x = element_text(angle = if (nrow(tab)>8) 60 else 0))
ggsave("comparison.png", fig, width = 10, height = 6.2, dpi = 155, bg = "white")
