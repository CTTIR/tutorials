library(infercalcR)
set.seed(2026)
# One binary observation and a continuous score per unit.
x <- rnorm(180)
dat <- data.frame(y = rbinom(180, 1, plogis(x - .5)), score = plogis(x))
spec <- classification_spec(dat, truth = "y", positive_label = 1,
                            scores = "score", cutoff = .5,
                            score_scale = "probability")
tab <- purrr::map_dfr(c("max_youden","max_f1","max_mcc"), function(goal) {
  ans <- select_cutoff(spec, objective = goal)
  op <- ans$models[[1]]$operating_point
  picked <- dat$score >= op$cutoff
  truth <- factor(dat$y, levels = c(1, 0))
  pred <- factor(as.integer(picked), levels = c(1, 0))
  stopifnot(sum(picked) == op$n_alerts)
  data.frame(Goal = goal, Cutoff = op$cutoff,
             Sensitivity = yardstick::sens_vec(truth, pred),
             Specificity = yardstick::spec_vec(truth, pred))
})

# Preserve the coordinates used by the linked charts.
stopifnot(is.data.frame(dat), nrow(dat) > 0, is.data.frame(tab),
          nrow(tab) >= 2, nrow(tab) <= 64, ncol(tab) >= 3,
          ncol(tab) <= 5, !anyDuplicated(tab[[1]]),
          all(vapply(tab[-1], is.numeric, logical(1))),
          all(is.finite(as.matrix(tab[-1]))))
print(tab, row.names = FALSE, digits = 6)
write.csv(dat, "observations.csv", row.names = FALSE)
write.csv(tab, "comparison.csv", row.names = FALSE)

# Keep the tabulated order even for discrete categories.
panels <- utils::stack(tab[-1])
panels$case <- rep(seq_len(nrow(tab)), ncol(tab) - 1L)
at <- unique(round(seq(1, nrow(tab), length.out = min(7, nrow(tab)))))
chart <- ggplot2::ggplot(panels, ggplot2::aes(x = case, y = values)) +
  ggplot2::geom_segment(ggplot2::aes(xend = case, yend = 0),
                        colour = "#93c3c4", linewidth = .85) +
  ggplot2::geom_point(shape = 21, size = 3.2, stroke = .45,
                      fill = "#00756f", colour = "#123942") +
  ggplot2::scale_x_continuous(breaks = at, labels = tab[[1]][at]) +
  ggplot2::facet_wrap(~ ind, scales = "free_y", ncol = 1) +
  ggplot2::labs(x = names(tab)[1], y = NULL) +
  ggplot2::theme_minimal(base_size = 12) +
  ggplot2::theme(strip.text = ggplot2::element_text(hjust = 0, face = "bold"),
                 panel.grid.major.x = ggplot2::element_blank(),
                 panel.grid.minor = ggplot2::element_blank())
ggplot2::ggsave("comparison.png", chart, width = 8.6,
                height = 2.45 * (ncol(tab) - 1), dpi = 145, bg = "white")
if (interactive() && requireNamespace("plotly", quietly = TRUE)) {
  print(plotly::ggplotly(chart))
}
