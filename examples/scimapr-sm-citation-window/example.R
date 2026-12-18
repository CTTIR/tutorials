library(scimapR)
set.seed(2026)
works <- data.frame(
  work_id = c("W1", "W2", "W3"),
  title = c("Early work", "Recent work", "Unknown counts"),
  year = c(2018L, 2024L, 2019L),
  citations_as_of = as.Date(c("2026-10-17", "2026-10-17", NA))
)
yearly <- data.frame(
  work_id = c("W1", "W1", "W1", "W2"),
  year = c(2018L, 2019L, 2021L, 2025L),
  cited_by_count = c(2L, 5L, 4L, 3L)
)
corpus <- sm_corpus_from_tables(
  list(works = works, citations_by_year = yearly)
)
dat <- merge(works[,c("work_id","year","citations_as_of")], yearly,
             by = "work_id", all.x = TRUE, suffixes = c("_work","_count"))
tab <- purrr::map_dfr(1:6, function(k) {
  x <- sm_citation_window(corpus, window = k)
  data.frame(Window = k, KnownTotals = sum(!is.na(x$citations)),
             Complete = sum(x$complete), EarlyCount = x$citations[x$work_id == "W1"])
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
