library(fracimagR)
set.seed(2026)
mask <- array(0L,c(40,40,12))
mask[5:14,5:14,2:6] <- 1L
mask[21:32,25:30,2:3] <- 2L
mask[25:30,25:30,8:9] <- 3L
mask[2:4,24:35,2:10] <- 4L
idx <- which(mask>0,arr.ind=TRUE)
dat <- data.frame(i=idx[,1],j=idx[,2],k=idx[,3],label=mask[idx])
z <- fragment_table(mask,pixdim=c(.5,.5,2))
tab <- dplyr::transmute(z,Label=label,Volume=volume_ml,Longest=axis1_mm,
                        Shortest=axis3_mm,Aspect=axis1_mm/axis3_mm)
stopifnot(sum(z$n_voxels)==nrow(dat))
if (interactive() && requireNamespace("plotly", quietly=TRUE)) {
  print(plotly::plot_ly(dat,x=~i/2,y=~j/2,z=~k*2,color=~factor(label),
                       type="scatter3d",mode="markers"))
}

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
