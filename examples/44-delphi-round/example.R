set.seed(37)
library(delphyr)
snapshot <- demo_snapshot()
a <- analyse_round(snapshot)
obs <- snapshot$data[c("item_code","group_code","submitted","answer_status","value_integer")]
tab <- subset(a$distributions, stratum == "overall", select = c(value, n))
tab$AtOrAbove <- rev(cumsum(rev(tab$n)))
stopifnot(sum(tab$n) == 10, tab$AtOrAbove[tab$value == 7] == 7)
print(a$denominators)
print(a$decisions)
print(a$missingness)
feedback <- prepare_feedback(a)
validate_feedback(feedback)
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
  labs(title = "How do the ratings add up?", x = names(tab)[1], y = NULL) +
  theme_minimal(base_size = 14) +
  theme(legend.position = "none", strip.text = element_text(hjust = 0),
        panel.grid.major.x = element_blank(),
        axis.text.x = element_text(angle = if (nrow(tab)>8) 60 else 0))
ggsave("comparison.png", fig, width = 10, height = 6.2, dpi = 155, bg = "white")
