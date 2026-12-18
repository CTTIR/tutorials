library(hypermodR)
set.seed(2026)
task <- hm_task("y", "classification", "image", "subject_id")
spec <- hm_dual_stream_mhsi(task)
spec$model_id

# A small surrogate problem for comparing two sets of predictors.
# The declared architecture is not trained in this example.
dat <- data.frame(a = rnorm(180), b = rnorm(180))
dat$y <- rbinom(180, 1, plogis(dat$a + dat$b))
dat$fold <- rep(1:6, 30)
tab <- purrr::map_dfr(1:6, function(k) {
  train <- subset(dat, fold != k)
  test <- subset(dat, fold == k)
  brier <- function(f) {
    fit <- glm(f, data = train, family = binomial())
    mean((predict(fit,test,type = "response") - test$y)^2)
  }
  data.frame(Fold = k, First = brier(y ~ a), Second = brier(y ~ b),
             Both = brier(y ~ a + b))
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
