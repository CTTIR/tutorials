library(inferguidR)
set.seed(2026)
s <- advisor_replay(c(q.aim = "compare", q.stage = "planning",
  q.outcome_type = "binary", q.unit = "individuals",
  q.structure = "independent", q.independence_check = "no",
  q.n_factors = "one", q.n_groups = "two", q.covariates = "no",
  q.binary_margins = "group_sizes_fixed", q.direction = "two_sided",
  q.missingness = "none"))
rec <- advisor_recommendation(s)
print(rec$preferred$analysis_variant_id)
print(rec$planning$planning_compatibility)
# A separate normal approximation for a preliminary sensitivity check.
dat <- data.frame(first = .25, second = seq(.30, .60, .05))
tab <- purrr::map_dfr(dat$second, function(p) {
  approx <- pwr::pwr.2p.test(h = pwr::ES.h(.25, p), power = .8)$n
  direct <- power.prop.test(p1 = .25, p2 = p, power = .8)$n
  data.frame(Second = p, Arcsine = ceiling(approx), Direct = ceiling(direct))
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
