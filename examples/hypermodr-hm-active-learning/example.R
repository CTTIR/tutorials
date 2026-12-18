library(hypermodR)
set.seed(2026)
task <- hm_task("y", "classification", "spectrum", "subject_id")
reference <- data.frame(
  observation_id = paste0("o", 1:6),
  y = c("a", "a", "b", "b", "a", "b"),
  subject_id = c("s1", "s1", "s1", "s2", "s2", "s2"),
  acquisition_id = paste0("a", 1:6)
)
probabilities <- cbind(
  a = c(0.8, 0.3, 0.7, 0.1, 0.6, 0.4),
  b = c(0.2, 0.7, 0.3, 0.9, 0.4, 0.6)
)
prediction <- hm_prediction(
  c("a", "b", "a", "b", "a", "b"), task, reference$observation_id,
  probabilities, class_map = c("a", "b")
)
pool <- reference
pool$y <- NA_character_
heldout <- data.frame(observation_id = "o7", y = "a", subject_id = "s3",
                      acquisition_id = "a7")
data <- hm_dataset(matrix(seq_len(14), 7, 2), rbind(reference, heldout),
                   data.frame(wavelength = c(500, 600)))
queue <- hm_active_learning(
  prediction, pool, training_ids = reference$observation_id,
  heldout_ids = "o7", budget = 4, seed = 1, reference_revision = "rev-1",
  data = data, split = list(train = 1:6, test = 7L)
)
dat <- data.frame(id = reference$observation_id, probabilities)
tab <- dplyr::transmute(queue$queue, ID = observation_id, Information = entropy,
  Margin = abs(dat$a[match(ID, dat$id)] - dat$b[match(ID, dat$id)]))
stopifnot(!"o7" %in% tab$ID, all(diff(tab$Information) <= 0))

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
