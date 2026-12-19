library(gaitR)
set.seed(2026)
trial <- gait_simulate(n_strides=5,seed=4)
time <- seq(0,4,.005)
pulse <- pmax(sin(pi*(time-.2)/.55),0)
dat <- data.frame(time=time,fx=65*sin(2*pi*time/.55)*pulse,fy=0,fz=620*pulse,
                  mx=0,my=-20*pulse*cos(2*pi*time/.55),mz=0)
trial$analog_rate <- 200
trial$analogs <- as.matrix(dat[-1])
trial$analog_info <- data.frame(unit=rep(c("N","Nm"),each=3))
trial$provenance$c3d_parameters$FORCE_PLATFORM <- list(USED=1,TYPE=2,CHANNEL=1:6,
  CORNERS=c(500,250,0,-500,250,0,-500,-250,0,500,-250,0),ORIGIN=c(0,0,0))
fig <- plot_butterfly(trial)
tab <- purrr::map_dfr(c(25,50,100,150,200,300,400),function(f) {
  p <- plot_butterfly(trial,min_force=f)
  data.frame(Cut=f,Arrows=nrow(p$data),Peak=max(p$data$yend))
})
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
