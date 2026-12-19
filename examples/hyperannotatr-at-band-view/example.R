library(hyperannotatR)
set.seed(2026)
img <- at_example_image("cube")
v <- at_band_view(img, "normalized_difference", bands = c(30,10))
z <- at_tile(img, bands = c(30,10))
dat <- data.frame(row = as.vector(row(z[,,1])), col = as.vector(col(z[,,1])),
                  A = as.vector(z[,,1]), B = as.vector(z[,,2]), index = as.vector(v))
ref <- with(dat,(A-B)/(A+B))
stopifnot(max(abs(ref - dat$index), na.rm = TRUE) < 1e-6)
dat$strip <- ceiling(dat$row/16)
tab <- dplyr::summarise(dplyr::group_by(dat, strip), Mean = mean(index,na.rm=TRUE),
                        Spread = sd(index,na.rm=TRUE))
fig <- ggplot2::ggplot(dat,ggplot2::aes(col,-row,fill=index)) +
  ggplot2::geom_raster() + ggplot2::coord_equal() +
  ggplot2::scale_fill_viridis_c(option = "B") + ggplot2::theme_void()
ggplot2::ggsave("detail.png", fig, width = 8, height = 4.8, dpi = 130, bg = "white")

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
