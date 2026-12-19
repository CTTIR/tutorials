library(phenoscapR)
set.seed(2026)
dat <- expand.grid(x=1:48,y=1:48)
dat$a <- with(dat,100*exp(-((x-18)^2+(y-20)^2)/125))
dat$b <- with(dat,100*exp(-((x-29)^2+(y-25)^2)/125))
field <- list(channels=list(a=matrix(dat$a,48),b=matrix(dat$b,48)))
views <- list(blend=list(list(channel="a",colour="#3366FF",lo="q0",hi="q1"),
                         list(channel="b",colour="#FF5500",lo="q0",hi="q1")))
compose <- function(g) CompositeFields(field,views,gamma=g)$images[[1]]
tab <- purrr::map_dfr(seq(.4,1.6,.2),function(g) {
  pic <- compose(g)
  rgb <- as.numeric(grDevices::col2rgb(as.raster(pic)))
  data.frame(Gamma=g,Mean=mean(rgb),High=mean(rgb>200))
})
png("detail.png",width=1120,height=430)
par(mfrow=c(1,3),mar=c(1,1,3,1))
for(g in c(.4,1,1.6)) {
  plot(0,type="n",xlim=c(0,1),ylim=c(0,1),asp=1,axes=FALSE,xlab="",ylab="",main=paste("Gamma",g))
  rasterImage(as.raster(compose(g)),0,0,1,1)
}
invisible(dev.off())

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
