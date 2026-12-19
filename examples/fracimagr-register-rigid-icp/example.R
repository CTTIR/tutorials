library(fracimagR)
set.seed(2026)
fixed <- matrix(rnorm(300),ncol=3) %*% diag(c(30,15,5))
dat <- data.frame(X=fixed[,1],Y=fixed[,2],Z=fixed[,3])
tab <- purrr::map_dfr(seq(5,120,5),function(deg) {
  a <- deg*pi/180
  rotation <- matrix(c(cos(a),sin(a),0,-sin(a),cos(a),0,0,0,1),3)
  moving <- sweep(fixed%*%t(rotation),2,c(4,-2,1),"+")
  fit <- register_rigid_icp(moving,fixed,trim=1)
  stopifnot(abs(det(fit$rotation)-1)<1e-6)
  data.frame(Degrees=deg,Iterations=fit$iterations,RMSE=fit$rmse_mm,
             RotationError=norm(fit$rotation%*%rotation-diag(3),"F"))
})
if (interactive() && requireNamespace("plotly",quietly=TRUE)) {
  print(plotly::plot_ly(dat,x=~X,y=~Y,z=~Z,color=~Z,type="scatter3d",mode="markers"))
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
