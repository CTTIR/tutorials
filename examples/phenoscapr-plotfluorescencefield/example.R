library(phenoscapR)
set.seed(2026)
set.seed(3)
field <- list(channels = list(one = matrix(runif(400, 0, 100), 20),
                              two = matrix(runif(400, 0, 100), 20)),
              centre = c(10, 10), size = 10)
view <- PlotFluorescenceField(field,
  layers = list(list(channel = "one", colour = "#00C8FF", lo = "q0.01", hi = "q0.99"),
                list(channel = "two", colour = "#FF00C8", lo = "q0.5", hi = "q1",
                     overlay = TRUE)),
  scale_bar = list(length = 5, label = "5 um"))
dat <- data.frame(first = as.vector(field$channels$one),
                  second = as.vector(field$channels$two))
tab <- purrr::map_dfr(seq(10,90,10), function(p) {
  b <- dat$second > quantile(dat$second, p/100)
  data.frame(Percent = p, Visible = sum(b), Joint = sum(b & dat$first > 50))
})
png("detail.png",width = 1100, height = 900, res = 132)
grid::grid.newpage()
grid::grid.draw(view)
dev.off()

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
